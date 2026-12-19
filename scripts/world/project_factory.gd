extends Node3D
signal back_requested
signal setup_completed
const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const StepUp = preload("res://scripts/world/humanoid_step_up_controller.gd")
const CampusEnvironmentProfile = preload("res://scripts/world/campus_environment_profile.gd")
const AREA := 64.0
const HALF := 32.0
const WALK := 2.5
const RUN := 5.5
const GRAVITY := 9.8
const EYE := 1.62
const BENT_EYE := 1.02
const STAND_HEIGHT := 1.84
const BENT_HEIGHT := 1.10
const GRASS_TUFTS_PER_FIELD := 32000
const GRASS_FIELD_COUNT := 4
const GRASS_BUILD_BATCH_SIZE := 8000
const GRASS_BLADE_HEIGHT := 0.042
const GRASS_BLADE_COUNT := 8
const GRASS_EMBED_DEPTH := 0.0
const GRASS_PATCH_RADIUS := 0.182
const GRASS_EDGE_INSET := 0.112
const JUMP := 4.8
const LOOK_SENSITIVITY := 0.004675
var player: CharacterBody3D
var camera: Camera3D
var capsule_node: CollisionShape3D
var joystick: Control
var run_button: Button
var bend_button: Button
var yaw := 0.0
var pitch := 0.0
var eye_height := EYE
var running := false
var camera_touch_id := -1
var camera_touch_start := Vector2.ZERO
var camera_dragging := false
var mouse_look_start := Vector2.ZERO
var mouse_look_active := false
var mouse_look_dragging := false

func _ready() -> void:
	set_meta("project_factory_requires_account", false)
	set_meta("project_factory_view", "walkable_empty_project_work_area")
	set_meta("project_factory_environment_source", "shared_campus_environment_profile")
	set_meta("project_factory_ground_source", "res://scenes/project_factory_grass_floor.tscn")
	set_meta("project_factory_ground_uses_textures", false)
	set_meta("project_factory_ground_geometry_only", true)
	set_meta("project_factory_ground_generation_at_runtime", true)
	set_meta("project_factory_uses_shared_campus_grass", false)
	set_meta("project_factory_movement_source", "company_campus_first_person_character_controller")
	set_meta("project_factory_uses_imported_assets", false)
	set_meta("project_factory_ready", false)
	set_meta("project_factory_empty_workspace", true)
	set_meta("project_factory_gate_count", 0)
	set_meta("project_factory_gate_previews_removed", true)
	set_meta("project_factory_build_mode", "frame_budgeted_staged_loading")
	set_meta("project_factory_performance_profile", "mobile_clear_midday_with_shared_mesh_grass_shadows")
	set_meta("project_factory_loading_stage", "environment")
	set_meta("project_factory_uses_shared_campus_environment", true)
	_build_environment()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "authored_grass_geometry")
	var authored_floor := get_node_or_null("Project_Factory_Grass_Geometry") as Node3D
	if not is_instance_valid(authored_floor):
		push_error("[Project Factory] The authored walkable grass-floor scene could not be loaded.")
		return
	await _build_factory_grass_geometry(authored_floor)
	set_meta("project_factory_grass_floor_scene_loaded", true)
	set_meta("project_factory_grass_floor_authored", bool(authored_floor.get_meta("geometry_only_floor", false)))
	set_meta("project_factory_grass_geometry_instances", int(authored_floor.get_meta("grass_geometry_instances", 0)))
	set_meta("project_factory_grass_blade_instances", int(authored_floor.get_meta("grass_blade_instances", 0)))
	set_meta("project_factory_grass_mesh_reused", bool(authored_floor.get_meta("grass_mesh_reused", false)))
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "player")
	_build_player()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "camera")
	_build_camera()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "controls")
	_build_controls()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "finalizing")
	_update_camera()
	set_meta("project_factory_studio_geometry_removed", true)
	set_meta("project_factory_world_labels_removed", true)
	set_meta("project_factory_ready", true)
	set_meta("project_factory_loading_stage", "complete")
	set_meta("project_factory_build_batches_completed", 5)
	set_meta("project_factory_walkable_area_metres", Vector2(AREA, AREA))
	set_meta("project_factory_walk_speed", WALK)
	set_meta("project_factory_run_speed", RUN)
	setup_completed.emit()

