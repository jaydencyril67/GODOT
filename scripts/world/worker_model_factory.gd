extends Node3D
## Standalone, unauthenticated worker preview and movement practice space.
## The worker is the same locally loaded 71-bone asset and procedural actor used
## by campus construction. This scene is a preview only; training tools come later.

signal back_requested

const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const HumanoidStepUpController = preload("res://scripts/world/humanoid_step_up_controller.gd")
const WorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")

const WALK_SPEED_MAX := 2.5
const RUN_SPEED_MAX := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const MOVEMENT_DECELERATION := 20.0
const GRAVITY := 9.8
const FIRST_PERSON_EYE_HEIGHT := 1.62
const BENT_EYE_HEIGHT := 1.02
const STANDING_CAPSULE_HEIGHT := 1.84
const BENT_CAPSULE_HEIGHT := 1.10
const JUMP_VELOCITY := 4.8
const CAMERA_SENSITIVITY := 0.004675
const CAMERA_DRAG_THRESHOLD_PIXELS := 9.0

@onready var worker_asset_loader: Node3D = $WorkerAssetLoader
@onready var worker_practice_area: Node3D = $WorkerPracticeArea
@onready var worker_actor_root: Node3D = $WorkerPracticeArea/WorkerActors
@onready var player: CharacterBody3D = $PlayerCharacter
@onready var player_collision_shape: CollisionShape3D = $PlayerCharacter/HumanoidCollision
@onready var player_camera: Camera3D = $PlayerCharacter/PlayerCamera
@onready var hud: Control = $FactoryControlsLayer/WorkerFactoryHUD
@onready var movement_joystick: Control = $FactoryControlsLayer/WorkerFactoryHUD/MovementJoystick
@onready var back_button: Button = $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel/HeaderRow/BackButton
@onready var status_label: Label = $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel/HeaderRow/FactoryHeadingStack/FactoryStatus

var worker_actor: CharacterBody3D
var sprint_button: Button
var jump_button: Button
var bend_button: Button
var sprint_requested := false
var bend_requested := false
var camera_yaw := 0.0
var camera_pitch := -0.025
var camera_eye_height := FIRST_PERSON_EYE_HEIGHT
var camera_touch_index := -1
var camera_touch_start_position := Vector2.ZERO
var camera_touch_dragging := false
var mouse_look_active := false
var mouse_look_start_position := Vector2.ZERO
var mouse_look_dragging := false
var worker_spawned := false


func _ready() -> void:
	set_meta("worker_model_factory_requires_account", false)
	set_meta("worker_model_factory_training_stage", "preview_only_training_not_started")
	set_meta("worker_model_factory_view", "campus_style_first_person")
	set_meta("worker_model_factory_movement", "campus_joystick_run_jump_bend_and_touch_look")
	set_meta("worker_model_source", "res://assets/characters/realistic/Worker.glb")
	set_meta("worker_animation_source", "project_owned_procedural_human_motion")
	player_camera.make_current()
	_build_movement_controls()
	back_button.pressed.connect(_on_back_pressed)
	_update_camera()

	if not worker_asset_loader.is_connected("load_completed", Callable(self, "_on_worker_load_completed")):
		worker_asset_loader.connect("load_completed", Callable(self, "_on_worker_load_completed"))
	if not worker_asset_loader.is_connected("load_failed", Callable(self, "_on_worker_load_failed")):
		worker_asset_loader.connect("load_failed", Callable(self, "_on_worker_load_failed"))
	if bool(worker_asset_loader.call("is_loaded")):
		_on_worker_load_completed()
	else:
		status_label.text = "LOADING LOCAL WORKER MODEL..."
		status_label.add_theme_color_override("font_color", Color("#D2A15C"))
	set_process(true)
	set_physics_process(true)


func _exit_tree() -> void:
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")
	if is_instance_valid(sprint_button):
		sprint_button.set_pressed_no_signal(false)
	if is_instance_valid(bend_button):
		bend_button.set_pressed_no_signal(false)


