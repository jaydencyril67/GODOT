extends CharacterBody3D

signal fence_picket_pull_completed(worker_index: int, segment_index: int, fence_target: Vector3)
## Physics-driven campus construction worker using the complete Grab3D character.
## The source model already contains its uniform and hard hat. No clothing or
## headgear is procedurally attached to the body.

const WALK_SPEED := 1.35
const INSPECTION_WALK_SPEED := 0.90
const GRAVITY := 18.0
const ACTION_CYCLE_SECONDS := 8.6
const DEMOLITION_ACTION_CYCLE_SECONDS := 3.9
const DEMOLITION_HOLD_DURATION_SECONDS := 1.5
const DEMOLITION_STEP_DISTANCE := 0.34
const WORKER_COLLISION_LAYER := 4
const TARGET_WAKE_DISTANCE := 0.12
const NEAR_ANIMATION_DISTANCE := 24.0
const MID_ANIMATION_DISTANCE := 64.0
const NEAR_POSE_INTERVAL := 1.0 / 20.0
const MID_POSE_INTERVAL := 1.0 / 12.0
const FAR_POSE_INTERVAL := 1.0 / 8.0
const FINGER_NAMES := ["thumb", "index", "middle", "ring", "pinky"]
const FINGER_JOINT_CURL := [0.52, 0.76, 0.64]

var _worker_index := 0
var _profile: Dictionary = {}
var _visual_root: Node3D
var _worker_model: Node3D
var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _walk_animation_name := ""
var _active_animation_name := ""
var _bone_indices: Dictionary = {}
var _bone_rest_rotations: Dictionary = {}
var _last_finger_curl := -1.0
var _last_pose_action := ""
var _pose_update_accumulator := 0.0
var _pose_update_interval := NEAR_POSE_INTERVAL
var _pose_budget_refresh := 0.0
var _ignored_collision_ids: Dictionary = {}
var _physics_parent: Node3D
var _target_position := Vector3.ZERO
var _has_target := false
var _fence_face_target := Vector3.ZERO
var _has_fence_face_target := false
var _fence_step_direction := Vector3.ZERO
var _fence_segment_index := -1
var _demolition_step_issued := false
var _last_demolition_action := ""
var _last_physics_position := Vector3.ZERO
var _has_physics_position := false
var _work_phase := "idle"
var _work_role := "material_handling"
var _work_enabled := true
var _at_workstation := false
var _action_time := 0.0
var _action_state := "idle"
var _last_walk_distance := 0.0


