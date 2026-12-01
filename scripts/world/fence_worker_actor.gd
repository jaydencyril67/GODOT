extends CharacterBody3D
## Individual hands-off patrol actor for the campus fence crew.
## Workers walk the outside perimeter, pause at their own intervals, and look at
## the fence without touching, removing, carrying, or installing anything.

const PATROL_REFERENCE_SPEED := 1.08
const PATROL_ARRIVAL_DISTANCE := 0.24
const PATROL_STRIDE_LENGTH := 1.32
const GRAVITY := 18.0
const WORKER_COLLISION_LAYER := 4
const WORKER_COLLISION_MASK := 1 | WORKER_COLLISION_LAYER
const WORKER_SEPARATION_RADIUS := 1.85
const WORKER_SEPARATION_LATERAL_LIMIT := 0.88
const WORKER_PASSING_LANE_OFFSET := 1.35
const MACHINE_YIELD_CLEARANCE := 0.72
const NEAR_ANIMATION_DISTANCE := 24.0
const MID_ANIMATION_DISTANCE := 64.0
const NEAR_POSE_INTERVAL := 1.0 / 24.0
const MID_POSE_INTERVAL := 1.0 / 15.0
const FAR_POSE_INTERVAL := 1.0 / 8.0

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
var _bone_rest_positions: Dictionary = {}
var _ignored_collision_ids: Dictionary = {}
var _patrol_waypoints: Array[Dictionary] = []
var _patrol_waypoint_index := 0
var _patrol_state := "waiting"
var _action_state := "waiting"
var _patrol_timer := 0.0
var _patrol_speed := PATROL_REFERENCE_SPEED
var _patrol_target_position := Vector3.ZERO
var _patrol_fence_target := Vector3.ZERO
var _patrol_outward := Vector3.ZERO
var _avoidance_active := false
var _avoidance_reason := "none"
var _passing_peer_instance_id := 0
var _walk_phase := 0.0
var _measured_walk_speed := 0.0
var _last_physics_position := Vector3.ZERO
var _has_physics_position := false
var _last_walk_distance := 0.0
var _work_enabled := true
var _at_workstation := true
var _pose_update_accumulator := 0.0
var _pose_update_interval := NEAR_POSE_INTERVAL
var _pose_budget_refresh := 0.0
var _gate_work_mode := false
var _custom_work_role := ""
var _gate_work_position := Vector3.ZERO
var _gate_standby_position := Vector3.ZERO
var _gate_look_target := Vector3.ZERO


func initialize(
	worker_model: Node3D,
	profile: Dictionary,
	worker_index: int,
	_physics_parent: Node3D
) -> void:
	_worker_index = worker_index
	_profile = profile.duplicate(true)
	_worker_model = worker_model
	name = str(profile.get("node_name", "FenceWorker_%02d" % (worker_index + 1)))
	collision_layer = WORKER_COLLISION_LAYER
	collision_mask = WORKER_COLLISION_MASK
	floor_snap_length = 0.30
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
	# The supplied Grab3D rig faces +Z, while CharacterBody3D faces -Z.
	_visual_root.rotation.y = PI
	var height_scale := float(profile.get("height_scale", 1.0))
	var width_scale := float(profile.get("width_scale", 1.0))
	_visual_root.scale = Vector3(width_scale, height_scale, width_scale)
	add_child(_visual_root)

	if is_instance_valid(_worker_model):
		_worker_model.name = "Rigged_Grab3D_Patrol_Worker"
		_worker_model.visible = true
		_visual_root.add_child(_worker_model)
		_force_worker_renderables_visible(_worker_model)
		_apply_mobile_crowd_render_budget(_worker_model)
		_cache_worker_skeleton()
		_cache_worker_animations()
		set_meta("finger_grip_bone_count", 0)
		set_meta("finger_grip_animation_enabled", false)
		set_meta("integrated_head_protection", bool(_worker_model.get_meta("integrated_head_protection", false)))
		set_meta("complete_construction_uniform", bool(_worker_model.get_meta("complete_construction_uniform", false)))

	set_meta("worker_model_source", "Grab3D_CC0_Rigged_GLTF")
	set_meta("workwear_geometry_style", "complete_skinned_character_asset")
	set_meta("hardhat_geometry_style", "integrated_source_model_hardhat")
	set_meta("hardhat_attached_to_head_bone", false)
	set_meta("worker_profile_id", str(profile.get("id", "")))
	set_meta("worker_role", str(profile.get("label", "PATROL WORKER")))
	set_meta("human_asset_based", true)
	set_meta("has_box_geometry", false)
	set_meta("physics_collision_layer", collision_layer)
	set_meta("physics_collision_mask", collision_mask)
	set_meta("worker_walk_animation", _walk_animation_name)
	set_meta("worker_animation_update_mode", "distance_synced_manual_rigged_walk")
	set_meta("worker_animation_rates_hz", "24_near_15_mid_8_far")
	set_meta("worker_idle_physics_mode", "sleep_while_standing_on_ground")
	set_meta("worker_interaction_mode", "hands_off_independent_fence_patrol")
	set_meta("worker_contact_enabled", false)
	set_meta("worker_peer_collision_enabled", true)
	set_meta("worker_collision_mask", collision_mask)
	set_meta("worker_peer_separation_metres", WORKER_SEPARATION_RADIUS)
	set_meta("worker_passing_lane_offset_metres", WORKER_PASSING_LANE_OFFSET)
	set_meta("worker_machine_yield_mode", "same_side_road_or_plot_detour")
	set_meta("worker_can_pull_fence", false)
	set_meta("worker_can_carry_materials", false)
	set_meta("worker_can_install_components", false)
	set_meta("worker_can_use_tools", false)
	set_meta("worker_locomotion_mode", "rigged_walk_clip_synced_to_real_ground_displacement_with_joint_fallback")
	set_meta("worker_patrol_standoff_metres", 1.55)
	set_meta("worker_patrol_states", "walking_observing_fence_walking")
	set_meta("worker_physics_mode", "character_body_respects_ground_fence_and_gate_colliders")
	set_meta("carries_tools_or_materials", false)
	add_to_group("campus_fence_workers")


