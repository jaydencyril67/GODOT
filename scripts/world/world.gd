extends Node3D

signal back_requested

# 80 hectares = 800,000 m². A simple 1,000 m × 800 m rectangle
# keeps the dimensions exact and the playable area easy to understand.
const WORLD_WIDTH := 1000.0
const WORLD_DEPTH := 800.0
const WALK_SPEED := 2.5
const RUN_SPEED := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const DECELERATION := 20.0
const GRAVITY := 9.8
const JUMP_VELOCITY := 4.8
const CAPSULE_HEIGHT := 1.84
const CAPSULE_RADIUS := 0.29
const EYE_HEIGHT := 1.62
const LOOK_SENSITIVITY := 0.0028

var player: CharacterBody3D
var camera: Camera3D
var camera_pivot: Node3D
var joystick: Control
var jump_button: Button
var run_button: Button
var move_axis := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var sprinting := false
var look_touch_index := -1
var last_look_position := Vector2.ZERO


class WorldJoystick extends Control:
	var axis := Vector2.ZERO
	var touch_index := -1
	var knob_position := Vector2.ZERO
	var base_radius := 96.0
	var knob_radius := 42.0
	var axis_changed: Callable

	func _ready() -> void:
		custom_minimum_size = Vector2(264.0, 264.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		knob_position = size * 0.5

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, base_radius, Color(0.02, 0.025, 0.03, 0.48))
		draw_arc(center, base_radius, 0.0, TAU, 48, Color(0.78, 0.57, 0.30, 0.72), 2.0, true)
		draw_circle(knob_position, knob_radius, Color(0.78, 0.57, 0.30, 0.86))
		draw_arc(knob_position, knob_radius, 0.0, TAU, 32, Color(0.96, 0.88, 0.72, 0.9), 1.5, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and touch_index == -1:
				touch_index = event.index
				_update_axis(event.position)
			elif not event.pressed and event.index == touch_index:
				touch_index = -1
				axis = Vector2.ZERO
				knob_position = size * 0.5
				axis_changed.call(axis)
				queue_redraw()
		elif event is InputEventScreenDrag and event.index == touch_index:
			_update_axis(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				touch_index = -2
				_update_axis(event.position)
			elif touch_index == -2:
				touch_index = -1
				axis = Vector2.ZERO
				knob_position = size * 0.5
				axis_changed.call(axis)
				queue_redraw()
		elif event is InputEventMouseMotion and touch_index == -2:
			_update_axis(event.position)

	func _update_axis(local_position: Vector2) -> void:
		var center := size * 0.5
		var offset := local_position - center
		if offset.length() > base_radius:
			offset = offset.normalized() * base_radius
		knob_position = center + offset
		axis = Vector2(offset.x / base_radius, -offset.y / base_radius).limit_length(1.0)
		axis_changed.call(axis)
		queue_redraw()


func _ready() -> void:
	set_meta("world_area_hectares", 80.0)
	set_meta("world_area_square_metres", WORLD_WIDTH * WORLD_DEPTH)
	set_meta("world_dimensions_metres", Vector2(WORLD_WIDTH, WORLD_DEPTH))
	set_meta("ground_design", "none_black_physics_surface_only")
	_build_sky()
	_build_grass_ground()
	_build_player()
	_build_controls()
	_ensure_movement_input_actions()
	set_process_input(true)
	set_physics_process(true)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_sky() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.20, 0.39, 0.62)
	sky_material.sky_horizon_color = Color(0.70, 0.78, 0.86)
	sky_material.ground_bottom_color = Color(0.055, 0.065, 0.08)
	sky_material.ground_horizon_color = Color(0.38, 0.43, 0.48)
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.12
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldSky"
	world_environment.environment = environment
	add_child(world_environment)


func _build_grass_ground() -> void:
	# The grass is the visible ground surface. The hidden collision shape
	# below it only keeps the player supported; it has no rendered floor mesh.
	var floor_body := StaticBody3D.new()
	floor_body.name = "GrassGroundCollision"
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.collision_layer = 1
	floor_body.collision_mask = 1
	var collision := CollisionShape3D.new()
	collision.name = "GroundCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(WORLD_WIDTH, 1.0, WORLD_DEPTH)
	collision.shape = shape
	floor_body.add_child(collision)
	add_child(floor_body)

	var grass_mesh := _create_grass_clump_mesh()
	var grass_material := StandardMaterial3D.new()
	# One neutral metallic-silver material only: no texture, vertex colours,
	# painted colour variation, or per-instance colour data.
	grass_material.albedo_color = Color(0.58, 0.60, 0.62)
	grass_material.metallic = 0.88
	grass_material.roughness = 0.38
	grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_material.metallic_specular = 0.7
	grass_mesh.surface_set_material(0, grass_material)

	var chunk_size := 50.0
	var clumps_per_chunk := 3000
	var chunks_x := int(WORLD_WIDTH / chunk_size)
	var chunks_z := int(WORLD_DEPTH / chunk_size)
	var random := RandomNumberGenerator.new()
	random.seed = 8042026

	for chunk_z in range(chunks_z):
		for chunk_x in range(chunks_x):
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = grass_mesh
			multimesh.instance_count = clumps_per_chunk
			for instance_index in range(clumps_per_chunk):
				var local_x := random.randf_range(0.35, chunk_size - 0.35)
				var local_z := random.randf_range(0.35, chunk_size - 0.35)
				var rotation_y := random.randf_range(0.0, TAU)
				var scale_value := random.randf_range(0.82, 1.18)
				var transform := Transform3D(
					Basis(Vector3.UP, rotation_y).scaled(Vector3.ONE * scale_value),
					Vector3(
						-chunk_size * 0.5 + local_x,
						0.015,
						-chunk_size * 0.5 + local_z
					)
				)
				multimesh.set_instance_transform(instance_index, transform)

			var grass_chunk := MultiMeshInstance3D.new()
			grass_chunk.name = "GrassGeometry_%02d_%02d" % [chunk_x, chunk_z]
			grass_chunk.multimesh = multimesh
			grass_chunk.position = Vector3(
				-chunk_size * 0.5 + chunk_x * chunk_size + chunk_size * 0.5,
				0.0,
				-chunk_size * 0.5 + chunk_z * chunk_size + chunk_size * 0.5
			)
			grass_chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grass_chunk.visibility_range_end = 240.0
			grass_chunk.visibility_range_end_margin = 20.0
			add_child(grass_chunk)


func _create_grass_clump_mesh() -> ArrayMesh:
	# Four separate, tapered leaves per plant. Each leaf has a curved middle
	# section and a naturally swept tip; the shared mesh is instanced across
	# the full site to avoid creating a Node for every individual plant.
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var leaf_count := 4
	var segments := 3
	for leaf_index in range(leaf_count):
		var angle := TAU * float(leaf_index) / float(leaf_count)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var height := 0.14 + 0.045 * float((leaf_index * 7) % 4) / 3.0
		var sweep := 0.045 + 0.025 * float((leaf_index * 3) % 3) / 2.0
		var base_width := 0.012
		var base_index := vertices.size()
		for segment_index in range(segments + 1):
			var t := float(segment_index) / float(segments)
			var rise := height * t
			var bend := sweep * t * t
			var center := direction * bend + Vector3.UP * rise
			var width := base_width * (1.0 - t) + 0.0008
			vertices.append(center - side * width)
			vertices.append(center + side * width)
		for segment_index in range(segments):
			var row := base_index + segment_index * 2
			indices.append_array(PackedInt32Array([
				row, row + 2, row + 1,
				row + 1, row + 2, row + 3
			]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0.0, 0.0, 0.0)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("character_profile", "same_first_person_capsule_controller_as_company_campus")
	player.set_meta("walk_speed_max_metres_per_second", WALK_SPEED)
	player.set_meta("run_speed_max_metres_per_second", RUN_SPEED)
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	var collision := CollisionShape3D.new()
	collision.name = "Humanoid_Collision"
	collision.shape = capsule
	collision.position.y = CAPSULE_HEIGHT * 0.5
	player.add_child(collision)
	camera_pivot = Node3D.new()
	camera_pivot.name = "FirstPersonCameraPivot"
	camera_pivot.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 75.0
	camera.near = 0.1
	# The plot diagonal is about 1,281 m; this range can see across the full site.
	camera.far = 1400.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_pivot.add_child(camera)
	add_child(player)
	camera.make_current()


func _build_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "WorldControlsLayer"
	layer.layer = 20
	add_child(layer)
	var root := Control.new()
	root.name = "WorldControls"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var back := Button.new()
	back.name = "BackToLanding"
	back.text = "BACK"
	back.position = Vector2(18.0, 18.0)
	back.custom_minimum_size = Vector2(86.0, 42.0)
	_style_button(back)
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)

	joystick = WorldJoystick.new()
	joystick.name = "MovementJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_right = 0.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 22.0
	joystick.offset_top = -290.0
	joystick.offset_right = 286.0
	joystick.offset_bottom = -26.0
	joystick.axis_changed = _on_joystick_changed
	root.add_child(joystick)

	jump_button = Button.new()
	jump_button.name = "JumpButton"
	jump_button.text = "JUMP"
	jump_button.anchor_left = 1.0
	jump_button.anchor_top = 1.0
	jump_button.anchor_right = 1.0
	jump_button.anchor_bottom = 1.0
	jump_button.offset_left = -112.0
	jump_button.offset_top = -158.0
	jump_button.offset_right = -22.0
	jump_button.offset_bottom = -108.0
	_style_button(jump_button)
	jump_button.pressed.connect(_request_jump)
	root.add_child(jump_button)

	run_button = Button.new()
	run_button.name = "RunButton"
	run_button.text = "RUN"
	run_button.toggle_mode = true
	run_button.anchor_left = 1.0
	run_button.anchor_top = 1.0
	run_button.anchor_right = 1.0
	run_button.anchor_bottom = 1.0
	run_button.offset_left = -112.0
	run_button.offset_top = -96.0
	run_button.offset_right = -22.0
	run_button.offset_bottom = -46.0
	_style_button(run_button)
	run_button.toggled.connect(_on_run_toggled)
	root.add_child(run_button)


func _ensure_movement_input_actions() -> void:
	var bindings := {
		"move_left": KEY_A,
		"move_right": KEY_D,
		"move_forward": KEY_W,
		"move_back": KEY_S
	}
	for action_name in bindings:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var key_event := InputEventKey.new()
		key_event.keycode = bindings[action_name]
		if not InputMap.action_has_event(action_name, key_event):
			InputMap.action_add_event(action_name, key_event)


func _style_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("#F4EFE6"))
	for state in ["normal", "hover", "pressed", "focus", "toggled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#292D2F") if state != "pressed" and state != "toggled" else Color("#755126")
		style.border_color = Color("#B88A4B")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)


