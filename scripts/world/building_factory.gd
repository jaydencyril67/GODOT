extends Node3D
## Login-free architectural worksite. The map is half the dimensions of one
## campus plot and deliberately starts empty for manual building construction.

signal back_requested

const JoystickScript = preload("res://scripts/world/campus_joystick.gd")

const MAP_WIDTH := 94.0
const MAP_DEPTH := 69.0
const MAP_HALF_WIDTH := MAP_WIDTH * 0.5
const MAP_HALF_DEPTH := MAP_DEPTH * 0.5
const WALK_SPEED := 2.5
const RUN_SPEED := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const DECELERATION := 20.0
const GRAVITY := 9.8
const EYE_HEIGHT := 1.62
const LOOK_SENSITIVITY := 0.0055
const GOD_VIEW_HEIGHT := 88.0
const GOD_VIEW_DEFAULT_SIZE := 78.0
const GOD_VIEW_MIN_SIZE := 36.0
const GOD_VIEW_MAX_SIZE := 112.0
const GOD_VIEW_PAN_SPEED := 22.0

var player: CharacterBody3D
var player_camera: Camera3D
var god_view_camera: Camera3D
var movement_joystick: Control
var mode_toggle_button: Button
var god_view_zoom_in_button: Button
var god_view_zoom_out_button: Button
var view_hint_label: Label
var active_view_mode := "character"
var camera_yaw := 0.0
var camera_pitch := 0.0
var camera_touch_index := -1
var mouse_look_active := false
var god_view_target := Vector3.ZERO
var sprint_requested := false


func _ready() -> void:
	set_meta("building_factory", true)
	set_meta("account_required", false)
	set_meta("login_required", false)
	set_meta("map_dimensions_metres", Vector2(MAP_WIDTH, MAP_DEPTH))
	set_meta("map_area_square_metres", MAP_WIDTH * MAP_DEPTH)
	set_meta("campus_plot_dimensions_metres", Vector2(MAP_WIDTH * 2.0, MAP_DEPTH * 2.0))
	set_meta("map_is_half_campus_plot_dimensions", true)
	set_meta("initial_building_count", 0)
	set_meta("construction_mode", "manual_step_by_step")
	set_meta("character_controller", "campus_first_person_eye_only")
	set_meta("character_walk_speed_metres_per_second", WALK_SPEED)
	set_meta("god_view_mode", "orthographic_top_down")
	set_meta("mobile_performance_profile", "single_grid_multimesh_no_realtime_shadows")

	_build_environment()
	_build_worksite_map()
	_build_character()
	_build_cameras()
	_build_interface()
	_update_character_camera()
	_update_god_view_camera()


func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "BuildingFactoryEnvironment"
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#31516D")
	sky_material.sky_horizon_color = Color("#B6C7D1")
	sky_material.ground_bottom_color = Color("#343B40")
	sky_material.ground_horizon_color = Color("#9BA8A9")
	sky_material.sky_curve = 0.18
	sky_material.sky_energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.78
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	world_environment.environment = environment
	add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.name = "FactorySoftDaylight"
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_color = Color("#FFF1DD")
	sunlight.light_energy = 1.15
	sunlight.shadow_enabled = false
	add_child(sunlight)


func _build_worksite_map() -> void:
	var worksite_floor := MeshInstance3D.new()
	worksite_floor.name = "FactoryWorksiteFloor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(MAP_WIDTH, MAP_DEPTH)
	floor_mesh.subdivide_width = 1
	floor_mesh.subdivide_depth = 1
	worksite_floor.mesh = floor_mesh
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#596168")
	floor_material.roughness = 0.96
	floor_material.metallic = 0.0
	floor_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	worksite_floor.material_override = floor_material
	worksite_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	worksite_floor.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	worksite_floor.set_meta("surface_role", "empty_manual_building_worksite")
	add_child(worksite_floor)

	var ground_body := StaticBody3D.new()
	ground_body.name = "FactoryGroundCollider"
	ground_body.position.y = -0.5
	var ground_collision := CollisionShape3D.new()
	ground_collision.name = "FactoryGroundCollision"
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(MAP_WIDTH, 1.0, MAP_DEPTH)
	ground_collision.shape = ground_shape
	ground_body.add_child(ground_collision)
	add_child(ground_body)

	_build_grid()
	_build_map_boundaries()
	set_meta("floor_mesh_count", 1)
	set_meta("grid_render_batches", 1)
	set_meta("grid_spacing_metres", 5.0)
	set_meta("realtime_shadows_enabled", false)