func set_patrol_route(waypoints: Array, start_index: int, initial_delay: float = 0.0) -> void:
	_patrol_waypoints.clear()
	for waypoint_value in waypoints:
		if not waypoint_value is Dictionary:
			continue
		var waypoint: Dictionary = waypoint_value
		if not waypoint.get("position", Vector3.ZERO) is Vector3:
			continue
		if not waypoint.get("fence_target", Vector3.ZERO) is Vector3:
			continue
		_patrol_waypoints.append(waypoint.duplicate(true))

	if _patrol_waypoints.is_empty():
		_patrol_state = "waiting"
		_action_state = "waiting"
		_at_workstation = true
		set_physics_process(false)
		set_meta("patrol_waypoint_count", 0)
		return

	_patrol_waypoint_index = wrapi(start_index, 0, _patrol_waypoints.size())
	_apply_current_waypoint()
	var waypoint_position: Vector3 = _patrol_target_position
	if global_position.distance_to(waypoint_position) <= PATROL_ARRIVAL_DISTANCE * 1.5:
		_begin_fence_observation(maxf(initial_delay, 0.0))
	else:
		_patrol_state = "walking"
		_action_state = "walking"
		_at_workstation = false
		set_physics_process(true)

	var profile_speed_offset := float(posmod(_worker_index * 7, 5) - 2) * 0.045
	_patrol_speed = PATROL_REFERENCE_SPEED + profile_speed_offset
	set_meta("patrol_waypoint_count", _patrol_waypoints.size())
	set_meta("patrol_start_waypoint", _patrol_waypoint_index)
	set_meta("patrol_walk_speed_metres_per_second", _patrol_speed)
	set_meta("patrol_initial_delay_seconds", initial_delay)
	set_meta("patrol_is_independent", true)
	set_meta("patrol_look_duration_seconds", _patrol_timer)
	set_process(_work_enabled)


func set_work_target(target: Vector3, _phase_name: String = "", _role_name: String = "") -> void:
	# Compatibility adapter: legacy callers can only assign a non-contact
	# observation point. All live construction code uses set_patrol_route().
	var facing_target := target + Vector3.FORWARD
	var single_waypoint: Array[Dictionary] = [{
		"position": target,
		"fence_target": facing_target
	}]
	set_patrol_route(single_waypoint, 0)


func set_fence_work_target(
	work_position: Vector3,
	fence_target: Vector3,
	_phase_name: String = "",
	_role_name: String = "",
	_fence_direction: Vector3 = Vector3.ZERO,
	_segment_index: int = -1
) -> void:
	# Legacy name retained for compatibility, but the worker only observes.
	var single_waypoint: Array[Dictionary] = [{
		"position": work_position,
		"fence_target": fence_target
	}]
	set_patrol_route(single_waypoint, 0)




