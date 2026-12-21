extends Node3D

signal back_requested

# 50 hectares = 500,000 m². Equal dimensions keep the World perfectly square.
const WORLD_SIZE := 707.1067811865476
const WORLD_WIDTH := WORLD_SIZE
const WORLD_DEPTH := WORLD_SIZE
const WALK_SPEED := 2.7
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

# The 50-hectare property is divided into an authored 8 x 5 plot grid.
# Corridor and edge dimensions follow the existing Campus road layout.
const WORLD_PLOT_COLUMNS := 8
const WORLD_PLOT_ROWS := 5
const WORLD_PLOT_COUNT := WORLD_PLOT_COLUMNS * WORLD_PLOT_ROWS
const WORLD_ROAD_WIDTH := 12.0
const WORLD_PLOT_EDGE_MARGIN := 6.0
const WORLD_PLOT_WIDTH := (WORLD_WIDTH - 2.0 * WORLD_PLOT_EDGE_MARGIN - (WORLD_PLOT_COLUMNS - 1) * WORLD_ROAD_WIDTH) / WORLD_PLOT_COLUMNS
const WORLD_PLOT_DEPTH := (WORLD_DEPTH - 2.0 * WORLD_PLOT_EDGE_MARGIN - (WORLD_PLOT_ROWS - 1) * WORLD_ROAD_WIDTH) / WORLD_PLOT_ROWS
const WORLD_PLOT_COLUMN_PITCH := WORLD_PLOT_WIDTH + WORLD_ROAD_WIDTH
const WORLD_PLOT_ROW_PITCH := WORLD_PLOT_DEPTH + WORLD_ROAD_WIDTH
const WORLD_ASPHALT_TEXTURE_REPEAT_METRES := 3.0
const WORLD_ASPHALT_MATERIAL = preload("res://scenes/world/world_asphalt_material.tres")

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
	set_meta("world_area_hectares", 50.0)
	set_meta("world_area_square_metres", WORLD_WIDTH * WORLD_DEPTH)
	set_meta("world_dimensions_metres", Vector2(WORLD_WIDTH, WORLD_DEPTH))
	set_meta("ground_design", "40_authored_grass_plots_with_connected_asphalt_roads")
	set_meta("plot_count", WORLD_PLOT_COUNT)
	set_meta("plot_grid_columns", WORLD_PLOT_COLUMNS)
	set_meta("plot_grid_rows", WORLD_PLOT_ROWS)
	set_meta("plot_dimensions_metres", Vector2(WORLD_PLOT_WIDTH, WORLD_PLOT_DEPTH))
	set_meta("road_width_metres", WORLD_ROAD_WIDTH)
	set_meta("road_grid_type", "connected_8x5_plot_grid")
	var world_plots := get_node_or_null("WorldPlots")
	if is_instance_valid(world_plots):
		world_plots.set_meta("plot_count", WORLD_PLOT_COUNT)
		world_plots.set_meta("plot_grid_columns", WORLD_PLOT_COLUMNS)
		world_plots.set_meta("plot_grid_rows", WORLD_PLOT_ROWS)
	else:
		push_error("[World] The authored 40-plot WorldPlots scene is missing.")
	_build_asphalt_road_network()
	_build_player()
	_build_controls()
	_ensure_movement_input_actions()
	set_process(true)
	set_process_input(true)
	set_physics_process(true)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED



func _build_asphalt_road_network() -> void:
	var road_surface := SurfaceTool.new()
	road_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	road_surface.set_material(WORLD_ASPHALT_MATERIAL)

	var road_min_x := -WORLD_WIDTH * 0.5 + WORLD_PLOT_EDGE_MARGIN
	var road_max_x := WORLD_WIDTH * 0.5 - WORLD_PLOT_EDGE_MARGIN
	var road_min_z := -WORLD_DEPTH * 0.5 + WORLD_PLOT_EDGE_MARGIN
	var road_max_z := WORLD_DEPTH * 0.5 - WORLD_PLOT_EDGE_MARGIN
	var road_half_width := WORLD_ROAD_WIDTH * 0.5

	# Horizontal streets run continuously across the full plot grid.
	for row_index in range(WORLD_PLOT_ROWS - 1):
		var road_z := road_min_z + WORLD_PLOT_DEPTH + road_half_width + float(row_index) * WORLD_PLOT_ROW_PITCH
		_append_world_asphalt_quad(
			road_surface,
			road_min_x,
			road_max_x,
			road_z - road_half_width,
			road_z + road_half_width
		)

	# Vertical streets are split at intersections so the merged surface has
	# no overlapping faces where the two road directions meet.
	for column_index in range(WORLD_PLOT_COLUMNS - 1):
		var road_x := road_min_x + WORLD_PLOT_WIDTH + road_half_width + float(column_index) * WORLD_PLOT_COLUMN_PITCH
		var segment_start_z := road_min_z
		for row_index in range(WORLD_PLOT_ROWS - 1):
			var horizontal_road_z := road_min_z + WORLD_PLOT_DEPTH + road_half_width + float(row_index) * WORLD_PLOT_ROW_PITCH
			var intersection_min_z := horizontal_road_z - road_half_width
			var intersection_max_z := horizontal_road_z + road_half_width
			if intersection_min_z > segment_start_z:
				_append_world_asphalt_quad(
					road_surface,
					road_x - road_half_width,
					road_x + road_half_width,
					segment_start_z,
					intersection_min_z
				)
			segment_start_z = intersection_max_z
		if segment_start_z < road_max_z:
			_append_world_asphalt_quad(
				road_surface,
				road_x - road_half_width,
				road_x + road_half_width,
				segment_start_z,
				road_max_z
			)

	road_surface.generate_normals()
	var road_instance := MeshInstance3D.new()
	road_instance.name = "World_Asphalt_Road_Network"
	road_instance.mesh = road_surface.commit()
	if road_instance.mesh == null:
		push_error("[World] Failed to build the connected asphalt road mesh.")
		return
	road_instance.material_override = WORLD_ASPHALT_MATERIAL
	road_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	road_instance.set_meta("road_corridor_count", WORLD_PLOT_COLUMNS + WORLD_PLOT_ROWS - 2)
	road_instance.set_meta("road_intersection_count", (WORLD_PLOT_COLUMNS - 1) * (WORLD_PLOT_ROWS - 1))
	road_instance.set_meta("asphalt_surface_quad_count", (WORLD_PLOT_ROWS - 1) + (WORLD_PLOT_COLUMNS - 1) * WORLD_PLOT_ROWS)
	road_instance.set_meta("road_width_metres", WORLD_ROAD_WIDTH)
	road_instance.set_meta("texture_repeat_metres", WORLD_ASPHALT_TEXTURE_REPEAT_METRES)
	road_instance.set_meta("asphalt_material", "Asphalt025C_1K_PBR")
	road_instance.set_meta("render_strategy", "single_merged_mesh_shared_pbr_material")
	add_child(road_instance)


func _append_world_asphalt_quad(
	surface: SurfaceTool,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float
) -> void:
	var a := Vector3(min_x, 0.035, min_z)
	var b := Vector3(min_x, 0.035, max_z)
	var c := Vector3(max_x, 0.035, max_z)
	var d := Vector3(max_x, 0.035, min_z)
	var min_uv_x := min_x / WORLD_ASPHALT_TEXTURE_REPEAT_METRES
	var max_uv_x := max_x / WORLD_ASPHALT_TEXTURE_REPEAT_METRES
	var min_uv_z := min_z / WORLD_ASPHALT_TEXTURE_REPEAT_METRES
	var max_uv_z := max_z / WORLD_ASPHALT_TEXTURE_REPEAT_METRES
	surface.set_uv(Vector2(min_uv_x, min_uv_z))
	surface.add_vertex(a)
	surface.set_uv(Vector2(min_uv_x, max_uv_z))
	surface.add_vertex(b)
	surface.set_uv(Vector2(max_uv_x, max_uv_z))
	surface.add_vertex(c)
	surface.set_uv(Vector2(min_uv_x, min_uv_z))
	surface.add_vertex(a)
	surface.set_uv(Vector2(max_uv_x, max_uv_z))
	surface.add_vertex(c)
	surface.set_uv(Vector2(max_uv_x, min_uv_z))
	surface.add_vertex(d)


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
	# Match the terrain chunks' 420 m visibility limit; Godot also frustum-culls
	# mesh instances outside the camera's actual view automatically.
	camera.far = 420.0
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
		# A click on a UI control should not recapture the mouse.
		if not _is_world_control_at_position(event.position):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_on_back_pressed()
	elif event is InputEventScreenTouch:
		if event.pressed:
			# Only touches on the free world area may begin camera-look input.
			if not _is_world_control_at_position(event.position) and event.position.x > get_viewport().get_visible_rect().size.x * 0.42 and event.position.y < get_viewport().get_visible_rect().size.y - 180.0:
				look_touch_index = event.index
				last_look_position = event.position
		elif not event.pressed and event.index == look_touch_index:
			look_touch_index = -1
	elif event is InputEventScreenDrag and event.index == look_touch_index:
		var movement: Vector2 = event.position - last_look_position
		last_look_position = event.position
		_apply_look(movement)


func _is_world_control_at_position(screen_position: Vector2) -> bool:
	var controls := get_node_or_null("WorldControlsLayer/WorldControls") as Control
	if controls == null:
		return false
	for child in controls.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree() or control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if control.get_global_rect().has_point(screen_position):
			return true
	return false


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