func _build_grid() -> void:
	# One MultiMesh batches every five-metre guide line into a single draw.
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3.ONE
	var line_material := StandardMaterial3D.new()
	line_material.albedo_color = Color(0.82, 0.86, 0.88, 0.34)
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mesh.material = line_material

	var transforms: Array[Transform3D] = []
	for x in range(-45, 46, 5):
		var axis_strength := x == 0
		transforms.append(Transform3D(
			Basis().scaled(Vector3(0.018 if not axis_strength else 0.045, 0.012, MAP_DEPTH)),
			Vector3(float(x), 0.012, 0.0)
		))
	for z in range(-30, 31, 5):
		var axis_strength := z == 0
		transforms.append(Transform3D(
			Basis().scaled(Vector3(MAP_WIDTH, 0.012, 0.018 if not axis_strength else 0.045)),
			Vector3(0.0, 0.012, float(z))
		))

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = line_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])

	var grid := MultiMeshInstance3D.new()
	grid.name = "FactoryMeasurementGrid"
	grid.multimesh = multimesh
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	grid.set_meta("grid_spacing_metres", 5.0)
	grid.set_meta("single_multimesh_batch", true)
	add_child(grid)

	var boundary_material := StandardMaterial3D.new()
	boundary_material.albedo_color = Color("#C58A3A")
	boundary_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_boundary_bar("FactoryBoundaryNorth", Vector3(MAP_WIDTH, 0.12, 0.16), Vector3(0.0, 0.07, -MAP_HALF_DEPTH), boundary_material)
	_add_boundary_bar("FactoryBoundarySouth", Vector3(MAP_WIDTH, 0.12, 0.16), Vector3(0.0, 0.07, MAP_HALF_DEPTH), boundary_material)
	_add_boundary_bar("FactoryBoundaryWest", Vector3(0.16, 0.12, MAP_DEPTH), Vector3(-MAP_HALF_WIDTH, 0.07, 0.0), boundary_material)
	_add_boundary_bar("FactoryBoundaryEast", Vector3(0.16, 0.12, MAP_DEPTH), Vector3(MAP_HALF_WIDTH, 0.07, 0.0), boundary_material)


func _add_boundary_bar(node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
	var bar := MeshInstance3D.new()
	bar.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	bar.mesh = mesh
	bar.position = local_position
	bar.material_override = material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(bar)


func _build_map_boundaries() -> void:
	set_meta("map_boundary", "four_low_profile_measurement_edges")
	set_meta("map_bounds_x", Vector2(-MAP_HALF_WIDTH, MAP_HALF_WIDTH))
	set_meta("map_bounds_z", Vector2(-MAP_HALF_DEPTH, MAP_HALF_DEPTH))


func _build_character() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0.0, 0.0, 22.0)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("motion_model", "continuous_velocity")
	player.set_meta("visual_body_mode", "eye_only_first_person")
	player.set_meta("movement_source", "same_campus_style_mobile_joystick_and_touch_look")

	var collision := CollisionShape3D.new()
	collision.name = "Humanoid_Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.84
	collision.shape = capsule
	collision.position.y = 0.92
	player.add_child(collision)
	add_child(player)
	player.get_global_transform_interpolated()
	player.reset_physics_interpolation()