func _on_worker_load_completed() -> void:
	if worker_spawned or not is_instance_valid(worker_asset_loader):
		return
	var profile := {
		"id": "worker_model_factory_preview",
		"node_name": "WorkerFactoryPreviewWorker",
		"label": "CONSTRUCTION WORKER",
		"height_scale": 1.0,
		"width_scale": 1.0
	}
	var worker_model := worker_asset_loader.call("create_variant", profile) as Node3D
	if not is_instance_valid(worker_model):
		_on_worker_load_failed("The local worker model could not create an independent rig instance.")
		return

	worker_actor = CharacterBody3D.new()
	worker_actor.name = "WorkerFactoryPreviewActor"
	worker_actor.set_script(WorkerActorScript)
	worker_actor_root.add_child(worker_actor)
	worker_actor.global_position = Vector3.ZERO
	worker_actor.call("initialize", worker_model, profile, 0, worker_actor_root)
	worker_actor.call("ignore_collision_body", player)
	worker_actor.call(
		"set_construction_roam_cycle",
		Vector3.ZERO,
		Vector3.RIGHT,
		Vector3.FORWARD,
		1.85,
		1.50,
		0.65,
		Vector3(0.0, 0.0, 5.8),
		"factory_preview_worker",
		"worker_model_factory_preview"
	)
	worker_actor.call("set_construction_site_bounds", worker_practice_area, 5.0, 4.2, 0.45)
	worker_spawned = true
	set_meta("worker_model_factory_worker_spawned", true)
	set_meta("worker_model_factory_worker_count", 1)
	set_meta("worker_model_factory_worker_uses_imported_animation_clips", false)
	set_meta("worker_model_factory_worker_uses_procedural_motion", true)
	var motion_layer := worker_actor.get_node_or_null("HumanMotionLayer")
	var action_count := int(motion_layer.call("get_action_catalog").size()) if is_instance_valid(motion_layer) else 0
	set_meta("worker_model_factory_motion_action_count", action_count)
	status_label.text = "WORKER READY  ·  71-BONE RIG  ·  %d CUSTOM MOTIONS" % action_count
	status_label.add_theme_color_override("font_color", Color("#B8DCC5"))


func _on_worker_load_failed(message: String) -> void:
	status_label.text = "WORKER MODEL UNAVAILABLE  ·  " + message
	status_label.add_theme_color_override("font_color", Color("#E2A09A"))
	push_error("[WorkerModelFactory] " + message)


func _build_movement_controls() -> void:
	movement_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)

	sprint_button = _make_player_action_button("RUN", "SprintButton", -198.0, "Tap to toggle running")
	sprint_button.toggle_mode = true
	sprint_button.set_meta("tap_to_toggle_sprint", true)
	sprint_button.toggled.connect(_set_sprint_pressed)
	hud.add_child(sprint_button)

	jump_button = _make_player_action_button("JUMP", "JumpButton", -290.0, "Tap to jump while grounded")
	jump_button.pressed.connect(_request_jump)
	hud.add_child(jump_button)

	bend_button = _make_player_action_button("BEND", "BendButton", -106.0, "Tap to bend; tap again to stand")
	bend_button.toggle_mode = true
	bend_button.toggled.connect(_set_bend_pressed)
	hud.add_child(bend_button)


func _make_player_action_button(caption: String, node_name: String, top_offset: float, hint: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 270.0
	button.offset_top = top_offset
	button.offset_right = 352.0
	button.offset_bottom = top_offset + 82.0
	button.custom_minimum_size = Vector2(82.0, 82.0)
	button.size = Vector2(82.0, 82.0)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.set_meta("round_action_button", true)
	button.set_meta("control_side", "left")
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _make_player_action_style(Color("#173B42")))
	button.add_theme_stylebox_override("hover", _make_player_action_style(Color("#24515A")))
	button.add_theme_stylebox_override("pressed", _make_player_action_style(Color("#28745F")))
	return button