func set_security_building_work_cycle(
	work_position: Vector3,
	standby_position: Vector3,
	look_target: Vector3,
	work_role: String,
	initial_delay: float = 0.0
) -> void:
	_custom_work_role = work_role.strip_edges()
	set_gate_work_cycle(work_position, standby_position, look_target, initial_delay)
	set_meta("security_building_work_cycle_enabled", true)
	set_meta("security_building_work_role", _custom_work_role)
	set_meta("security_building_work_states", "walking_to_workstation_squatting_performing_building_task_standing_inspecting_work_walking_back")
	set_meta("construction_work_task", _custom_work_role)


func set_gate_work_cycle(
	work_position: Vector3,
	standby_position: Vector3,
	look_target: Vector3,
	initial_delay: float = 0.0
) -> void:
	# Gate-only state machine: approach, crouch and work, inspect upright,
	# return to a clear staging lane, then repeat. Fence patrols stay unchanged.
	_gate_work_mode = true
	_gate_work_position = work_position
	_gate_standby_position = standby_position
	_gate_look_target = look_target
	_patrol_state = "gate_work_cycle"
	_action_state = "standing_looking_at_gate"
	_at_workstation = false
	_patrol_timer = maxf(initial_delay, 0.0)
	_measured_walk_speed = 0.0
	velocity = Vector3.ZERO
	_face_target(_gate_look_target, 1.0)
	_apply_gate_inspection_pose()
	set_meta("gate_work_cycle_enabled", true)
	set_meta("gate_work_states", "walking_to_gate_squatting_at_gate_standing_inspecting_gate_walking_back_to_standby")
	set_meta("gate_work_uses_squat_pose", true)
	set_meta("gate_worker_pose", "standing_and_inspecting_gate")
	set_physics_process(false)
	set_process(_work_enabled)


func _start_gate_approach() -> void:
	_action_state = "walking_to_gate"
	_at_workstation = false
	_measured_walk_speed = 0.0
	set_physics_process(true)


func _begin_gate_squat() -> void:
	_action_state = "squatting_at_gate"
	_at_workstation = true
	_patrol_timer = 2.15 + float(posmod(_worker_index * 7, 5)) * 0.32
	_measured_walk_speed = 0.0
	velocity = Vector3.ZERO
	_face_target(_gate_look_target, 1.0)
	_apply_gate_squat_pose()
	set_physics_process(not is_on_floor())
	set_meta("gate_work_action_count", int(get_meta("gate_work_action_count", 0)) + 1)


func _begin_gate_inspection() -> void:
	_action_state = "standing_inspecting_gate"
	_at_workstation = true
	_patrol_timer = 1.0 + float(posmod(_worker_index * 5, 4)) * 0.22
	_measured_walk_speed = 0.0
	_face_target(_gate_look_target, 1.0)
	_apply_gate_inspection_pose()
	set_physics_process(not is_on_floor())


func _begin_gate_return() -> void:
	_action_state = "walking_back_to_standby"
	_at_workstation = false
	_measured_walk_speed = 0.0
	set_physics_process(true)


func _begin_gate_standby() -> void:
	_action_state = "standing_looking_at_gate"
	_at_workstation = false
	_patrol_timer = 1.15 + float(posmod(_worker_index * 3, 4)) * 0.24
	_measured_walk_speed = 0.0
	_face_target(_gate_look_target, 1.0)
	_apply_gate_inspection_pose()
	set_physics_process(not is_on_floor())


func _process_gate_work_cycle(delta: float, pose_delta: float) -> void:
	match _action_state:
		"standing_looking_at_gate":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_gate_look_target, clampf(delta * 2.8, 0.0, 1.0))
			if pose_delta > 0.0:
				_apply_gate_inspection_pose()
			if _patrol_timer <= 0.0:
				_start_gate_approach()
		"walking_to_gate", "walking_back_to_standby":
			if is_instance_valid(_animation_player) and not _walk_animation_name.is_empty():
				if _measured_walk_speed > 0.06:
					var speed_ratio := clampf(_measured_walk_speed / PATROL_REFERENCE_SPEED, 0.68, 1.18)
					_play_worker_animation(_walk_animation_name, speed_ratio)
					if pose_delta > 0.0:
						_animation_player.advance(pose_delta)
				else:
					_stop_walk_animation()
			elif pose_delta > 0.0 and _measured_walk_speed > 0.06:
				_apply_procedural_walk_pose()
		"squatting_at_gate":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_gate_look_target, clampf(delta * 3.0, 0.0, 1.0))
			if pose_delta > 0.0:
				_apply_gate_squat_pose()
			if _patrol_timer <= 0.0:
				_begin_gate_inspection()
		"standing_inspecting_gate":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_gate_look_target, clampf(delta * 2.8, 0.0, 1.0))
			if pose_delta > 0.0:
				_apply_gate_inspection_pose()
			if _patrol_timer <= 0.0:
				_begin_gate_return()


