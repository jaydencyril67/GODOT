extends Node3D
## First-person studio for developing the project-owned human locomotion system.
## Root travel is locked to the procedural footfall phase; imported clips stay disabled.

signal back_requested

const WALK_SPEED := 3.25
const RUN_SPEED := 5.1
const WALK_ACCELERATION := 15.0
const RUN_ACCELERATION := 18.0
const MOVEMENT_DECELERATION := 20.0
const GRAVITY := 9.8
const STANDING_EYE_HEIGHT := 1.62
const BENT_EYE_HEIGHT := 1.02
const STANDING_CAPSULE_HEIGHT := 1.84
const BENT_CAPSULE_HEIGHT := 1.10
const JUMP_VELOCITY := 4.8
const CAMERA_SENSITIVITY := 0.0042
const CAMERA_DRAG_THRESHOLD_PIXELS := 8.0
const WorkerHumanMotionLayerScript := preload("res://scripts/world/worker_human_motion_layer.gd")
const WORKER_PREVIEW_WALK_SPEED := 0.94
const WORKER_PREVIEW_STARTUP_STEP_RADIANS := 0.42
const WORKER_PREVIEW_TURN_SPEED := 6.4
const WORKER_PREVIEW_TURN_MINIMUM_SECONDS := 0.52
const WORKER_PREVIEW_STRIDE_LENGTH := 1.32
const WORKER_PREVIEW_MIN_Z := -1.15
const WORKER_PREVIEW_MAX_Z := 1.15
const PLAYER_X_LIMIT := 4.0
const PLAYER_Z_MIN := -3.12
const PLAYER_Z_MAX := 3.18

@onready var worker_asset_loader: Node3D = $WorkerAssetLoader
@onready var worker_display: Node3D = $WorkerDisplay
@onready var player: CharacterBody3D = $PlayerCharacter
@onready var player_collision_shape: CollisionShape3D = $PlayerCharacter/HumanoidCollision
@onready var player_camera: Camera3D = $PlayerCharacter/PlayerCamera
@onready var hud: Control = $FactoryControlsLayer/WorkerFactoryHUD
@onready var movement_joystick: Control = $FactoryControlsLayer/WorkerFactoryHUD/MovementJoystick
@onready var back_button: Button = $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel/HeaderRow/BackButton
@onready var status_label: Label = $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel/HeaderRow/FactoryHeadingStack/FactoryStatus

var worker_model: Node3D
var worker_preview_actor: CharacterBody3D
var worker_spawned := false
var _worker_preview_target_z := WORKER_PREVIEW_MIN_Z
var _worker_preview_turning := false
var _worker_preview_turn_elapsed := 0.0
var _worker_preview_turn_target_yaw := PI
var _worker_preview_walk_phase := 0.0
var _worker_preview_initial_step_complete := false
var _worker_preview_measured_walk_speed := 0.0
var _worker_preview_walk_distance := 0.0
var sprint_button: Button
var jump_button: Button
var bend_button: Button
var sprint_requested := false
var bend_requested := false
var camera_yaw := 0.416
var camera_pitch := 0.17
var camera_eye_height := STANDING_EYE_HEIGHT
var camera_touch_index := -1
var camera_touch_start_position := Vector2.ZERO
var camera_touch_dragging := false
var mouse_look_active := false
var mouse_look_start_position := Vector2.ZERO
var mouse_look_dragging := false