func initialize(
	worker_model: Node3D,
	profile: Dictionary,
	worker_index: int,
	physics_parent: Node3D
) -> void:
	_worker_index = worker_index
	_profile = profile.duplicate(true)
	_worker_model = worker_model
	_physics_parent = physics_parent
	name = str(profile.get("node_name", "FenceWorker_%02d" % (worker_index + 1)))
	collision_layer = WORKER_COLLISION_LAYER
	collision_mask = 1
	floor_snap_length = 0.22
	floor_max_angle = deg_to_rad(48.0)
	set_process_priority(250)

	var collision := CollisionShape3D.new()
	collision.name = "Worker_Capsule_Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.82
	collision.shape = capsule
	collision.position.y = 0.91
	add_child(collision)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.visible = true
	# The supplied Grab3D rig faces +Z, while CharacterBody3D.look_at() points -Z.
	# Rotate only the visual rig so its chest, hands, and face point at the target.
	_visual_root.rotation.y = PI
	var height_scale := float(profile.get("height_scale", 1.0))
	var width_scale := float(profile.get("width_scale", 1.0))
	_visual_root.scale = Vector3(width_scale, height_scale, width_scale)
	add_child(_visual_root)

	if is_instance_valid(_worker_model):
		_worker_model.name = "Rigged_Grab3D_Construction_Worker"
		_worker_model.visible = true
		_visual_root.add_child(_worker_model)
		_force_worker_renderables_visible(_worker_model)
		_apply_mobile_crowd_render_budget(_worker_model)
		_cache_worker_skeleton()
		_cache_worker_animations()
		var finger_count := 0
		for bone_key in _bone_indices.keys():
			if str(bone_key).begins_with("finger_"):
				finger_count += 1
		set_meta("finger_grip_bone_count", finger_count)
		set_meta("finger_grip_animation_enabled", finger_count >= 20)
		set_meta("integrated_head_protection", bool(_worker_model.get_meta("integrated_head_protection", false)))
		set_meta("complete_construction_uniform", bool(_worker_model.get_meta("complete_construction_uniform", false)))

	set_meta("worker_model_source", "Grab3D_CC0_Rigged_GLTF")
	set_meta("workwear_geometry_style", "complete_skinned_character_asset")
	set_meta("hardhat_geometry_style", "integrated_source_model_hardhat")
	set_meta("hardhat_attached_to_head_bone", false)
	set_meta("worker_profile_id", str(profile.get("id", "")))
	set_meta("worker_role", str(profile.get("label", "WORKER")))
	set_meta("human_asset_based", true)
	set_meta("has_box_geometry", false)
	set_meta("physics_collision_layer", collision_layer)
	set_meta("physics_collision_mask", collision_mask)
	set_meta("worker_walk_animation", _walk_animation_name)
	set_meta("worker_animation_update_mode", "camera_distance_aware_manual_animation_steps")
	set_meta("worker_animation_rates_hz", "20_near_12_mid_8_far")
	set_meta("worker_idle_physics_mode", "sleep_until_target_moves")
	set_meta("demolition_method", "direct_hand_contact_static_hold_then_release")
	set_meta("demolition_state_machine", "walk_check_grip_hold_release_step")
	set_meta("installation_method", "crouch_lift_carry_lay_align_and_fastening")
	set_meta("installation_pose_sequence", "crouching_lifting_carrying_laying_panel_aligning_panel_tool_work_inspect")
	set_meta("finishing_method", "slow_fence_perimeter_walk_only_no_component_contact")
	set_meta("finishing_walk_speed_metres_per_second", INSPECTION_WALK_SPEED)
	set_meta("visual_forward_correction_radians", PI)
	set_meta("hand_contact_enabled", true)
	set_meta("worker_physics_mode", "character_body_respects_fence_and_gate_colliders")
	set_meta("carries_tools_or_materials", false)
	add_to_group("campus_fence_workers")


func ignore_collision_body(body: PhysicsBody3D) -> void:
	if not is_instance_valid(body):
		return
	add_collision_exception_with(body)
	_ignored_collision_ids[body.get_instance_id()] = true


func ignores_collision_body(body: PhysicsBody3D) -> bool:
	return is_instance_valid(body) and _ignored_collision_ids.has(body.get_instance_id())


func set_work_target(target: Vector3, phase_name: String, role_name: String = "") -> void:
	_target_position = target
	_has_target = true
	if _work_phase != phase_name:
		_work_phase = phase_name
		var cycle_length := DEMOLITION_ACTION_CYCLE_SECONDS if phase_name == "demolition" else ACTION_CYCLE_SECONDS
		_action_time = fposmod(float(_worker_index) * 0.43, cycle_length)
		_last_pose_action = ""
	if not role_name.is_empty():
		_work_role = role_name
	if _work_enabled:
		var needs_movement := _needs_physics_movement()
		_at_workstation = not needs_movement
		if needs_movement != is_physics_processing():
			set_physics_process(needs_movement)
		if not needs_movement:
			velocity.x = 0.0
			velocity.z = 0.0


func _needs_physics_movement() -> bool:
	if not _has_target:
		return false
	var horizontal_offset := Vector2(_target_position.x - global_position.x, _target_position.z - global_position.z)
	return horizontal_offset.length_squared() > TARGET_WAKE_DISTANCE * TARGET_WAKE_DISTANCE


func set_fence_work_target(
	work_position: Vector3,
	fence_target: Vector3,
	phase_name: String,
	role_name: String = "",
	fence_direction: Vector3 = Vector3.ZERO,
	segment_index: int = -1
) -> void:
	_fence_face_target = fence_target
	_has_fence_face_target = phase_name == "demolition"
	_fence_step_direction = fence_direction.normalized() if fence_direction.length_squared() > 0.001 else Vector3.ZERO
	_fence_segment_index = segment_index
	set_work_target(work_position, phase_name, role_name)


func set_work_enabled(enabled: bool) -> void:
	_work_enabled = enabled
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	set_process(enabled)
	set_physics_process(enabled and _needs_physics_movement())
	if not enabled:
		velocity = Vector3.ZERO
		if is_instance_valid(_animation_player):
			_animation_player.stop()
		_active_animation_name = ""