func _gate_work_physics_process(delta: float) -> void:
	var target := _gate_work_position if _action_state == "walking_to_gate" else _gate_standby_position
	var to_target := target - global_position
	to_target.y = 0.0
	var remaining_distance := to_target.length()
	if remaining_distance <= 0.28:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = -0.05
		else:
			velocity.y -= GRAVITY * delta
		move_and_slide()
		if _action_state == "walking_to_gate":
			_begin_gate_squat()
		else:
			_begin_gate_standby()
		return

	var direction := to_target / maxf(remaining_distance, 0.001)
	# Reserved work lanes keep the crew separated; this proximity correction
	# and mutual CharacterBody collision prevent accidental overlap or passing.
	var separation := Vector3.ZERO
	var parent_node := get_parent()
	if is_instance_valid(parent_node):
		for peer_value in parent_node.get_children():
			if peer_value == self or not peer_value is CharacterBody3D:
				continue
			var peer := peer_value as CharacterBody3D
			if not peer.is_in_group("campus_gate_workers"):
				continue
			var away := global_position - peer.global_position
			away.y = 0.0
			var peer_distance := away.length()
			if peer_distance > 0.001 and peer_distance < 0.92:
				separation += away.normalized() * ((0.92 - peer_distance) / 0.92)
	if separation.length_squared() > 0.001:
		direction = (direction + separation * 1.35).normalized()

	_face_target(global_position + direction, clampf(delta * 5.0, 0.0, 1.0))
	var move_speed := minf(0.92, maxf(0.38, remaining_distance * 1.2))
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if is_on_floor():
		velocity.y = -0.05
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	var current_position := global_position
	if _has_physics_position:
		var actual_step := current_position - _last_physics_position
		actual_step.y = 0.0
		var actual_distance := actual_step.length()
		_last_walk_distance += actual_distance
		_measured_walk_speed = actual_distance / maxf(delta, 0.001)
		if actual_distance > 0.0005:
			_walk_phase = fposmod(_walk_phase + actual_distance * TAU / PATROL_STRIDE_LENGTH, TAU)
	else:
		_measured_walk_speed = 0.0
	_last_physics_position = current_position
	_has_physics_position = true


func _apply_gate_squat_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	# Balanced crouch with knees bent and both hands reaching toward the work.
	_apply_bone_rotation("thigh_left", Vector3.RIGHT, -0.92)
	_apply_bone_rotation("thigh_right", Vector3.RIGHT, -0.92)
	_apply_bone_rotation("calf_left", Vector3.RIGHT, 1.18)
	_apply_bone_rotation("calf_right", Vector3.RIGHT, 1.18)
	_apply_bone_rotation("spine", Vector3.RIGHT, 0.22)
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.70)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.70)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, -0.88)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, -0.88)
	set_meta("gate_worker_pose", "squatting_and_working")


func _apply_gate_inspection_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.18)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.18)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, 0.12)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, 0.12)
	_apply_bone_rotation("neck", Vector3.RIGHT, sin(_patrol_timer * 1.2 + float(_worker_index)) * 0.045)
	set_meta("gate_worker_pose", "standing_and_inspecting_gate")


func ignore_collision_body(body: PhysicsBody3D) -> void:
	if not is_instance_valid(body):
		return
	add_collision_exception_with(body)
	_ignored_collision_ids[body.get_instance_id()] = true


func ignores_collision_body(body: PhysicsBody3D) -> bool:
	return is_instance_valid(body) and _ignored_collision_ids.has(body.get_instance_id())


func set_work_enabled(enabled: bool) -> void:
	_work_enabled = enabled
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	set_process(enabled)
	if not enabled:
		set_physics_process(false)
		_measured_walk_speed = 0.0
		if is_instance_valid(_animation_player):
			_animation_player.stop()
		_active_animation_name = ""
		return

	var gate_is_moving := _gate_work_mode and _action_state in ["walking_to_gate", "walking_back_to_standby"]
	var needs_physics := gate_is_moving or _patrol_state == "walking" or not is_on_floor()
	set_physics_process(needs_physics)


func get_action_state() -> String:
	return _action_state


func is_carrying_load() -> bool:
	return false


func get_work_profile() -> Dictionary:
	return _profile.duplicate(true)


func get_work_role() -> String:
	return _custom_work_role if not _custom_work_role.is_empty() else ("gate_installer" if _gate_work_mode else "patrol_observer")


func get_distance_walked() -> float:
	return _last_walk_distance