func _ready() -> void:
	set_meta("worker_model_factory_requires_account", false)
	set_meta("worker_model_factory_training_stage", "human_locomotion_foot_contact_refactor")
	set_meta("worker_model_factory_view", "first_person_procedural_walk_studio")
	set_meta("worker_model_factory_movement", "joystick_run_jump_bend_touch_look_and_live_worker_walk")
	set_meta("worker_model_factory_animated", true)
	set_meta("worker_model_factory_procedural_motion_disabled", false)
	set_meta("worker_model_factory_procedural_motion_enabled", true)
	set_meta("worker_model_factory_physics_interpolation", true)
	set_meta("worker_model_source", "res://assets/characters/realistic/Worker.glb")
	set_meta("worker_animation_source", "res://scripts/world/worker_human_motion_layer.gd")
	set_meta("worker_factory_imported_animation_playback", false)
	set_meta("studio_performance_profile", "campus_daylight_single_light_60hz_phase_locked_footfall_worker_gait")

	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player_camera.make_current()
	_build_static_collision()
	_build_movement_controls()
	back_button.pressed.connect(_on_back_pressed)
	_style_header()
	_update_camera()

	if bool(worker_asset_loader.call("is_loaded")):
		_on_worker_load_completed()
	else:
		if not worker_asset_loader.is_connected("load_completed", Callable(self, "_on_worker_load_completed")):
			worker_asset_loader.connect("load_completed", Callable(self, "_on_worker_load_completed"))
		if not worker_asset_loader.is_connected("load_failed", Callable(self, "_on_worker_load_failed")):
			worker_asset_loader.connect("load_failed", Callable(self, "_on_worker_load_failed"))
		status_label.text = "LOADING LOCAL WORKER MODEL..."


func _exit_tree() -> void:
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")
	if is_instance_valid(sprint_button):
		sprint_button.set_pressed_no_signal(false)
	if is_instance_valid(bend_button):
		bend_button.set_pressed_no_signal(false)


func _build_static_collision() -> void:
	var collision_root := StaticBody3D.new()
	collision_root.name = "StudioCollision"
	collision_root.collision_layer = 1
	collision_root.collision_mask = 1
	add_child(collision_root)

	_add_box_collision(collision_root, "Floor", Vector3(9.0, 0.2, 7.4), Vector3(0.0, -0.1, 0.0))
	_add_box_collision(collision_root, "BackWall", Vector3(9.0, 3.7, 0.16), Vector3(0.0, 1.85, -3.7))
	_add_box_collision(collision_root, "LeftWall", Vector3(0.16, 3.7, 6.9), Vector3(-4.42, 1.85, -0.25))
	_add_box_collision(collision_root, "RightWall", Vector3(0.16, 3.7, 6.9), Vector3(4.42, 1.85, -0.25))
	_add_box_collision(collision_root, "TableTop", Vector3(2.1, 0.12, 0.9), Vector3(-1.35, 0.78, -0.75))
	_add_box_collision(collision_root, "TableLegFrontLeft", Vector3(0.09, 0.72, 0.09), Vector3(-2.27, 0.36, -0.41))
	_add_box_collision(collision_root, "TableLegFrontRight", Vector3(0.09, 0.72, 0.09), Vector3(-0.43, 0.36, -0.41))
	_add_box_collision(collision_root, "TableLegBackLeft", Vector3(0.09, 0.72, 0.09), Vector3(-2.27, 0.36, -1.09))
	_add_box_collision(collision_root, "TableLegBackRight", Vector3(0.09, 0.72, 0.09), Vector3(-0.43, 0.36, -1.09))
	_add_box_collision(collision_root, "ChairSeat", Vector3(0.62, 0.12, 0.58), Vector3(-1.35, 0.48, 0.55))
	_add_box_collision(collision_root, "ChairBack", Vector3(0.62, 0.78, 0.12), Vector3(-1.35, 0.94, 0.80))
	set_meta("studio_static_collision_shape_count", collision_root.get_child_count())


func _add_box_collision(parent: StaticBody3D, shape_name: String, dimensions: Vector3, local_position: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.name = shape_name
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	collision.position = local_position
	parent.add_child(collision)


func _build_movement_controls() -> void:
	movement_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)

	sprint_button = _make_player_action_button("RUN", "SprintButton", -222.0, "Tap to toggle running")
	sprint_button.toggle_mode = true
	sprint_button.set_meta("tap_to_toggle_sprint", true)
	sprint_button.toggled.connect(_set_sprint_pressed)
	hud.add_child(sprint_button)

	jump_button = _make_player_action_button("JUMP", "JumpButton", -146.0, "Tap to jump while grounded")
	jump_button.pressed.connect(_request_jump)
	hud.add_child(jump_button)

	bend_button = _make_player_action_button("BEND", "BendButton", -70.0, "Tap to bend; tap again to stand")
	bend_button.toggle_mode = true
	bend_button.toggled.connect(_set_bend_pressed)
	hud.add_child(bend_button)