func _make_player_action_style(background: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = Color("#A9C7C7")
	style.set_border_width_all(2)
	style.set_corner_radius_all(48)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 4
	return style


func _set_sprint_pressed(pressed: bool) -> void:
	sprint_requested = pressed
	if is_instance_valid(sprint_button):
		sprint_button.set_meta("sprint_active", pressed)
		sprint_button.modulate = Color("#B7F3D8") if pressed else Color.WHITE
		if sprint_button.toggle_mode and sprint_button.button_pressed != pressed:
			sprint_button.set_pressed_no_signal(pressed)


func _set_bend_pressed(pressed: bool) -> void:
	var capsule := player_collision_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	bend_requested = pressed
	capsule.height = BENT_CAPSULE_HEIGHT if pressed else STANDING_CAPSULE_HEIGHT
	player_collision_shape.position.y = capsule.height * 0.5
	camera_eye_height = BENT_EYE_HEIGHT if pressed else FIRST_PERSON_EYE_HEIGHT
	if is_instance_valid(bend_button) and bend_button.button_pressed != pressed:
		bend_button.set_pressed_no_signal(pressed)


func _request_jump() -> void:
	if player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY


func _get_move_input() -> Vector2:
	var joystick_value: Variant = movement_joystick.call("get_value")
	if joystick_value is Vector2 and joystick_value != Vector2.ZERO:
		return joystick_value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _calculate_move_velocity(move_input: Vector2, sprinting: bool) -> Vector3:
	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	if input_strength <= 0.0:
		return Vector3.ZERO
	var forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var move_direction := right * move_input.x + forward * move_input.y
	if move_direction.length_squared() <= 0.000001:
		return Vector3.ZERO
	var walk_speed := input_strength * 4.0 if input_strength <= 0.25 else 1.0 + (input_strength - 0.25) * 2.0
	var movement_speed := walk_speed
	if sprinting:
		movement_speed *= RUN_SPEED_MAX / WALK_SPEED_MAX
	return move_direction.normalized() * movement_speed


func _physics_process(delta: float) -> void:
	var move_input := _get_move_input()
	var sprinting := (sprint_requested or Input.is_key_pressed(KEY_SHIFT)) and move_input.length_squared() > 0.0
	var target_velocity := _calculate_move_velocity(move_input, sprinting)
	var current_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var acceleration := MOVEMENT_DECELERATION
	if target_velocity.length_squared() > 0.000001:
		acceleration = RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var horizontal_velocity := current_velocity.move_toward(target_velocity, acceleration * delta)
	player.velocity.x = horizontal_velocity.x
	player.velocity.z = horizontal_velocity.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	var horizontal_step := Vector3(player.velocity.x, 0.0, player.velocity.z) * delta
	if player.is_on_floor():
		HumanoidStepUpController.try_step_up(player, horizontal_step)
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -9.2, 9.2)
	player.global_position.z = clampf(player.global_position.z, -9.2, 9.2)
	player.rotation.y = -camera_yaw


func _process(delta: float) -> void:
	var moving_and_running := sprint_requested and Vector2(player.velocity.x, player.velocity.z).length() > 0.15
	player_camera.fov = lerpf(player_camera.fov, 78.0 if moving_and_running else 78.0, clampf(delta * 8.0, 0.0, 1.0))
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var camera_start_x := maxf(220.0, get_viewport().get_visible_rect().size.x * 0.52)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= camera_start_x and camera_touch_index == -1:
				camera_touch_index = touch.index
				camera_touch_start_position = touch.position
				camera_touch_dragging = false
		elif touch.index == camera_touch_index:
			camera_touch_index = -1
			camera_touch_dragging = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_index:
			var total_motion: Vector2 = drag.position - camera_touch_start_position
			if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
				_rotate_camera(total_motion if not camera_touch_dragging else drag.relative)
				camera_touch_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_look_start_position = event.position
			mouse_look_dragging = false
			mouse_look_active = event.position.x >= camera_start_x
		else:
			mouse_look_active = false
			mouse_look_dragging = false
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total_motion: Vector2 = event.position - mouse_look_start_position
		if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
			_rotate_camera(total_motion if not mouse_look_dragging else event.relative)
			mouse_look_dragging = true


func _rotate_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * CAMERA_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * CAMERA_SENSITIVITY * 0.72, -1.42, 1.25)


func _update_camera() -> void:
	var rendered_player_transform := player.get_global_transform_interpolated()
	player_camera.global_position = rendered_player_transform.origin + Vector3.UP * camera_eye_height
	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	player_camera.look_at(player_camera.global_position + look_direction, Vector3.UP)


func _on_back_pressed() -> void:
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")
	_set_sprint_pressed(false)
	_set_bend_pressed(false)
	back_requested.emit()