func get_action_state() -> String:
	return _action_state


func is_carrying_load() -> bool:
	return false


func get_work_profile() -> Dictionary:
	return _profile.duplicate(true)


func get_work_role() -> String:
	return _work_role


func get_distance_walked() -> float:
	return _last_walk_distance


func _physics_process(delta: float) -> void:
	if not _work_enabled:
		return

	var was_at_workstation := _at_workstation
	var horizontal_target := _target_position - global_position
	horizontal_target.y = 0.0
	_at_workstation = not _has_target or horizontal_target.length_squared() <= TARGET_WAKE_DISTANCE * TARGET_WAKE_DISTANCE
	if _work_phase == "demolition" and _at_workstation and not was_at_workstation:
		# Start a fresh grip/pull cycle only after the worker has physically reached
		# the next stick. Walking time never consumes the hands-on work interval.
		_action_time = 0.0
		_demolition_step_issued = false
		_last_demolition_action = ""

	if _at_workstation:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = -0.05
			if not was_at_workstation:
				move_and_slide()
			set_physics_process(false)
			return
		velocity.y -= GRAVITY * delta
	else:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = -0.05
		var movement_speed := INSPECTION_WALK_SPEED if _work_phase == "finishing" else WALK_SPEED
		var direction := horizontal_target.normalized()
		velocity.x = direction.x * movement_speed
		velocity.z = direction.z * movement_speed
		if direction.length_squared() > 0.001:
			look_at(global_position + direction, Vector3.UP)
		_action_state = "walking"
		if _work_phase == "demolition" and _has_fence_face_target and horizontal_target.length_squared() <= 0.20:
			var face_direction := _fence_face_target - global_position
			face_direction.y = 0.0
			if face_direction.length_squared() > 0.01:
				look_at(global_position + face_direction.normalized(), Vector3.UP)

	move_and_slide()

	var current_position := global_position
	if _has_physics_position:
		var actual_step := current_position - _last_physics_position
		actual_step.y = 0.0
		_last_walk_distance += actual_step.length()
	_last_physics_position = current_position
	_has_physics_position = true
	if _at_workstation and is_on_floor():
		set_physics_process(false)


func _process(delta: float) -> void:
	if not _work_enabled:
		return

	_refresh_pose_update_budget(delta)
	_pose_update_accumulator += delta
	var pose_delta := 0.0
	if _pose_update_accumulator >= _pose_update_interval:
		pose_delta = _pose_update_accumulator
		_pose_update_accumulator = 0.0

	if not _at_workstation:
		if is_instance_valid(_animation_player) and not _walk_animation_name.is_empty():
			_play_worker_animation(_walk_animation_name, 0.92)
			if pose_delta > 0.0:
				_animation_player.advance(pose_delta)
		elif pose_delta > 0.0:
			_apply_work_pose("walking", pose_delta)
			_last_pose_action = "walking"
		return

	if is_instance_valid(_animation_player) and not _active_animation_name.is_empty():
		_animation_player.stop()
		_active_animation_name = ""

	var action := ""
	if _work_phase == "demolition":
		# Walking never consumes the work interval. The worker checks the section,
		# makes visible hand contact, holds it steadily for the allotted duration,
		# then releases as the section falls.
		_action_time = minf(_action_time + delta, DEMOLITION_ACTION_CYCLE_SECONDS)
		action = _get_action_for_time(_action_time)
		if action != _last_demolition_action:
			if action == "releasing_fence" and _last_demolition_action == "holding_fence":
				fence_picket_pull_completed.emit(_worker_index, _fence_segment_index, _fence_face_target)
			_last_demolition_action = action
		if action == "step_to_next" and not _demolition_step_issued and _has_fence_face_target and _fence_step_direction.length_squared() > 0.001:
			_target_position += _fence_step_direction * DEMOLITION_STEP_DISTANCE
			_fence_face_target += _fence_step_direction * DEMOLITION_STEP_DISTANCE
			_has_target = true
			_demolition_step_issued = true
			_at_workstation = false
			_action_time = 0.0
			_last_demolition_action = ""
			_action_state = "walking"
			set_physics_process(_work_enabled and _needs_physics_movement())
			return
	else:
		_action_time = fposmod(_action_time + delta, ACTION_CYCLE_SECONDS)
		action = _get_action_for_time(_action_time)

	_action_state = action
	if action != _last_pose_action or pose_delta > 0.0:
		_apply_work_pose(action, pose_delta)
		_last_pose_action = action