func _make_player_action_button(caption: String, node_name: String, bottom_offset: float, hint: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = -84.0
	button.offset_top = bottom_offset
	button.offset_right = -14.0
	button.offset_bottom = bottom_offset + 66.0
	button.custom_minimum_size = Vector2(70.0, 66.0)
	button.size = Vector2(70.0, 66.0)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.set_meta("round_action_button", true)
	button.set_meta("control_side", "right")
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _make_player_action_style(Color("#30393D")))
	button.add_theme_stylebox_override("hover", _make_player_action_style(Color("#3D484D")))
	button.add_theme_stylebox_override("pressed", _make_player_action_style(Color("#46555B")))
	return button


func _make_player_action_style(background: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = Color("#9AA8AC")
	style.set_border_width_all(1)
	style.set_corner_radius_all(33)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.18)
	style.shadow_size = 2
	return style


func _style_header() -> void:
	var panel := $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel as PanelContainer
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#202528")
	panel_style.border_color = Color("#596266")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 12.0
	panel_style.content_margin_right = 12.0
	panel_style.content_margin_top = 8.0
	panel_style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", panel_style)

	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color("#343B3E")
	back_style.border_color = Color("#6B767B")
	back_style.set_border_width_all(1)
	back_style.set_corner_radius_all(8)
	back_button.add_theme_stylebox_override("normal", back_style)
	back_button.add_theme_stylebox_override("hover", back_style)
	back_button.add_theme_stylebox_override("pressed", back_style)
	back_button.add_theme_color_override("font_color", Color("#F1F3F3"))
	back_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	back_button.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))


