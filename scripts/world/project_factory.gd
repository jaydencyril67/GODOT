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
	set_meta("project_factory_ground_generation_at_runtime", false)
	set_meta("project_factory_uses_shared_campus_grass", false)
	set_meta("project_factory_movement_source", "company_campus_first_person_character_controller")
	set_meta("project_factory_uses_imported_assets", false)
	set_meta("project_factory_ready", false)
	set_meta("project_factory_empty_workspace", true)
	set_meta("project_factory_gate_count", 0)
	set_meta("project_factory_gate_previews_removed", true)
	set_meta("project_factory_build_mode", "frame_budgeted_staged_loading")
	set_meta("project_factory_performance_profile", "mobile_clear_midday_with_grass_geometry_shadows")
	set_meta("project_factory_loading_stage", "environment")
	set_meta("project_factory_uses_shared_campus_environment", true)
	_build_environment()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "authored_grass_geometry")
	var authored_floor := get_node_or_null("Project_Factory_Grass_Geometry")
	set_meta("project_factory_grass_floor_scene_loaded", is_instance_valid(authored_floor))
	set_meta("project_factory_grass_floor_authored", is_instance_valid(authored_floor) and bool(authored_floor.get_meta("geometry_only_floor", false)))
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