func _apply_current_waypoint() -> void:
	if _patrol_waypoints.is_empty():
		return
	var waypoint: Dictionary = _patrol_waypoints[_patrol_waypoint_index]
	_patrol_target_position = waypoint.get("position", global_position)
	_patrol_fence_target = waypoint.get("fence_target", _patrol_target_position + Vector3.FORWARD)
	_patrol_outward = waypoint.get("outward", _patrol_target_position - _patrol_fence_target)
	_patrol_outward.y = 0.0
	if _patrol_outward.length_squared() > 0.001:
		_patrol_outward = _patrol_outward.normalized()
	else:
		_patrol_outward = Vector3.ZERO
	set_meta("patrol_outward_direction", _patrol_outward)


func _get_observation_duration() -> float:
	# Each worker/waypoint pair gets its own repeatable pause length. This keeps
	# the crew from stopping and starting as one synchronized group.
	var variation := float(posmod(_worker_index * 17 + _patrol_waypoint_index * 11, 23)) / 22.0
	return 1.45 + variation * 2.05


func _begin_fence_observation(extra_delay: float = 0.0) -> void:
	_patrol_state = "observing_fence"
	_action_state = "observing_fence"
	_at_workstation = true
	_measured_walk_speed = 0.0
	_patrol_timer = _get_observation_duration() + maxf(extra_delay, 0.0)
	set_meta("patrol_look_duration_seconds", _patrol_timer)
	_face_target(_patrol_fence_target, 1.0)
	if is_instance_valid(_animation_player):
		_animation_player.stop()
	_active_animation_name = ""
	if is_instance_valid(_skeleton):
		_skeleton.reset_bone_poses()
	_apply_patrol_idle_pose()
	set_physics_process(not is_on_floor())


func _start_next_patrol_leg() -> void:
	if _patrol_waypoints.size() < 2:
		_begin_fence_observation()
		return
	for attempt in range(_patrol_waypoints.size()):
		_patrol_waypoint_index = wrapi(_patrol_waypoint_index + 1, 0, _patrol_waypoints.size())
		_apply_current_waypoint()
		var offset := _patrol_target_position - global_position
		offset.y = 0.0
		if offset.length() > PATROL_ARRIVAL_DISTANCE * 2.0:
			break
	_patrol_state = "walking"
	_action_state = "walking"
	_at_workstation = false
	_measured_walk_speed = 0.0
	set_physics_process(true)


func _face_target(target: Vector3, turn_weight: float) -> void:
	var direction := target - global_position
	direction.y = 0.0
	if direction.length_squared() <= 0.001:
		return
	var desired_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(turn_weight, 0.0, 1.0))


func _get_safe_avoidance_side() -> Vector3:
	if _patrol_outward.length_squared() <= 0.001:
		return Vector3.ZERO
	var outward := _patrol_outward.normalized()
	var current_side := (global_position - _patrol_fence_target).dot(outward)
	return outward if current_side >= -0.05 else -outward


func _get_machine_yield_offset(safe_side: Vector3) -> float:
	if safe_side.length_squared() <= 0.001 or get_tree() == null:
		return 0.0
	var required_offset := 0.0
	for machine_value in get_tree().get_nodes_in_group("campus_fence_machines"):
		var machine := machine_value as Node3D
		if not is_instance_valid(machine) or not bool(machine.get_meta("work_enabled", false)):
			continue
		var extents_value: Variant = machine.get_meta("machine_half_extents", Vector3.ZERO)
		if not extents_value is Vector3:
			continue
		var half_extents: Vector3 = extents_value
		if half_extents.x <= 0.0 or half_extents.z <= 0.0:
			continue
		var machine_basis := machine.global_transform.basis.orthonormalized()
		var machine_local_offset := machine_basis.inverse() * (global_position - machine.global_position)
		# Keep the avoidance envelope wider than the machine body. This
		# hysteresis prevents a worker from snapping back into the vehicle's
		# path immediately after reaching the safe passing position.
		var inside_machine_sweep := (
			absf(machine_local_offset.x) <= half_extents.x + MACHINE_YIELD_CLEARANCE + 0.30
			and absf(machine_local_offset.z) <= half_extents.z + 0.40
		)
		if not inside_machine_sweep:
			continue
		var route_side_distance := (_patrol_target_position - _patrol_fence_target).dot(safe_side)
		var safe_clear_distance := half_extents.x + MACHINE_YIELD_CLEARANCE
		required_offset = maxf(required_offset, maxf(safe_clear_distance - route_side_distance, 0.0))
	return required_offset