func _get_action_for_time(time_value: float) -> String:
	if _work_phase == "demolition":
		var demolition_cycle := clampf(time_value, 0.0, DEMOLITION_ACTION_CYCLE_SECONDS)
		if demolition_cycle < 0.55:
			return "checking_fence"
		if demolition_cycle < 1.25:
			return "gripping_fence"
		if demolition_cycle < 1.25 + DEMOLITION_HOLD_DURATION_SECONDS:
			return "holding_fence"
		if demolition_cycle < 3.15:
			return "releasing_fence"
		if demolition_cycle < 3.55:
			return "standing"
		return "step_to_next"
	if _work_phase == "installation":
		if time_value < 1.05:
			return "crouching"
		if time_value < 1.95:
			return "lifting"
		if time_value < 4.35:
			return "carrying"
		if time_value < 5.15:
			return "laying_panel"
		if time_value < 6.20:
			return "aligning_panel"
		if time_value < 7.35:
			return "tool_work"
		if time_value < 8.15:
			return "inspect"
		return "settle"
	if _work_phase == "finishing":
		return "inspection_walk"
	if _work_role in ["measuring", "level_check", "inspection", "quality_check"]:
		if time_value < 1.5:
			return "inspect"
		if time_value < 3.6:
			return "tool_work"
		if time_value < 5.5:
			return "inspect"
		if time_value < 7.4:
			return "sweeping"
		return "settle"
	if time_value < 1.15:
		return "crouching"
	if time_value < 2.0:
		return "lifting"
	if time_value < 4.7:
		return "carrying"
	if time_value < 5.45:
		return "dropping"
	if time_value < 7.1:
		return "tool_work"
	if time_value < 8.15:
		return "inspect"
	return "settle"


