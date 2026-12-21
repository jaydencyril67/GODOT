extends Node3D

signal back_requested

# 50 hectares = 500,000 m², retaining the original 5:4 map proportions.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const ASPHALT_GROUND_SCENE: PackedScene = preload("res://scenes/world_ground_asphalt.tscn")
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

var player: CharacterBody3D
var camera: Camera3D
var camera_pivot: Node3D
var joystick: Control
var jump_button: Button
var run_button: Button
var ground_button: Button
var asphalt_ground: Node3D
var interlocked_ground: Node3D
var rocky_ground: Node3D
var ground_mode := 2
var move_axis := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var sprinting := false
var look_touch_index := -1
var last_look_position := Vector2.ZERO
var ground_debug_panel: PanelContainer
var ground_debug_label: Label
var ground_press_count := 0
var ground_debug_status := "Waiting for input"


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
	set_meta("ground_design", "weathered_grey_interlocked_pavers_default_with_rocky_and_asphalt_options")
	_build_sky()
	_ensure_ground_references()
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
	sky_material.ground_bottom_color = Color(0.82, 0.86, 0.9)
	sky_material.ground_horizon_color = Color(0.78, 0.83, 0.88)
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.12
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 1.0, 1.0, 1.0)
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldSky"
	world_environment.environment = environment
	add_child(world_environment)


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

	ground_button = Button.new()
	ground_button.name = "GroundTypeButton"
	ground_button.text = "GROUND: INTERLOCK"
	# Trigger as soon as a finger presses the button.
	ground_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	ground_button.mouse_filter = Control.MOUSE_FILTER_STOP
	ground_button.anchor_left = 1.0
	ground_button.anchor_top = 0.0
	ground_button.anchor_right = 1.0
	ground_button.anchor_bottom = 0.0
	ground_button.offset_left = -174.0
	ground_button.offset_top = 18.0
	ground_button.offset_right = -18.0
	ground_button.offset_bottom = 60.0
	_style_button(ground_button)
	# button_down fires directly for both mouse and touchscreen input.
	ground_button.button_down.connect(_toggle_ground_type)
	root.add_child(ground_button)
	_build_ground_debug_panel(root)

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


func _build_ground_debug_panel(root: Control) -> void:
	ground_debug_panel = PanelContainer.new()
	ground_debug_panel.name = "GroundDebugPanel"
	ground_debug_panel.position = Vector2(18.0, 70.0)
	ground_debug_panel.custom_minimum_size = Vector2(410.0, 214.0)
	ground_debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.045, 0.055, 0.92)
	panel_style.border_color = Color("#B88A4B")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 10.0
	panel_style.content_margin_right = 10.0
	panel_style.content_margin_top = 7.0
	panel_style.content_margin_bottom = 7.0
	ground_debug_panel.add_theme_stylebox_override("panel", panel_style)

	var panel_content := VBoxContainer.new()
	panel_content.add_theme_constant_override("separation", 5)
	ground_debug_label = Label.new()
	ground_debug_label.name = "GroundDebugStatus"
	ground_debug_label.add_theme_font_size_override("font_size", 11)
	ground_debug_label.add_theme_color_override("font_color", Color("#F4EFE6"))
	ground_debug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_content.add_child(ground_debug_label)

	var copy_button := Button.new()
	copy_button.name = "CopyGroundDebugReport"
	copy_button.text = "COPY DEBUG REPORT"
	copy_button.custom_minimum_size = Vector2(150.0, 30.0)
	copy_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_button(copy_button)
	copy_button.pressed.connect(_copy_ground_debug_report)
	panel_content.add_child(copy_button)
	ground_debug_panel.add_child(panel_content)
	root.add_child(ground_debug_panel)
	_refresh_ground_debug()


func _ground_node_report(node_path: String) -> String:
	var found := get_node_or_null(NodePath(node_path))
	if found == null:
		return "%s: NOT FOUND (expected Node3D)" % node_path
	return "%s: FOUND (%s), visible=%s" % [node_path, found.get_class(), str(found is Node3D and found.visible)]