func _build_cameras() -> void:
	player_camera = Camera3D.new()
	player_camera.name = "CharacterViewCamera"
	player_camera.fov = 78.0
	player_camera.near = 0.08
	player_camera.far = 145.0
	player_camera.cull_mask = 1
	player_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(player_camera)
	player_camera.make_current()

	god_view_camera = Camera3D.new()
	god_view_camera.name = "GodViewCamera"
	god_view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	god_view_camera.size = GOD_VIEW_DEFAULT_SIZE
	god_view_camera.near = 0.1
	god_view_camera.far = 145.0
	god_view_camera.cull_mask = 1
	god_view_camera.current = false
	add_child(god_view_camera)
	god_view_camera.set_meta("camera_mode", "true_top_down_orthographic")
	god_view_camera.set_meta("zoom_min", GOD_VIEW_MIN_SIZE)
	god_view_camera.set_meta("zoom_max", GOD_VIEW_MAX_SIZE)


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BuildingFactoryInterface"
	layer.layer = 30
	add_child(layer)

	var root := Control.new()
	root.name = "BuildingFactoryOverlay"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var back_button := _make_ui_button("‹  BACK", Vector2(16.0, 14.0), Vector2(104.0, 44.0))
	back_button.name = "FactoryBackButton"
	back_button.pressed.connect(_on_back_pressed)
	root.add_child(back_button)

	var heading := Label.new()
	heading.name = "FactoryHeading"
	heading.text = "BUILDING FACTORY"
	heading.position = Vector2(16.0, 67.0)
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("#F5F2EA"))
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(heading)

	var dimensions := Label.new()
	dimensions.name = "FactoryMapDimensions"
	dimensions.text = "EMPTY WORKSITE  •  94 m × 69 m"
	dimensions.position = Vector2(17.0, 92.0)
	dimensions.add_theme_font_size_override("font_size", 10)
	dimensions.add_theme_color_override("font_color", Color("#D2A15C"))
	dimensions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dimensions)

	mode_toggle_button = _make_ui_button("GOD VIEW", Vector2(-154.0, 14.0), Vector2(138.0, 44.0))
	mode_toggle_button.name = "ViewModeToggleButton"
	mode_toggle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mode_toggle_button.pressed.connect(toggle_view_mode)
	root.add_child(mode_toggle_button)

	god_view_zoom_in_button = _make_ui_button("+", Vector2(-58.0, 72.0), Vector2(44.0, 44.0))
	god_view_zoom_in_button.name = "GodViewZoomInButton"
	god_view_zoom_in_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	god_view_zoom_in_button.visible = false
	god_view_zoom_in_button.pressed.connect(_zoom_god_view_in)
	root.add_child(god_view_zoom_in_button)

	god_view_zoom_out_button = _make_ui_button("−", Vector2(-58.0, 122.0), Vector2(44.0, 44.0))
	god_view_zoom_out_button.name = "GodViewZoomOutButton"
	god_view_zoom_out_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	god_view_zoom_out_button.visible = false
	god_view_zoom_out_button.pressed.connect(_zoom_god_view_out)
	root.add_child(god_view_zoom_out_button)

	view_hint_label = Label.new()
	view_hint_label.name = "ViewControlsHint"
	view_hint_label.position = Vector2(18.0, -24.0)
	view_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	view_hint_label.add_theme_font_size_override("font_size", 9)
	view_hint_label.add_theme_color_override("font_color", Color("#F1EEE7"))
	view_hint_label.text = "LEFT STICK: MOVE     DRAG RIGHT SIDE: LOOK"
	view_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(view_hint_label)

	movement_joystick = JoystickScript.new() as Control
	movement_joystick.name = "MovementJoystick"
	movement_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)
	root.add_child(movement_joystick)