func _apply_work_pose(action: String, _delta: float) -> void:
	if not is_instance_valid(_skeleton):
		return
	var wave := sin(_action_time * 5.2 + float(_worker_index) * 0.55)
	var left_arm := 0.0
	var right_arm := 0.0
	var left_forearm := 0.0
	var right_forearm := 0.0
	var left_leg := 0.0
	var right_leg := 0.0
	var spine := 0.0
	var neck := 0.0
	match action:
		"walking":
			left_arm = wave * 0.38
			right_arm = -wave * 0.38
			left_forearm = -wave * 0.06
			right_forearm = wave * 0.06
			left_leg = -wave * 0.44
			right_leg = wave * 0.44
		"inspection_walk":
			# A relaxed walk-through only: no reaching, crouching, carrying,
			# sweeping, or hand contact with the completed fence.
			left_arm = wave * 0.12
			right_arm = -wave * 0.12
			left_forearm = -wave * 0.025
			right_forearm = wave * 0.025
		"crouching":
			left_arm = -0.86
			right_arm = -0.92
			left_forearm = -0.34
			right_forearm = -0.30
			left_leg = 0.36
			right_leg = 0.38
			spine = 0.22
			neck = -0.12
		"lifting":
			left_arm = -1.02
			right_arm = -1.08
			left_forearm = -0.44
			right_forearm = -0.42
			left_leg = 0.20
			right_leg = 0.18
			spine = 0.14
		"carrying":
			left_arm = -0.78 + wave * 0.06
			right_arm = -0.82 - wave * 0.06
			left_forearm = -0.58
			right_forearm = -0.56
			left_leg = -wave * 0.20
			right_leg = wave * 0.20
		"dropping":
			left_arm = -0.18
			right_arm = -0.22
			left_forearm = 0.16
			right_forearm = 0.18
			spine = 0.12
		"laying_panel":
			left_arm = -0.34
			right_arm = -0.38
			left_forearm = 0.26
			right_forearm = 0.24
			left_leg = 0.24
			right_leg = 0.22
			spine = 0.20
		"aligning_panel":
			left_arm = -0.62
			right_arm = -0.66
			left_forearm = -0.38
			right_forearm = -0.36
			left_leg = 0.10
			right_leg = 0.10
			spine = 0.10
		"checking_fence":
			left_arm = -0.68
			right_arm = -0.72
			left_forearm = -0.44
			right_forearm = -0.46
			spine = 0.08
			neck = -0.18
		"gripping_fence":
			left_arm = -0.82
			right_arm = -0.86
			left_forearm = -0.92
			right_forearm = -0.96
			left_leg = 0.18
			right_leg = 0.20
			spine = 0.12
			neck = 0.10
		"holding_fence":
			# Keep both hands planted at the fence. This is a steadying posture,
			# never a backward pulling motion.
			left_arm = -0.84
			right_arm = -0.86
			left_forearm = -0.94
			right_forearm = -0.96
			left_leg = 0.08
			right_leg = 0.08
			spine = 0.08
			neck = -0.06
		"releasing_fence":
			left_arm = -0.28
			right_arm = -0.30
			left_forearm = 0.18
			right_forearm = 0.16
			spine = 0.08
		"standing":
			left_arm = -0.08
			right_arm = -0.08
			left_leg = 0.0
			right_leg = 0.0
		"step_to_next":
			left_arm = wave * 0.24
			right_arm = -wave * 0.24
			left_leg = -wave * 0.32
			right_leg = wave * 0.32
		"tool_work":
			left_arm = -0.56
			right_arm = -1.12 + wave * 0.28
			left_forearm = -0.25
			right_forearm = -0.42 + wave * 0.18
		"inspect":
			left_arm = -0.12
			right_arm = -0.20
			left_forearm = -0.08
			right_forearm = -0.14
			neck = 0.14
		"sweeping":
			left_arm = -0.78 + wave * 0.18
			right_arm = -0.94 - wave * 0.22
			left_forearm = -0.16
			right_forearm = -0.30
		"settle":
			left_arm = -0.04
			right_arm = -0.04

	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, left_arm)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, right_arm)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, left_forearm)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, right_forearm)
	_apply_bone_rotation("thigh_left", Vector3.RIGHT, left_leg)
	_apply_bone_rotation("thigh_right", Vector3.RIGHT, right_leg)
	_apply_bone_rotation("spine", Vector3.RIGHT, spine)
	_apply_bone_rotation("neck", Vector3.RIGHT, neck)

	var finger_curl := 0.0
	if action == "checking_fence":
		finger_curl = 0.24
	elif action == "gripping_fence":
		finger_curl = 0.88
	elif action == "holding_fence":
		finger_curl = 0.96
	elif action in ["lifting", "carrying", "laying_panel", "aligning_panel"]:
		finger_curl = 0.72
	if not is_equal_approx(finger_curl, _last_finger_curl):
		_apply_hand_grip("left", finger_curl)
		_apply_hand_grip("right", finger_curl)
		_last_finger_curl = finger_curl


func _cache_worker_skeleton() -> void:
	_skeleton = _find_skeleton(_worker_model)
	_bone_indices.clear()
	_bone_rest_rotations.clear()
	if not is_instance_valid(_skeleton):
		return

	for bone_index in range(_skeleton.get_bone_count()):
		var bone_name := _normalize_bone_name(_skeleton.get_bone_name(bone_index))
		var side := _get_bone_side(bone_name)
		if side == "":
			continue

		if _is_upper_arm_bone(bone_name):
			_bone_indices["upperarm_" + side] = bone_index
		elif _is_lower_arm_bone(bone_name):
			_bone_indices["lowerarm_" + side] = bone_index
		elif _is_upper_leg_bone(bone_name):
			_bone_indices["thigh_" + side] = bone_index
		elif bone_name.contains("hand") and not bone_name.contains("thumb") and not bone_name.contains("index") and not bone_name.contains("middle") and not bone_name.contains("ring") and not bone_name.contains("pinky"):
			_bone_indices["hand_" + side] = bone_index
		else:
			for finger_name in ["thumb", "index", "middle", "ring", "pinky"]:
				for joint_index in range(1, 4):
					var finger_key: String = "hand" + str(finger_name) + str(joint_index)
					if bone_name.contains(finger_key):
						_bone_indices["finger_%s_%s_%d" % [side, finger_name, joint_index]] = bone_index

		if bone_name.contains("spine") and not _bone_indices.has("spine"):
			_bone_indices["spine"] = bone_index
		elif bone_name.contains("neck") and not _bone_indices.has("neck"):
			_bone_indices["neck"] = bone_index

	for bone_key in _bone_indices.keys():
		var cached_bone_index := int(_bone_indices[bone_key])
		_bone_rest_rotations[bone_key] = _skeleton.get_bone_rest(cached_bone_index).basis.get_rotation_quaternion()