func _get_ground_debug_report() -> String:
	var button_valid := is_instance_valid(ground_button)
	var signal_connected := button_valid and ground_button.button_down.is_connected(_toggle_ground_type)
	var parent_node := get_node_or_null("RockyGround")
	var mode_name: String = str(["ROCKY", "ASPHALT", "INTERLOCK"][clampi(ground_mode, 0, 2)])
	var lines := PackedStringArray()
	lines.append("WORLD GROUND SELECTOR DEBUG")
	lines.append("Press count: %d" % ground_press_count)
	lines.append("Button: %s" % ("FOUND" if button_valid else "MISSING"))
	lines.append("button_down signal: %s" % ("CONNECTED" if signal_connected else "NOT CONNECTED"))
	lines.append("Current mode index/name: %d / %s" % [ground_mode, mode_name])
	lines.append("Last status: %s" % ground_debug_status)
	lines.append("World scene: %s" % scene_file_path)
	lines.append("Expected parent RockyGround: %s" % ("FOUND (" + parent_node.get_class() + ")" if parent_node != null else "NOT FOUND"))
	lines.append(_ground_node_report("RockyGround/GroundFloor"))
	lines.append(_ground_node_report("RockyGround/AsphaltGround"))
	lines.append(_ground_node_report("RockyGround/InterlockedGround"))
	lines.append("Expected: all three paths must resolve to Node3D nodes. Asphalt resource: res://scenes/world_ground_asphalt.tscn")
	if parent_node != null:
		var child_names := PackedStringArray()
		for child in parent_node.get_children():
			child_names.append("%s (%s)" % [child.name, child.get_class()])
		lines.append("Actual RockyGround children: " + ", ".join(child_names))
	if not is_instance_valid(rocky_ground) or not is_instance_valid(asphalt_ground) or not is_instance_valid(interlocked_ground):
		lines.append("Diagnosis: at least one expected ground path did not resolve. Compare the actual child names above with the expected paths.")
		lines.append("What the selector needs: RockyGround/GroundFloor, RockyGround/AsphaltGround and RockyGround/InterlockedGround, each as a Node3D.")
	else:
		lines.append("Diagnosis: all three ground references are valid; inspect signal and mode status if switching still fails.")
	return "\n".join(lines)


func _copy_ground_debug_report() -> void:
	var report := _get_ground_debug_report()
	DisplayServer.clipboard_set(report)
	ground_debug_status = "Debug report copied to clipboard"
	_refresh_ground_debug()


func _refresh_ground_debug() -> void:
	if not is_instance_valid(ground_debug_label):
		return
	ground_debug_label.text = _get_ground_debug_report()
func _ensure_ground_references() -> void:
	rocky_ground = get_node_or_null("RockyGround/GroundFloor") as Node3D
	asphalt_ground = get_node_or_null("RockyGround/AsphaltGround") as Node3D
	interlocked_ground = get_node_or_null("RockyGround/InterlockedGround") as Node3D

	# Recover a missing parent-scene instance from the same authored TSCN.
	# This keeps the asphalt geometry/material scene-authored and avoids runtime mesh generation.
	if not is_instance_valid(asphalt_ground):
		var ground_parent := get_node_or_null("RockyGround") as Node3D
		if is_instance_valid(ground_parent):
			var asphalt_scene := ASPHALT_GROUND_SCENE
			if asphalt_scene == null:
				push_error("[World] Could not load authored asphalt ground scene: res://scenes/world_ground_asphalt.tscn")
			else:
				var restored_ground := asphalt_scene.instantiate() as Node3D
				if restored_ground == null:
					push_error("[World] Authored asphalt ground scene did not instantiate as Node3D.")
				else:
					restored_ground.name = "AsphaltGround"
					restored_ground.position = Vector3(0.0, 0.25, 0.0)
					ground_parent.add_child(restored_ground)
					asphalt_ground = restored_ground
					ground_debug_status = "Restored missing AsphaltGround from authored TSCN"

	if is_instance_valid(rocky_ground):
		rocky_ground.visible = ground_mode == 0
	if is_instance_valid(asphalt_ground):
		asphalt_ground.visible = ground_mode == 1
	if is_instance_valid(interlocked_ground):
		interlocked_ground.visible = ground_mode == 2


func _toggle_ground_type() -> void:
	ground_press_count += 1
	ground_debug_status = "Button signal received; checking ground nodes"
	_refresh_ground_debug()
	# Re-resolve the authored scene nodes on every press instead of trusting
	# cached references that may have become stale after a scene transition.
	_ensure_ground_references()
	if not is_instance_valid(rocky_ground) or not is_instance_valid(asphalt_ground) or not is_instance_valid(interlocked_ground):
		ground_debug_status = "ERROR: one or more ground nodes missing/wrong type"
		push_error("[World] Ground selector failed: RockyGround/GroundFloor, AsphaltGround, or InterlockedGround is missing or is not a Node3D.")
		_refresh_ground_debug()
		return
	if not is_instance_valid(ground_button):
		ground_debug_status = "ERROR: selector button is invalid"
		push_error("[World] Ground selector failed: GroundTypeButton is no longer valid.")
		_refresh_ground_debug()
		return

	ground_mode = (ground_mode + 1) % 3
	rocky_ground.visible = ground_mode == 0
	asphalt_ground.visible = ground_mode == 1
	interlocked_ground.visible = ground_mode == 2
	if ground_mode == 0:
		ground_button.text = "GROUND: ROCKY"
	elif ground_mode == 1:
		ground_button.text = "GROUND: ASPHALT"
	else:
		ground_button.text = "GROUND: INTERLOCK"
	ground_debug_status = "Ground changed successfully"
	_refresh_ground_debug()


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