func _get_peer_yield_offset(direction: Vector3) -> float:
	if direction.length_squared() <= 0.001 or get_tree() == null:
		return 0.0
	var travel_direction := direction.normalized()

	# Keep the chosen peer in front of us until we have actually passed them.
	# Without this short-lived lock, the detour can end at the worker's side and
	# pull the trailing actor straight back into the same collision.
	if _passing_peer_instance_id != 0:
		var passing_peer := instance_from_id(_passing_peer_instance_id) as CharacterBody3D
		if is_instance_valid(passing_peer) and passing_peer != self:
			var passing_separation := passing_peer.global_position - global_position
			passing_separation.y = 0.0
			var passing_along := passing_separation.dot(travel_direction)
			if passing_separation.length() <= WORKER_SEPARATION_RADIUS + 0.60 and passing_along >= -0.70:
				return WORKER_PASSING_LANE_OFFSET
		_passing_peer_instance_id = 0

	for peer_value in get_tree().get_nodes_in_group("campus_fence_workers"):
		var peer := peer_value as CharacterBody3D
		if not is_instance_valid(peer) or peer == self:
			continue
		var separation := peer.global_position - global_position
		separation.y = 0.0
		var distance := separation.length()
		if distance > WORKER_SEPARATION_RADIUS:
			continue
		var along_route := separation.dot(travel_direction)
		if along_route < -0.15:
			continue
		var lateral_offset := (separation - travel_direction * along_route).length()
		if lateral_offset <= WORKER_SEPARATION_LATERAL_LIMIT:
			# The trailing worker takes the outside passing lane and keeps the
			# detour until it has physically cleared the colleague.
			_passing_peer_instance_id = peer.get_instance_id()
			return WORKER_PASSING_LANE_OFFSET
	return 0.0


func _get_dynamic_avoidance_target(direction: Vector3) -> Vector3:
	var safe_side := _get_safe_avoidance_side()
	if safe_side.length_squared() <= 0.001:
		_avoidance_active = false
		_avoidance_reason = "none"
		return _patrol_target_position
	var machine_offset := _get_machine_yield_offset(safe_side)
	var peer_offset := _get_peer_yield_offset(direction)
	var side_offset := maxf(machine_offset, peer_offset)
	_avoidance_active = side_offset > 0.01
	var passing_advance := Vector3.ZERO
	if peer_offset > 0.01 and direction.length_squared() > 0.001:
		var passing_peer := instance_from_id(_passing_peer_instance_id) as CharacterBody3D
		if is_instance_valid(passing_peer):
			var travel_direction := direction.normalized()
			var peer_distance_ahead := (passing_peer.global_position - global_position).dot(travel_direction)
			passing_advance = travel_direction * maxf(peer_distance_ahead + 1.05, 1.05)
	if machine_offset > 0.01:
		_avoidance_reason = "yield_to_moving_machine"
	elif peer_offset > 0.01:
		_avoidance_reason = "worker_passing_lane"
	else:
		_avoidance_reason = "none"
	set_meta("worker_avoidance_active", _avoidance_active)
	set_meta("worker_avoidance_reason", _avoidance_reason)
	return _patrol_target_position + safe_side * side_offset + passing_advance


func _physics_process(delta: float) -> void:
	if _gate_work_mode:
		if not _work_enabled:
			return
		if _action_state == "walking_to_gate" or _action_state == "walking_back_to_standby":
			_gate_work_physics_process(delta)
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta
			move_and_slide()
		else:
			velocity = Vector3.ZERO
			set_physics_process(false)
		return

	if not _work_enabled or _patrol_state != "walking":
		if is_on_floor():
			velocity = Vector3.ZERO
			set_physics_process(false)
		else:
			velocity.y -= GRAVITY * delta
			move_and_slide()
		return

	var route_offset := _patrol_target_position - global_position
	route_offset.y = 0.0
	var route_distance := route_offset.length()
	var preferred_direction := route_offset.normalized() if route_distance > 0.001 else -global_basis.z
	var movement_target := _get_dynamic_avoidance_target(preferred_direction)
	var to_target := movement_target - global_position
	to_target.y = 0.0
	var remaining_distance := to_target.length()
	if not _avoidance_active and route_distance <= PATROL_ARRIVAL_DISTANCE:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = -0.05
			move_and_slide()
		_begin_fence_observation()
		return

	if remaining_distance <= PATROL_ARRIVAL_DISTANCE * 0.75 and _avoidance_active:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var direction := to_target / maxf(remaining_distance, 0.001)
		_face_target(global_position + direction, clampf(delta * 5.0, 0.0, 1.0))
		var move_speed := minf(_patrol_speed, maxf(0.40, remaining_distance * 1.35))
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	if is_on_floor():
		velocity.y = -0.05
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()

	var current_position := global_position
	if _has_physics_position:
		var actual_step := current_position - _last_physics_position
		actual_step.y = 0.0
		var actual_distance := actual_step.length()
		_last_walk_distance += actual_distance
		_measured_walk_speed = actual_distance / maxf(delta, 0.001)
		if actual_distance > 0.0005:
			# Drive the fallback gait from real movement, never from elapsed time.
			_walk_phase = fposmod(_walk_phase + actual_distance * TAU / PATROL_STRIDE_LENGTH, TAU)
	else:
		_measured_walk_speed = 0.0
	_last_physics_position = current_position
	_has_physics_position = true

	if not is_on_floor():
		set_physics_process(true)
	elif _patrol_state == "observing_fence":
		set_physics_process(false)