func _normalize_bone_name(value: String) -> String:
	return value.to_lower().replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "")


func _is_upper_arm_bone(value: String) -> bool:
	return value.contains("upperarm") or value.ends_with("leftarm") or value.ends_with("rightarm") or value.ends_with("arm.l") or value.ends_with("arm.r")


func _is_lower_arm_bone(value: String) -> bool:
	return value.contains("lowerarm") or value.contains("forearm")


func _is_upper_leg_bone(value: String) -> bool:
	return value.contains("thigh") or value.contains("upleg")


func _get_bone_side(bone_name: String) -> String:
	if bone_name.contains("left") or bone_name.ends_with("l"):
		return "left"
	if bone_name.contains("right") or bone_name.ends_with("r"):
		return "right"
	return ""


func _apply_bone_rotation(bone_key: String, axis: Vector3, angle: float) -> void:
	if not _bone_indices.has(bone_key):
		return
	var bone_index := int(_bone_indices[bone_key])
	var rest_rotation: Quaternion = _bone_rest_rotations.get(bone_key, Quaternion.IDENTITY)
	_skeleton.set_bone_pose_rotation(bone_index, rest_rotation * Quaternion(axis, angle))


func _apply_hand_grip(side: String, curl_amount: float) -> void:
	for finger_index in range(FINGER_NAMES.size()):
		for joint_index in range(1, 4):
			var key := "finger_%s_%s_%d" % [side, FINGER_NAMES[finger_index], joint_index]
			var segment_curl := float(FINGER_JOINT_CURL[joint_index - 1])
			if finger_index == 0:
				segment_curl *= 0.78
			_apply_bone_rotation(key, Vector3.RIGHT, curl_amount * segment_curl)
	_apply_bone_rotation("hand_" + side, Vector3.RIGHT, -curl_amount * 0.08)


func _cache_worker_animations() -> void:
	_animation_player = _find_animation_player(_worker_model)
	_walk_animation_name = ""
	_active_animation_name = ""
	if not is_instance_valid(_animation_player):
		return

	# Rigged clips are stepped manually at a distance-aware rate instead of
	# being evaluated for all ten workers on every render frame.
	_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for animation_name in _animation_player.get_animation_list():
		if _walk_animation_name.is_empty() and str(animation_name).to_lower().contains("walk"):
			_walk_animation_name = str(animation_name)
			var animation := _animation_player.get_animation(animation_name)
			if animation != null:
				animation.loop_mode = Animation.LOOP_LINEAR

		# Only the supplied walk/run clips are expected from this source model.
	set_meta("worker_walk_animation", _walk_animation_name)
	set_meta("worker_animation_process_mode", "manual_advance")


func _refresh_pose_update_budget(delta: float) -> void:
	_pose_budget_refresh -= delta
	if _pose_budget_refresh > 0.0:
		return
	_pose_budget_refresh = 0.5
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d() if viewport != null else null
	if not is_instance_valid(camera):
		_pose_update_interval = NEAR_POSE_INTERVAL
	else:
		var distance := camera.global_position.distance_to(global_position)
		if distance <= NEAR_ANIMATION_DISTANCE:
			_pose_update_interval = NEAR_POSE_INTERVAL
		elif distance <= MID_ANIMATION_DISTANCE:
			_pose_update_interval = MID_POSE_INTERVAL
		else:
			_pose_update_interval = FAR_POSE_INTERVAL
	set_meta("worker_animation_step_hz", roundi(1.0 / _pose_update_interval))


func _play_worker_animation(animation_name: String, playback_speed: float) -> void:
	if not is_instance_valid(_animation_player) or animation_name.is_empty():
		return
	if _active_animation_name == animation_name and _animation_player.is_playing():
		return
	_animation_player.play(animation_name, -1.0, playback_speed)
	_active_animation_name = animation_name


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _force_worker_renderables_visible(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).visible = true
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.visible = true
		geometry.layers = 1
	for child in node.get_children():
		_force_worker_renderables_visible(child)


func _apply_mobile_crowd_render_budget(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for child in node.get_children():
		_apply_mobile_crowd_render_budget(child)