func _make_ui_button(caption: String, button_position: Vector2, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = button_position
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("#F5F2EA"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1A252D")
		style.border_color = Color("#C58A3A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(9)
		if state == "hover":
			style.bg_color = Color("#263A45")
		elif state == "pressed":
			style.bg_color = Color("#354D56")
		button.add_theme_stylebox_override(state, style)
	return button


func _on_back_pressed() -> void:
	back_requested.emit()


func toggle_view_mode() -> void:
	set_view_mode("god" if active_view_mode == "character" else "character")


func set_view_mode(mode: String) -> void:
	if mode not in ["character", "god"]:
		return
	active_view_mode = mode
	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	if mode == "god":
		god_view_target = Vector3.ZERO
		_update_god_view_camera()
		god_view_camera.make_current()
		mode_toggle_button.text = "CHARACTER VIEW"
		god_view_zoom_in_button.show()
		god_view_zoom_out_button.show()
		view_hint_label.text = "LEFT STICK: PAN     DRAG RIGHT SIDE: PAN     + / −: ZOOM"
	else:
		player_camera.make_current()
		mode_toggle_button.text = "GOD VIEW"
		god_view_zoom_in_button.hide()
		god_view_zoom_out_button.hide()
		view_hint_label.text = "LEFT STICK: MOVE     DRAG RIGHT SIDE: LOOK"
	set_meta("active_view_mode", active_view_mode)


func get_view_mode() -> String:
	return active_view_mode


func _zoom_god_view_in() -> void:
	if not is_instance_valid(god_view_camera):
		return
	god_view_camera.size = clampf(god_view_camera.size - 8.0, GOD_VIEW_MIN_SIZE, GOD_VIEW_MAX_SIZE)


func _zoom_god_view_out() -> void:
	if not is_instance_valid(god_view_camera):
		return
	god_view_camera.size = clampf(god_view_camera.size + 8.0, GOD_VIEW_MIN_SIZE, GOD_VIEW_MAX_SIZE)


func _get_move_input() -> Vector2:
	if is_instance_valid(movement_joystick):
		var value: Variant = movement_joystick.call("get_value")
		if value is Vector2 and value != Vector2.ZERO:
			return value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _physics_process(delta: float) -> void:
	if active_view_mode != "character" or not is_instance_valid(player):
		if is_instance_valid(player):
			player.velocity = Vector3.ZERO
		return

	var move_input := _get_move_input()
	var moving := move_input.length_squared() > 0.0001
	var sprinting := (sprint_requested or Input.is_key_pressed(KEY_SHIFT)) and moving
	var direction_forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var direction_right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var direction := direction_right * move_input.x + direction_forward * move_input.y
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()
	var target_speed := RUN_SPEED if sprinting else WALK_SPEED
	var target_velocity := direction * target_speed * clampf(move_input.length(), 0.0, 1.0)
	var current_horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var response := RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var horizontal := current_horizontal.move_toward(target_velocity, (response if moving else DECELERATION) * delta)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -MAP_HALF_WIDTH + 1.0, MAP_HALF_WIDTH - 1.0)
	player.global_position.z = clampf(player.global_position.z, -MAP_HALF_DEPTH + 1.0, MAP_HALF_DEPTH - 1.0)
	player.rotation.y = -camera_yaw


func _process(delta: float) -> void:
	if active_view_mode == "character":
		_update_character_camera()
	else:
		var pan_input := _get_move_input()
		if pan_input.length_squared() > 0.0001:
			god_view_target += Vector3(pan_input.x, 0.0, -pan_input.y) * GOD_VIEW_PAN_SPEED * delta
			_clamp_god_view_target()
		_update_god_view_camera()


func _update_character_camera() -> void:
	if not is_instance_valid(player_camera) or not is_instance_valid(player):
		return
	var player_transform := player.get_global_transform_interpolated()
	player_camera.global_position = player_transform.origin + Vector3.UP * EYE_HEIGHT
	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	player_camera.look_at(player_camera.global_position + look_direction, Vector3.UP)


func _update_god_view_camera() -> void:
	if not is_instance_valid(god_view_camera):
		return
	god_view_camera.global_position = god_view_target + Vector3.UP * GOD_VIEW_HEIGHT
	god_view_camera.look_at(god_view_target, Vector3.FORWARD)


func _clamp_god_view_target() -> void:
	god_view_target.x = clampf(god_view_target.x, -MAP_HALF_WIDTH * 0.35, MAP_HALF_WIDTH * 0.35)
	god_view_target.z = clampf(god_view_target.z, -MAP_HALF_DEPTH * 0.35, MAP_HALF_DEPTH * 0.35)


func _unhandled_input(event: InputEvent) -> void:
	var viewport_width := get_viewport().get_visible_rect().size.x
	var camera_start_x := maxf(220.0, viewport_width * 0.48)

	if event is InputEventScreenTouch:
		if event.pressed and event.position.x >= camera_start_x and camera_touch_index == -1:
			camera_touch_index = event.index
		elif not event.pressed and event.index == camera_touch_index:
			camera_touch_index = -1
	elif event is InputEventScreenDrag and event.index == camera_touch_index:
		if active_view_mode == "character":
			_rotate_character_camera(event.relative)
		else:
			_pan_god_view(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_look_active = event.pressed and event.position.x >= camera_start_x
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		if active_view_mode == "character":
			_rotate_character_camera(event.relative)
		else:
			_pan_god_view(event.relative)


func _rotate_character_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * LOOK_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * LOOK_SENSITIVITY * 0.72, -0.45, 1.25)


func _pan_god_view(relative_motion: Vector2) -> void:
	if not is_instance_valid(god_view_camera):
		return
	var viewport_height := maxf(1.0, get_viewport().get_visible_rect().size.y)
	var world_per_pixel := god_view_camera.size / viewport_height
	god_view_target.x -= relative_motion.x * world_per_pixel
	god_view_target.z += relative_motion.y * world_per_pixel
	_clamp_god_view_target()
	_update_god_view_camera()