func _process(delta: float) -> void:
	if not _work_enabled:
		return

	# Observation workers normally sleep their physics loop. Wake them when an
	# active machine enters their physical sweep so they can yield before contact.
	if _patrol_state == "observing_fence" and _get_machine_yield_offset(_get_safe_avoidance_side()) > 0.01:
		_patrol_state = "walking"
		_action_state = "walking"
		_at_workstation = false
		_patrol_timer = 0.0
		set_physics_process(true)

	_refresh_pose_update_budget(delta)
	_pose_update_accumulator += delta
	var pose_delta := 0.0
	if _pose_update_accumulator >= _pose_update_interval:
		pose_delta = _pose_update_accumulator
		_pose_update_accumulator = 0.0

	if _gate_work_mode:
		_process_gate_work_cycle(delta, pose_delta)
		return

	if _patrol_state == "observing_fence":
		_patrol_timer = maxf(_patrol_timer - delta, 0.0)
		_face_target(_patrol_fence_target, clampf(delta * 3.5, 0.0, 1.0))
		if pose_delta > 0.0:
			_apply_patrol_idle_pose()
		if _patrol_timer <= 0.0:
			_start_next_patrol_leg()
		return

	if _patrol_state == "walking":
		if is_instance_valid(_animation_player) and not _walk_animation_name.is_empty():
			if _measured_walk_speed > 0.06:
				var speed_ratio := clampf(_measured_walk_speed / PATROL_REFERENCE_SPEED, 0.68, 1.28)
				_play_worker_animation(_walk_animation_name, speed_ratio)
				if pose_delta > 0.0:
					_animation_player.advance(pose_delta)
			else:
				_stop_walk_animation()
		elif pose_delta > 0.0 and _measured_walk_speed > 0.06:
			_apply_procedural_walk_pose()
		return


func _stop_walk_animation() -> void:
	if is_instance_valid(_animation_player) and not _active_animation_name.is_empty():
		_animation_player.stop()
		_active_animation_name = ""
	if is_instance_valid(_skeleton):
		_skeleton.reset_bone_poses()


func _apply_patrol_idle_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.035)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.035)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, 0.045)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, 0.045)
	var head_observe := sin(_patrol_timer * 1.25 + float(_worker_index) * 0.61) * 0.035
	_apply_bone_rotation("neck", Vector3.RIGHT, head_observe)


func _apply_procedural_walk_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	set_meta("walk_fallback_pose_update_count", int(get_meta("walk_fallback_pose_update_count", 0)) + 1)
	set_meta("walk_fallback_drive", "actual_physics_displacement")
	_skeleton.reset_bone_poses()
	var left_stride := sin(_walk_phase)
	var right_stride := sin(_walk_phase + PI)
	var left_lift := maxf(0.0, -left_stride)
	var right_lift := maxf(0.0, -right_stride)

	# Fallback for assets without a usable walk clip: animate thighs, knees,
	# ankles, shoulders and elbows in counter-phase with the actual foot travel.
	_apply_bone_rotation("thigh_left", Vector3.RIGHT, left_stride * 0.43)
	_apply_bone_rotation("thigh_right", Vector3.RIGHT, right_stride * 0.43)
	_apply_bone_rotation("calf_left", Vector3.RIGHT, left_lift * 0.62)
	_apply_bone_rotation("calf_right", Vector3.RIGHT, right_lift * 0.62)
	_apply_bone_rotation("foot_left", Vector3.RIGHT, -left_lift * 0.28 - left_stride * 0.10)
	_apply_bone_rotation("foot_right", Vector3.RIGHT, -right_lift * 0.28 - right_stride * 0.10)
	_apply_bone_rotation("toe_left", Vector3.RIGHT, left_lift * 0.12)
	_apply_bone_rotation("toe_right", Vector3.RIGHT, right_lift * 0.12)
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -right_stride * 0.29)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -left_stride * 0.29)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, 0.12 + absf(right_stride) * 0.035)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, 0.12 + absf(left_stride) * 0.035)
	_apply_bone_rotation("spine", Vector3.UP, sin(_walk_phase) * 0.018)

	if _bone_indices.has("hips"):
		var hips_index := int(_bone_indices["hips"])
		var rest_position: Vector3 = _bone_rest_positions.get("hips", Vector3.ZERO)
		var body_bob := absf(sin(_walk_phase * 2.0)) * 0.018
		_skeleton.set_bone_pose_position(hips_index, rest_position + Vector3.UP * body_bob)