func _on_worker_load_completed() -> void:
	if worker_spawned or not is_instance_valid(worker_asset_loader):
		return
	var profile := {
		"id": "worker_model_factory_procedural_walk",
		"node_name": "ProceduralWorkerRig",
		"label": "WORKER WALK-CYCLE DEVELOPMENT",
		"height_scale": 1.0,
		"width_scale": 1.0
	}
	worker_model = worker_asset_loader.call("create_variant", profile) as Node3D
	if not is_instance_valid(worker_model):
		_on_worker_load_failed("The local worker model could not create an independent rig instance.")
		return

	worker_model.name = "ProceduralWorkerRig"
	worker_model.process_mode = Node.PROCESS_MODE_INHERIT
	_disable_animation_nodes(worker_model)
	worker_model.set_meta("worker_factory_procedural_preview", true)
	worker_model.set_meta("worker_factory_static_preview", false)
	worker_model.set_meta("worker_animation_playback_enabled", false)
	worker_model.set_meta("worker_procedural_motion_disabled", false)
	worker_model.set_meta("worker_procedural_motion_enabled", true)
	worker_model.set_meta("worker_builtin_animation_playback_enabled", false)

	worker_preview_actor = CharacterBody3D.new()
	worker_preview_actor.name = "WorkerFactoryPreviewActor"
	worker_preview_actor.position = Vector3(0.0, 0.0, WORKER_PREVIEW_MAX_Z)
	worker_preview_actor.collision_layer = 4
	worker_preview_actor.collision_mask = 1
	worker_preview_actor.floor_snap_length = 0.30
	worker_preview_actor.floor_max_angle = deg_to_rad(48.0)
	worker_preview_actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	worker_preview_actor.set_meta("worker_factory_force_60hz_motion", true)
	worker_preview_actor.set_meta("worker_factory_locomotion_source", "distance_phase_with_planted_foot_ik")
	worker_preview_actor.set_meta("worker_factory_root_motion_policy", "phase_locked_root_motion_with_planted_foot_ik")
	worker_preview_actor.set_meta("worker_factory_initial_step_gate_open", false)
	worker_preview_actor.set_meta("worker_factory_initial_step_hold_metres", 0.0)
	worker_preview_actor.set_meta("worker_factory_root_motion_started_after_initial_step", false)
	worker_preview_actor.set_meta("worker_factory_root_motion_phase_locked", true)
	worker_preview_actor.set_meta("worker_native_animation_playback_enabled", false)
	worker_preview_actor.set_meta("worker_factory_floor_contact_mode", "character_body_ground_collision_with_world_space_foot_anchors")
	worker_preview_actor.set_meta("worker_factory_walk_phase", 0.0)
	worker_preview_actor.set_meta("worker_factory_measured_walk_speed_mps", 0.0)
	worker_preview_actor.set_meta("worker_factory_walk_distance_metres", 0.0)
	worker_preview_actor.set_meta("worker_action_state", "walking_factory")
	worker_display.add_child(worker_preview_actor)
	if is_instance_valid(player):
		worker_preview_actor.add_collision_exception_with(player)

	var worker_collision := CollisionShape3D.new()
	worker_collision.name = "WorkerFactoryHumanoidCollision"
	var worker_capsule := CapsuleShape3D.new()
	worker_capsule.radius = 0.27
	worker_capsule.height = 1.84
	worker_collision.shape = worker_capsule
	worker_collision.position.y = 0.92
	worker_preview_actor.add_child(worker_collision)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	# Worker.glb faces +Z; the actor's forward direction is -Z.
	visual_root.rotation.y = PI
	worker_preview_actor.add_child(visual_root)
	visual_root.add_child(worker_model)

	var worker_skeleton := _find_skeleton(worker_model)
	if worker_skeleton == null or worker_skeleton.get_bone_count() != 71:
		worker_preview_actor.queue_free()
		worker_preview_actor = null
		worker_model = null
		_on_worker_load_failed("The worker rig must expose the shared 71-bone humanoid skeleton.")
		return

	var human_motion_layer := Node.new()
	human_motion_layer.name = "HumanMotionLayer"
	human_motion_layer.set_script(WorkerHumanMotionLayerScript)
	worker_preview_actor.add_child(human_motion_layer)
	human_motion_layer.call("bind", worker_skeleton, 0)
	if not bool(human_motion_layer.get_meta("motion_layer_required_locomotion_bones_available", false)):
		var missing_bones: PackedStringArray = human_motion_layer.get_meta("motion_layer_missing_locomotion_bones", PackedStringArray())
		worker_preview_actor.queue_free()
		worker_preview_actor = null
		worker_model = null
		_on_worker_load_failed("The worker rig is missing required walk joints: " + ", ".join(missing_bones))
		return

	_worker_preview_target_z = WORKER_PREVIEW_MIN_Z
	_worker_preview_turning = false
	_worker_preview_turn_elapsed = 0.0
	_worker_preview_turn_target_yaw = PI
	_worker_preview_walk_phase = 0.0
	_worker_preview_initial_step_complete = false
	_worker_preview_measured_walk_speed = 0.0
	_worker_preview_walk_distance = 0.0
	worker_spawned = true

	set_meta("worker_model_factory_worker_spawned", true)
	set_meta("worker_model_factory_worker_count", 1)
	set_meta("worker_model_factory_worker_uses_imported_animation_clips", false)
	set_meta("worker_model_factory_worker_uses_procedural_motion", true)
	set_meta("worker_model_factory_animation_player_count", _count_animation_players(worker_model))
	set_meta("worker_model_factory_motion_layer_enabled", bool(human_motion_layer.get_meta("motion_layer_enabled", false)))
	set_meta("worker_model_factory_worker_process_mode", worker_model.process_mode)
	set_meta("worker_model_factory_worker_rig_bone_count", worker_skeleton.get_bone_count())
	status_label.text = "WALK CYCLE ACTIVE  ·  PROJECT-OWNED MOTION  ·  IMPORTED CLIPS OFF"

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _disable_animation_nodes(node: Node) -> void:
	if node is AnimationPlayer:
		var animation_player := node as AnimationPlayer
		animation_player.stop()
		animation_player.active = false
		animation_player.process_mode = Node.PROCESS_MODE_DISABLED
	elif node is AnimationTree:
		var animation_tree := node as AnimationTree
		animation_tree.active = false
		animation_tree.process_mode = Node.PROCESS_MODE_DISABLED
	for child in node.get_children():
		_disable_animation_nodes(child)