func _on_joystick_changed(value: Vector2) -> void:
	move_axis = value


func _on_run_toggled(enabled: bool) -> void:
	sprinting = enabled


func _request_jump() -> void:
	if is_instance_valid(player) and player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var keyboard_axis := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction_input := move_axis if move_axis.length_squared() > 0.0025 else keyboard_axis
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var direction := (right * direction_input.x + forward * direction_input.y).normalized()
	var running := sprinting or Input.is_key_pressed(KEY_SHIFT)
	var speed := RUN_SPEED if running else WALK_SPEED
	var target := direction * speed
	var current := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var acceleration := RUN_ACCELERATION if running and direction.length_squared() > 0.0 else WALK_ACCELERATION
	if direction.is_zero_approx():
		acceleration = DECELERATION
	var smoothed := current.move_toward(target, acceleration * delta)
	player.velocity.x = smoothed.x
	player.velocity.z = smoothed.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	if Input.is_key_pressed(KEY_SPACE) and player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -WORLD_WIDTH * 0.5 + 1.0, WORLD_WIDTH * 0.5 - 1.0)
	player.global_position.z = clampf(player.global_position.z, -WORLD_DEPTH * 0.5 + 1.0, WORLD_DEPTH * 0.5 - 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_on_back_pressed()
	elif event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.42 and event.position.y < get_viewport().get_visible_rect().size.y - 180.0:
			look_touch_index = event.index
			last_look_position = event.position
		elif not event.pressed and event.index == look_touch_index:
			look_touch_index = -1
	elif event is InputEventScreenDrag and event.index == look_touch_index:
		var movement: Vector2 = event.position - last_look_position
		last_look_position = event.position
		_apply_look(movement)


func _apply_look(relative: Vector2) -> void:
	yaw -= relative.x * LOOK_SENSITIVITY
	pitch = clampf(pitch - relative.y * LOOK_SENSITIVITY, deg_to_rad(-85.0), deg_to_rad(85.0))
	if is_instance_valid(player):
		player.rotation.y = yaw
	if is_instance_valid(camera_pivot):
		camera_pivot.rotation.x = pitch


func _on_back_pressed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	back_requested.emit()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