func _build_environment() -> void:
	# Reuse the exact campus midday profile; the smaller factory does not need fog.
	CampusEnvironmentProfile.add_to_scene(
		self,
		"Campus_Matched_World_Environment",
		"Campus_Matched_Soft_Daylight",
		false
	)
	# The factory grass is real geometry, so retain directional shadows here
	# without changing the campus-wide mobile lighting profile.
	var factory_sun := get_node_or_null("Campus_Matched_Soft_Daylight") as DirectionalLight3D
	if is_instance_valid(factory_sun):
		factory_sun.shadow_enabled = true
		factory_sun.directional_shadow_max_distance = 64.0
	set_meta("environment_realtime_shadow_maps", is_instance_valid(factory_sun) and factory_sun.shadow_enabled)
	set_meta("project_factory_directional_shadows_enabled", is_instance_valid(factory_sun) and factory_sun.shadow_enabled)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0, 0, 25)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = StepUp.MAX_STEP_HEIGHT_METRES + StepUp.FLOOR_SNAP_PADDING_METRES
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("walk_speed_max_metres_per_second", WALK)
	player.set_meta("run_speed_max_metres_per_second", RUN)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = STAND_HEIGHT
	capsule_node = CollisionShape3D.new()
	capsule_node.name = "Humanoid_Collision"
	capsule_node.shape = capsule
	capsule_node.position.y = STAND_HEIGHT * 0.5
	player.add_child(capsule_node)
	add_child(player)
	player.get_global_transform_interpolated()
	player.reset_physics_interpolation()

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.fov = 78.0
	camera.near = 0.08
	camera.far = 100.0
	camera.cull_mask = 1
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()

func _build_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Project_Factory_Controls_Layer"
	layer.layer = 30
	add_child(layer)
	var root := Control.new()
	root.name = "ProjectFactoryHUD"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var back := Button.new()
	back.name = "BackButton"
	back.text = "BACK"
	back.position = Vector2(20, 48)
	back.custom_minimum_size = Vector2(100, 42)
	back.focus_mode = Control.FOCUS_NONE
	back.tooltip_text = "Return to the landing page"
	back.add_theme_font_size_override("font_size", 11)
	back.add_theme_color_override("font_color", Color.WHITE)
	back.add_theme_stylebox_override("normal", _button_style(Color("#27363B")))
	back.add_theme_stylebox_override("hover", _button_style(Color("#3C5056")))
	back.add_theme_stylebox_override("pressed", _button_style(Color("#C58A3A")))
	back.pressed.connect(func(): back_requested.emit())
	root.add_child(back)
	joystick = JoystickScript.new() as Control
	joystick.name = "MovementJoystick"
	joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 22.0
	joystick.offset_top = -257.2
	joystick.offset_right = 257.2
	joystick.offset_bottom = -22.0
	joystick.custom_minimum_size = Vector2(235.2, 235.2)
	root.add_child(joystick)
	run_button = _action_button("RUN", "SprintButton", -198.0)
	run_button.toggle_mode = true
	run_button.toggled.connect(_set_running)
	root.add_child(run_button)
	var jump := _action_button("JUMP", "JumpButton", -290.0)
	jump.pressed.connect(_jump)
	root.add_child(jump)
	bend_button = _action_button("BEND", "BendButton", -106.0)
	bend_button.toggle_mode = true
	bend_button.toggled.connect(_set_bent)
	root.add_child(bend_button)
	set_meta("project_factory_has_campus_joystick", true)
	set_meta("project_factory_has_run_jump_bend", true)