func _count_animation_players(node: Node) -> int:
	var count := 1 if node is AnimationPlayer else 0
	for child in node.get_children():
		count += _count_animation_players(child)
	return count


func _physics_process_worker_preview(delta: float) -> void:
	if not worker_spawned or not is_instance_valid(worker_preview_actor) or delta <= 0.0:
		return
	var actor := worker_preview_actor
	var walk_direction_z := 0.0
	var desired_speed := 0.0
	var should_walk := false

	if _worker_preview_turning:
		_worker_preview_turn_elapsed += delta
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
		actor.rotation.y = rotate_toward(actor.rotation.y, _worker_preview_turn_target_yaw, WORKER_PREVIEW_TURN_SPEED * delta)
		actor.set_meta("worker_action_state", "factory_turning")
	else:
		var distance_to_target := _worker_preview_target_z - actor.global_position.z
		if absf(distance_to_target) <= 0.18:
			_worker_preview_turning = true
			_worker_preview_turn_elapsed = 0.0
			_worker_preview_turn_target_yaw = PI if _worker_preview_target_z < 0.0 else 0.0
			actor.velocity.x = 0.0
			actor.velocity.z = 0.0
			actor.set_meta("worker_action_state", "factory_turning")
		else:
			walk_direction_z = signf(distance_to_target)
			var desired_yaw := 0.0 if walk_direction_z < 0.0 else PI
			actor.rotation.y = rotate_toward(actor.rotation.y, desired_yaw, WORKER_PREVIEW_TURN_SPEED * delta)
			var facing_error := absf(angle_difference(actor.rotation.y, desired_yaw))
			if facing_error <= 0.12:
				var distance_speed_factor := clampf(absf(distance_to_target) / 0.48, 0.0, 1.0)
				desired_speed = WORKER_PREVIEW_WALK_SPEED * distance_speed_factor
				should_walk = desired_speed > 0.02
				actor.set_meta("worker_action_state", "walking_factory" if should_walk else "factory_turning")
			else:
				actor.velocity.x = 0.0
				actor.velocity.z = 0.0
				actor.set_meta("worker_action_state", "factory_turning")

	var startup_phase_advance := 0.0
	var translation_phase_advance := 0.0
	var initial_gate_was_open := _worker_preview_initial_step_complete
	if should_walk:
		var requested_phase_delta := desired_speed * delta * TAU / WORKER_PREVIEW_STRIDE_LENGTH
		if not _worker_preview_initial_step_complete:
			var remaining_startup_phase := maxf(WORKER_PREVIEW_STARTUP_STEP_RADIANS - _worker_preview_walk_phase, 0.0)
			startup_phase_advance = minf(requested_phase_delta, remaining_startup_phase)
			if _worker_preview_walk_phase + startup_phase_advance >= WORKER_PREVIEW_STARTUP_STEP_RADIANS - 0.0001:
				_worker_preview_initial_step_complete = true
				actor.set_meta("worker_factory_initial_step_gate_open", true)
			# The first root-motion tick is deliberately held until the next
			# physics frame, after the first leg has completed its preparatory step.
		else:
			translation_phase_advance = requested_phase_delta
			var requested_root_distance := translation_phase_advance * WORKER_PREVIEW_STRIDE_LENGTH / TAU
			actor.velocity.x = 0.0
			actor.velocity.z = walk_direction_z * requested_root_distance / delta
	else:
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0

	if not actor.is_on_floor():
		actor.velocity.y -= GRAVITY * delta
	elif actor.velocity.y < 0.0:
		actor.velocity.y = -0.12

	var previous_position := actor.global_position
	actor.move_and_slide()
	var actual_step := actor.global_position - previous_position
	actual_step.y = 0.0
	var actual_distance := actual_step.length()
	_worker_preview_walk_distance += actual_distance

	var accepted_translation_phase := 0.0
	if translation_phase_advance > 0.0:
		var measured_request_distance := translation_phase_advance * WORKER_PREVIEW_STRIDE_LENGTH / TAU
		var accepted_distance_ratio := clampf(actual_distance / maxf(measured_request_distance, 0.0001), 0.0, 1.0)
		accepted_translation_phase = translation_phase_advance * accepted_distance_ratio

	var accepted_phase_advance := startup_phase_advance + accepted_translation_phase
	if accepted_phase_advance > 0.0:
		_worker_preview_walk_phase = fposmod(_worker_preview_walk_phase + accepted_phase_advance, TAU)

	if not initial_gate_was_open:
		var held_distance := float(actor.get_meta("worker_factory_initial_step_hold_metres", 0.0))
		actor.set_meta("worker_factory_initial_step_hold_metres", held_distance + actual_distance)

	if actual_distance > 0.0001:
		_worker_preview_measured_walk_speed = actual_distance / maxf(delta, 0.0001)
		if _worker_preview_initial_step_complete:
			actor.set_meta("worker_factory_root_motion_started_after_initial_step", true)
	else:
		_worker_preview_measured_walk_speed = 0.0

	actor.set_meta("worker_factory_walk_phase", _worker_preview_walk_phase)
	actor.set_meta("worker_factory_measured_walk_speed_mps", _worker_preview_measured_walk_speed)
	actor.set_meta("worker_factory_walk_distance_metres", _worker_preview_walk_distance)
	actor.set_meta("worker_factory_last_ground_step_metres", actual_distance)
	actor.set_meta("worker_factory_last_gait_phase_delta", accepted_phase_advance)
	actor.set_meta("worker_factory_root_motion_phase_locked", true)

	if _worker_preview_turning:
		var turn_error := absf(angle_difference(actor.rotation.y, _worker_preview_turn_target_yaw))
		if _worker_preview_turn_elapsed >= WORKER_PREVIEW_TURN_MINIMUM_SECONDS and turn_error <= 0.04 and Vector2(actor.velocity.x, actor.velocity.z).length() <= 0.05:
			actor.rotation.y = _worker_preview_turn_target_yaw
			_worker_preview_target_z = WORKER_PREVIEW_MAX_Z if _worker_preview_target_z < 0.0 else WORKER_PREVIEW_MIN_Z
			_worker_preview_turning = false
			actor.set_meta("worker_action_state", "walking_factory")

func _on_worker_load_failed(message: String) -> void:
	status_label.text = "WORKER MODEL UNAVAILABLE  ·  " + message
	status_label.add_theme_color_override("font_color", Color("#C97878"))
	push_error("[WorkerModelFactory] " + message)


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
	return move_direction.normalized() * (RUN_SPEED if sprinting else WALK_SPEED) * input_strength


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

	# The room is level; avoiding step-up probes keeps each physics tick lean.
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -PLAYER_X_LIMIT, PLAYER_X_LIMIT)
	player.global_position.z = clampf(player.global_position.z, PLAYER_Z_MIN, PLAYER_Z_MAX)
	player.rotation.y = -camera_yaw
	_physics_process_worker_preview(delta)


func _process(_delta: float) -> void:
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
	camera_eye_height = BENT_EYE_HEIGHT if pressed else STANDING_EYE_HEIGHT
	if is_instance_valid(bend_button) and bend_button.button_pressed != pressed:
		bend_button.set_pressed_no_signal(pressed)


func _request_jump() -> void:
	if player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY


func _on_back_pressed() -> void:
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")
	_set_sprint_pressed(false)
	_set_bend_pressed(false)
	back_requested.emit()