func _apply_bone_rotation(bone_key: String, axis: Vector3, angle: float) -> void:
	if not _bone_indices.has(bone_key):
		return
	var bone_index := int(_bone_indices[bone_key])
	var rest_rotation: Quaternion = _bone_rest_rotations.get(bone_key, Quaternion.IDENTITY)
	_skeleton.set_bone_pose_rotation(bone_index, rest_rotation * Quaternion(axis, angle))


func _cache_worker_skeleton() -> void:
	_skeleton = _find_skeleton(_worker_model)
	_bone_indices.clear()
	_bone_rest_rotations.clear()
	_bone_rest_positions.clear()
	if not is_instance_valid(_skeleton):
		return

	for bone_index in range(_skeleton.get_bone_count()):
		var bone_name := _normalize_bone_name(_skeleton.get_bone_name(bone_index))
		var side := _get_bone_side(bone_name)
		if side != "":
			if _is_upper_arm_bone(bone_name):
				_bone_indices["upperarm_" + side] = bone_index
			elif _is_lower_arm_bone(bone_name):
				_bone_indices["lowerarm_" + side] = bone_index
			elif _is_upper_leg_bone(bone_name):
				_bone_indices["thigh_" + side] = bone_index
			elif _is_lower_leg_bone(bone_name):
				_bone_indices["calf_" + side] = bone_index
			elif bone_name.contains("toe"):
				_bone_indices["toe_" + side] = bone_index
			elif bone_name.contains("foot"):
				_bone_indices["foot_" + side] = bone_index
		if bone_name.contains("spine") and not _bone_indices.has("spine"):
			_bone_indices["spine"] = bone_index
		elif bone_name.contains("neck") and not _bone_indices.has("neck"):
			_bone_indices["neck"] = bone_index
		elif bone_name.contains("hips") or bone_name.ends_with("pelvis"):
			if not _bone_indices.has("hips"):
				_bone_indices["hips"] = bone_index

	for bone_key in _bone_indices.keys():
		var cached_bone_index := int(_bone_indices[bone_key])
		var rest_transform := _skeleton.get_bone_rest(cached_bone_index)
		_bone_rest_rotations[bone_key] = rest_transform.basis.get_rotation_quaternion()
		_bone_rest_positions[bone_key] = rest_transform.origin


func _normalize_bone_name(value: String) -> String:
	return value.to_lower().replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "")


func _is_upper_arm_bone(value: String) -> bool:
	return value.contains("upperarm") or value.ends_with("leftarm") or value.ends_with("rightarm") or value.ends_with("arml") or value.ends_with("armr")


func _is_lower_arm_bone(value: String) -> bool:
	return value.contains("lowerarm") or value.contains("forearm")


func _is_upper_leg_bone(value: String) -> bool:
	return value.contains("thigh") or value.contains("upleg")


func _is_lower_leg_bone(value: String) -> bool:
	return value.contains("calf") or value.contains("shin") or value.contains("lowerleg") or (value.contains("leg") and not _is_upper_leg_bone(value))


func _get_bone_side(bone_name: String) -> String:
	if bone_name.contains("left") or bone_name.ends_with("l"):
		return "left"
	if bone_name.contains("right") or bone_name.ends_with("r"):
		return "right"
	return ""


func _cache_worker_animations() -> void:
	_animation_player = _find_animation_player(_worker_model)
	_walk_animation_name = ""
	_active_animation_name = ""
	if not is_instance_valid(_animation_player):
		return

	_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for animation_name in _animation_player.get_animation_list():
		var animation_label := str(animation_name).to_lower()
		if animation_label.contains("walk"):
			_walk_animation_name = str(animation_name)
			var animation := _animation_player.get_animation(animation_name)
			if animation != null:
				animation.loop_mode = Animation.LOOP_LINEAR
			break
	set_meta("worker_walk_animation", _walk_animation_name)
	set_meta("worker_animation_process_mode", "manual_advance")
	set_meta("worker_walk_clip_required_for_full_body_gait", not _walk_animation_name.is_empty())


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
		_animation_player.speed_scale = playback_speed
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