func _action_button(caption: String, node_name: String, top: float) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 270
	button.offset_top = top
	button.offset_right = 352
	button.offset_bottom = top + 82
	button.custom_minimum_size = Vector2(82, 82)
	button.size = Vector2(82, 82)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color("#173B42")))
	button.add_theme_stylebox_override("hover", _button_style(Color("#24515A")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#28745F")))
	return button

func _button_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color("#A9C6C6", 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	return style

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var input_value := _move_input()
	var sprinting := (running or Input.is_key_pressed(KEY_SHIFT)) and input_value.length_squared() > 0.0
	var target := _velocity_for_input(input_value, sprinting)
	var current := Vector3(player.velocity.x, 0, player.velocity.z)
	var acceleration := 20.0 if target.length_squared() <= 0.000001 else (18.0 if sprinting else 16.0)
	var blended := current.move_toward(target, acceleration * delta)
	player.velocity.x = blended.x
	player.velocity.z = blended.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	if player.is_on_floor():
		StepUp.try_step_up(player, Vector3(player.velocity.x, 0, player.velocity.z) * delta)
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -HALF + 1, HALF - 1)
	player.global_position.z = clampf(player.global_position.z, -HALF + 1, HALF - 1)
	player.rotation.y = -yaw

func _process(_delta: float) -> void:
	_update_camera()

func _move_input() -> Vector2:
	if is_instance_valid(joystick):
		var value: Variant = joystick.call("get_value")
		if value is Vector2 and value != Vector2.ZERO:
			return value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

func _velocity_for_input(value: Vector2, sprinting: bool) -> Vector3:
	var strength := clampf(value.length(), 0.0, 1.0)
	if strength <= 0.0:
		return Vector3.ZERO
	var forward := Vector3(sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, sin(yaw))
	var direction := right * value.x + forward * value.y
	if direction.length_squared() <= 0.000001:
		return Vector3.ZERO
	var speed := strength * 4.0 if strength <= 0.25 else 1.0 + (strength - 0.25) * 2.0
	return direction.normalized() * (speed * RUN / WALK if sprinting else speed)

func _set_running(pressed: bool) -> void:
	running = pressed
	if is_instance_valid(run_button):
		run_button.modulate = Color("#B7F3D8") if pressed else Color.WHITE

func _jump() -> void:
	if is_instance_valid(player) and player.is_on_floor():
		player.velocity.y = JUMP

func _set_bent(pressed: bool) -> void:
	if not is_instance_valid(capsule_node):
		return
	var capsule := capsule_node.shape as CapsuleShape3D
	if capsule == null:
		return
	capsule.height = BENT_HEIGHT if pressed else STAND_HEIGHT
	capsule_node.position.y = capsule.height * 0.5
	eye_height = BENT_EYE if pressed else EYE

func _rotate_camera(motion: Vector2) -> void:
	yaw += motion.x * LOOK_SENSITIVITY
	pitch = clampf(pitch + motion.y * LOOK_SENSITIVITY * 0.72, -1.42, 1.25)

func _update_camera() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player):
		return
	camera.global_position = player.get_global_transform_interpolated().origin + Vector3.UP * eye_height
	var direction := Vector3(sin(yaw) * cos(pitch), -sin(pitch), -cos(yaw) * cos(pitch))
	camera.look_at(camera.global_position + direction, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	var start_x := maxf(220.0, get_viewport().get_visible_rect().size.x * 0.52)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= start_x and camera_touch_id == -1:
				camera_touch_id = touch.index
				camera_touch_start = touch.position
				camera_dragging = false
		elif touch.index == camera_touch_id:
			camera_touch_id = -1
			camera_dragging = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_id:
			var total: Vector2 = drag.position - camera_touch_start
			if total.length() >= 9.0:
				_rotate_camera(total if not camera_dragging else drag.relative)
				camera_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_look_start = event.position
			mouse_look_dragging = false
			mouse_look_active = event.position.x >= start_x
		else:
			mouse_look_active = false
			mouse_look_dragging = false
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total: Vector2 = event.position - mouse_look_start
		if total.length() >= 9.0:
			_rotate_camera(total if not mouse_look_dragging else event.relative)
			mouse_look_dragging = true


func _build_factory_grass_geometry(grass_floor: Node3D) -> void:
	var shared_grass_mesh := _create_factory_grass_tuft_mesh()
	var grass_material := StandardMaterial3D.new()
	grass_material.albedo_color = Color.WHITE
	grass_material.vertex_color_use_as_albedo = true
	grass_material.roughness = 0.84
	grass_material.metallic = 0.0
	grass_material.metallic_specular = 0.30
	grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	shared_grass_mesh.surface_set_material(0, grass_material)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4268127
	var generated_instances := 0

	var generated_coverage_bins := PackedInt32Array()
	generated_coverage_bins.resize(16)
	for coverage_index in range(generated_coverage_bins.size()):
		generated_coverage_bins[coverage_index] = 0

	# Four spatially culled vertical strips share one texture-free tuft mesh.
	# Each strip is 16 m wide and spans the full 64 m floor depth. This keeps
	# every 4x4 coverage cell populated while allowing off-screen strips to cull.
	for strip_index in range(GRASS_FIELD_COUNT):
		var strip_width := AREA / float(GRASS_FIELD_COUNT)
		var start_x := -HALF + strip_width * float(strip_index)
		var columns := int(ceil(sqrt(float(GRASS_TUFTS_PER_FIELD) * 0.25)))
		var rows := int(ceil(float(GRASS_TUFTS_PER_FIELD) / float(columns)))
		var inset_x_start := GRASS_EDGE_INSET if strip_index == 0 else 0.0
		var inset_x_end := GRASS_EDGE_INSET if strip_index == GRASS_FIELD_COUNT - 1 else 0.0
		var inset_z_start := GRASS_EDGE_INSET
		var inset_z_end := GRASS_EDGE_INSET
		var cell_x := (strip_width - inset_x_start - inset_x_end) / float(columns)
		var cell_z := (AREA - inset_z_start - inset_z_end) / float(rows)
		var field_bounds := AABB(
			Vector3(start_x - GRASS_PATCH_RADIUS, -0.01, -HALF - GRASS_PATCH_RADIUS),
			Vector3(strip_width + GRASS_PATCH_RADIUS * 2.0, 0.11, AREA + GRASS_PATCH_RADIUS * 2.0)
		)

		var grass_multimesh := MultiMesh.new()
		grass_multimesh.transform_format = MultiMesh.TRANSFORM_3D
		grass_multimesh.use_colors = true
		grass_multimesh.mesh = shared_grass_mesh
		grass_multimesh.instance_count = GRASS_TUFTS_PER_FIELD
		grass_multimesh.custom_aabb = field_bounds
		# One packed buffer stores each 3D transform (12 floats) plus vertex
		# color (4 floats). Upload once after the staged CPU build rather than
		# making 32,000 individual RenderingServer calls per strip.
		var instance_buffer := PackedFloat32Array()
		instance_buffer.resize(GRASS_TUFTS_PER_FIELD * 16)

		var grass_field := MultiMeshInstance3D.new()
		grass_field.name = "Grass_Blade_Field_%02d" % [strip_index + 1]
		grass_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		grass_field.custom_aabb = field_bounds
		grass_field.gi_mode = 0
		grass_field.set_meta("shared_grass_mesh_resource", true)
		grass_field.set_meta("grass_strip_index", strip_index)
		var first_root_position := Vector3.ZERO
		var last_root_position := Vector3.ZERO
		for batch_start in range(0, GRASS_TUFTS_PER_FIELD, GRASS_BUILD_BATCH_SIZE):
			var batch_end := mini(batch_start + GRASS_BUILD_BATCH_SIZE, GRASS_TUFTS_PER_FIELD)
			for instance_index in range(batch_start, batch_end):
				var column := instance_index % columns
				var grid_row := int(instance_index / columns)
				var x := start_x + inset_x_start + (float(column) + rng.randf_range(0.12, 0.88)) * cell_x
				var z := -HALF + inset_z_start + (float(grid_row) + rng.randf_range(0.12, 0.88)) * cell_z

				# Preserve floor-level bases while allowing each compact tuft to turn freely.
				# Individual leaves carry their own natural lean and height variation.
				var rotation_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
				var blade_scale := Vector3(
					rng.randf_range(0.82, 1.16),
					rng.randf_range(0.82, 1.10),
					rng.randf_range(0.82, 1.16)
				)
				var instance_basis := rotation_basis.scaled(blade_scale)
				var instance_origin := Vector3(x, 0.0, z)
				if instance_index == 0:
					first_root_position = instance_origin
				if instance_index == GRASS_TUFTS_PER_FIELD - 1:
					last_root_position = instance_origin
				if x < -HALF or x > HALF or z < -HALF or z > HALF:
					push_error("[Project Factory] Grass strip %d generated a root outside the walkable floor." % [strip_index])
					return
				var bin_x := clampi(int(floor((x + HALF) / 16.0)), 0, 3)
				var bin_z := clampi(int(floor((z + HALF) / 16.0)), 0, 3)
				generated_coverage_bins[bin_z * 4 + bin_x] += 1
				var buffer_offset := instance_index * 16
				# Transform3D's row-major buffer order: X/Y/Z basis rows and origin.
				instance_buffer[buffer_offset + 0] = instance_basis.x.x
				instance_buffer[buffer_offset + 1] = instance_basis.y.x
				instance_buffer[buffer_offset + 2] = instance_basis.z.x
				instance_buffer[buffer_offset + 3] = instance_origin.x
				instance_buffer[buffer_offset + 4] = instance_basis.x.y
				instance_buffer[buffer_offset + 5] = instance_basis.y.y
				instance_buffer[buffer_offset + 6] = instance_basis.z.y
				instance_buffer[buffer_offset + 7] = instance_origin.y
				instance_buffer[buffer_offset + 8] = instance_basis.x.z
				instance_buffer[buffer_offset + 9] = instance_basis.y.z
				instance_buffer[buffer_offset + 10] = instance_basis.z.z
				instance_buffer[buffer_offset + 11] = instance_origin.z
				var instance_color := Color(
					rng.randf_range(0.82, 1.04),
					rng.randf_range(0.89, 1.10),
					rng.randf_range(0.78, 0.98),
					1.0
				)
				instance_buffer[buffer_offset + 12] = instance_color.r
				instance_buffer[buffer_offset + 13] = instance_color.g
				instance_buffer[buffer_offset + 14] = instance_color.b
				instance_buffer[buffer_offset + 15] = instance_color.a

			generated_instances += batch_end - batch_start
			# Spread the one-time build over frames while this strip remains hidden.
			await get_tree().process_frame

		# Validate and upload the complete transform + color buffer in one operation.
		if instance_buffer.size() != GRASS_TUFTS_PER_FIELD * 16:
			push_error("[Project Factory] Grass strip %d has an invalid packed instance-buffer size." % [strip_index])
			return
		grass_multimesh.buffer = instance_buffer
		grass_field.set_meta("grass_instance_buffer_float_count", instance_buffer.size())
		grass_field.set_meta("grass_first_root_position", first_root_position)
		grass_field.set_meta("grass_last_root_position", last_root_position)
		# Leave visible_instance_count at its Godot default (-1), which draws
		# every allocated instance.
		# Attach the finished MultiMesh only after its CPU-side instance buffer
		# is complete, so the renderer receives one fully populated resource.
		grass_field.multimesh = grass_multimesh
		grass_floor.add_child(grass_field)

	grass_floor.set_meta("geometry_only_floor", true)
	grass_floor.set_meta("uses_textures", false)
	grass_floor.set_meta("authored_scene_only", false)
	grass_floor.set_meta("grass_geometry_style", "dense_low_profile_miniature_elephant_grass_shared_mesh_multimesh")
	grass_floor.set_meta("grass_mesh_reused", true)
	grass_floor.set_meta("grass_field_count", GRASS_FIELD_COUNT)
	grass_floor.set_meta("grass_culling_layout", "four_vertical_strips")
	grass_floor.set_meta("grass_multimesh_buffer_uploaded_after_build", true)
	grass_floor.set_meta("grass_distribution_pattern", "seeded_irregular_full_cell_jitter")
	grass_floor.set_meta("grass_roots_touch_floor_surface", true)
	grass_floor.set_meta("grass_triangles_per_tuft", 18)
	grass_floor.set_meta("grass_expected_total_triangles", generated_instances * 18)
	grass_floor.set_meta("grass_multimesh_draw_batches", GRASS_FIELD_COUNT)
	grass_floor.set_meta("grass_coverage_bins", generated_coverage_bins)
	var generated_coverage_total := 0
	for coverage_count in generated_coverage_bins:
		generated_coverage_total += coverage_count
	grass_floor.set_meta("grass_coverage_total", generated_coverage_total)
	grass_floor.set_meta("grass_geometry_instances", generated_instances)
	grass_floor.set_meta("grass_blades_per_instance", GRASS_BLADE_COUNT)
	grass_floor.set_meta("grass_ground_cover_facets_per_instance", 2)
	grass_floor.set_meta("grass_raised_blades_per_instance", GRASS_BLADE_COUNT)
	grass_floor.set_meta("grass_blade_instances", generated_instances * GRASS_BLADE_COUNT)
	grass_floor.set_meta("grass_blade_height_max_m", GRASS_BLADE_HEIGHT * 1.03 * 1.08)
	grass_floor.set_meta("grass_floor_width_m", AREA)
	grass_floor.set_meta("grass_floor_depth_m", AREA)
	grass_floor.set_meta("grass_roots_embedded_in_ground_m", 0.0)
	grass_floor.set_meta("full_floor_geometry", true)
	grass_floor.set_meta("full_floor_walkable", true)
	grass_floor.set_meta("grass_generation_complete", generated_instances == GRASS_TUFTS_PER_FIELD * GRASS_FIELD_COUNT)
	set_meta("project_factory_grass_generation_complete", generated_instances == GRASS_TUFTS_PER_FIELD * GRASS_FIELD_COUNT)

func _create_factory_grass_tuft_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	# Very shallow, opaque ground-cover geometry closes small gaps between
	# neighbouring clumps. It sits fractions of a millimetre above the floor.
	# Vertex colours provide the colour variation; there are no texture assets.
	var half_size := 0.11
	vertices.append(Vector3(-half_size, 0.00015, -half_size))
	vertices.append(Vector3(half_size, 0.00020, -half_size))
	vertices.append(Vector3(half_size, 0.00035, half_size))
	vertices.append(Vector3(-half_size, 0.00025, half_size))
	for _vertex_index in range(4):
		normals.append(Vector3.UP)
	indices.append_array(PackedInt32Array([0, 2, 1, 0, 3, 2]))
	colors.append(Color(0.075, 0.205, 0.060, 1.0))
	colors.append(Color(0.105, 0.265, 0.070, 1.0))
	colors.append(Color(0.155, 0.325, 0.090, 1.0))
	colors.append(Color(0.090, 0.235, 0.065, 1.0))

	# Eight compact lance-shaped leaves emerge directly from one basal clump.
	# Each blade has two raised facets meeting along a subtle ridge: a narrow
	# base spreads into a slightly curved leaf lamina and closes at one point.
	# Two triangles per blade keep this genuine 3D geometry inexpensive.
	for blade_index in range(GRASS_BLADE_COUNT):
		var phase := float(blade_index)
		var angle := phase * TAU / float(GRASS_BLADE_COUNT) + sin(phase * 1.73 + 0.41) * 0.19
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var width_variation := 0.5 + 0.5 * sin(phase * 1.43 + 0.60)
		var half_width := lerpf(0.00125, 0.00190, width_variation)
		var root_variation := 0.5 + 0.5 * cos(phase * 1.91 + 0.28)
		var root_center := direction * lerpf(0.0015, 0.0045, root_variation)
		var left_root := root_center - side * half_width
		var right_root := root_center + side * half_width

		var height_variation := 0.5 + 0.5 * sin(phase * 2.13 + 0.70)
		var leaf_height := GRASS_BLADE_HEIGHT * (0.90 + 0.13 * height_variation)
		var lean_variation := 0.5 + 0.5 * cos(phase * 1.67 + 0.95)
		var lean_distance := lerpf(0.012, 0.020, lean_variation)
		var ridge := root_center + direction * (lean_distance * 0.48) + side * 0.00055 + Vector3.UP * (leaf_height * 0.56 + 0.0005)
		var tip := root_center + direction * lean_distance + side * 0.0010 + Vector3.UP * leaf_height

		var first_vertex := vertices.size()
		vertices.append_array(PackedVector3Array([left_root, right_root, ridge, tip]))
		var face_normal := (right_root - left_root).cross(tip - left_root).normalized()
		for _leaf_vertex in range(4):
			normals.append(face_normal)

		var leaf_tone := 0.5 + 0.5 * sin(phase * 2.47 + 0.33)
		colors.append(Color(0.075 + leaf_tone * 0.025, 0.190 + leaf_tone * 0.045, 0.050 + leaf_tone * 0.018, 1.0))
		colors.append(Color(0.095 + leaf_tone * 0.030, 0.245 + leaf_tone * 0.050, 0.060 + leaf_tone * 0.020, 1.0))
		colors.append(Color(0.180 + leaf_tone * 0.040, 0.395 + leaf_tone * 0.070, 0.095 + leaf_tone * 0.030, 1.0))
		colors.append(Color(0.270 + leaf_tone * 0.055, 0.480 + leaf_tone * 0.095, 0.120 + leaf_tone * 0.040, 1.0))

		# Index both facets. The shared leaf ridge creates a narrow curved form,
		# and CULL_DISABLED keeps the opaque geometry visible from either side.
		indices.append_array(PackedInt32Array([
			first_vertex, first_vertex + 2, first_vertex + 3,
			first_vertex + 2, first_vertex + 1, first_vertex + 3
		]))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var grass_mesh := ArrayMesh.new()
	grass_mesh.resource_name = "Project_Factory_Shared_Miniature_Elephant_Grass_Tuft"
	grass_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	grass_mesh.set_meta("geometry_only_grass_mesh", true)
	grass_mesh.set_meta("ground_cover_facets_per_tuft", 2)
	grass_mesh.set_meta("raised_blades_per_tuft", GRASS_BLADE_COUNT)
	grass_mesh.set_meta("leaf_facets_per_blade", 2)
	grass_mesh.set_meta("indexed_leaf_vertex_count", GRASS_BLADE_COUNT * 4)
	return grass_mesh
