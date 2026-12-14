extends CharacterBody3D

const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")
const WorkerAnimationSystemScript = preload("res://scripts/world/worker_animation_system.gd")
const WorkerHumanMotionLayerScript = preload("res://scripts/world/worker_human_motion_layer.gd")
## Shared character actor for passive campus fence patrols and construction-site roamers.
## Gate crews stand and walk independently around construction sites;
## project managers advance construction separately from worker movement.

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
const NEAR_ANIMATION_DISTANCE := 20.0
const MID_ANIMATION_DISTANCE := 52.0
const FAR_ANIMATION_DISTANCE := 100.0
const NEAR_POSE_INTERVAL := 1.0 / 30.0
const MID_POSE_INTERVAL := 1.0 / 20.0
const FAR_POSE_INTERVAL := 1.0 / 12.0
const DISTANT_POSE_INTERVAL := 1.0 / 6.0
const AVOIDANCE_REFRESH_INTERVAL := 0.12
const SOCIAL_DISCUSSION_SEARCH_DISTANCE := 22.0
const SOCIAL_DISCUSSION_APPROACH_TIMEOUT := 14.0
const SOCIAL_DISCUSSION_MIN_DURATION := 4.5
const SOCIAL_DISCUSSION_MAX_DURATION := 8.0
const SOCIAL_DISCUSSION_COOLDOWN_MIN := 12.0
const SOCIAL_DISCUSSION_COOLDOWN_MAX := 21.0

var _worker_index := 0
var _profile: Dictionary = {}
var _visual_root: Node3D
var _worker_model: Node3D
var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _animation_system
var _walk_animation_name := ""
var _idle_animation_name := ""
var _active_animation_name := ""
var _worker_animation_clips: Dictionary = {}
var _bone_indices: Dictionary = {}
var _bone_rest_rotations: Dictionary = {}
var _bone_rest_positions: Dictionary = {}
var _ignored_collision_ids: Dictionary = {}
var _patrol_waypoints: Array[Dictionary] = []
var _patrol_waypoint_index := 0
var _patrol_state := "waiting"
var _action_state := "waiting"
var _patrol_rng := RandomNumberGenerator.new()
var _social_partner_instance_id := 0
var _social_phase := ""
var _social_timer := 0.0
var _social_approach_timeout := 0.0
var _social_cooldown := 0.0
var _inspection_animation_started := false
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
var _worker_update_accumulator := 0.0
var _worker_safety_accumulator := 0.0
var _pose_update_interval := NEAR_POSE_INTERVAL
var _pose_budget_refresh := 0.0
var _worker_lod_tier := "near"
var _has_cached_movement_target := false
var _cached_movement_target := Vector3.ZERO
var _avoidance_refresh_timer := 0.0
var _gate_work_mode := false
var _custom_work_role := ""
var _gate_work_position := Vector3.ZERO
var _gate_standby_position := Vector3.ZERO
var _gate_look_target := Vector3.ZERO
var _task_mode := ""
var _task_role := ""
var _task_source_root: Node3D
var _task_output_root: Node3D
var _task_tool_node: Node3D
var _task_item_node: Node3D
var _right_hand_attachment: Node3D
var _left_hand_attachment: Node3D
var _task_cart_wheels: Array[Node3D] = []
var _task_pickup_position := Vector3.ZERO
var _task_target_position := Vector3.ZERO
var _task_tool_kind := "hammer"
var _task_item_kind := "steel_component"
var _task_items_placed := 0
var _task_max_materials := 2
var _task_variant_index := -1
var _task_is_cart := false
var _task_is_two_hand_load := false
var _task_load_attached := false
var _task_animation_phase := 0.0
var _construction_roam_mode := false
var _station_roam_mode := false
var _roam_inspection_target := Vector3.ZERO
var _roam_safe_outward := Vector3.ZERO
var _construction_roam_rng := RandomNumberGenerator.new()
var _construction_roam_center := Vector3.ZERO
var _construction_roam_side_axis := Vector3.RIGHT
var _construction_roam_forward_axis := Vector3.FORWARD
var _construction_roam_half_width := 0.8
var _construction_roam_half_depth := 1.0
var _construction_site_bounds_root: Node3D
var _construction_site_bounds_local := Rect2()
var _construction_site_bounds_enabled := false
var _construction_site_boundary_clamp_count := 0


func _exit_tree() -> void:
	# Imported GLB rigs are shared-resource duplicates. Release each duplicate
	# explicitly so its Armature/Skeleton/AnimationPlayer children cannot become
	# orphaned when a generated campus is destroyed during a scene transition.
	if is_instance_valid(_worker_model):
		print("[FenceWorkerActor] teardown model=%s children=%d parent=%s" % [
			_worker_model.name,
			_worker_model.get_child_count(),
			str(_worker_model.get_parent().name) if is_instance_valid(_worker_model.get_parent()) else "<detached>"
		])
		_worker_model.free()
		_worker_model = null
	_skeleton = null
	_animation_player = null


func initialize(
	worker_model: Node3D,
	profile: Dictionary,
	worker_index: int,
	_physics_parent: Node3D
) -> void:
	_worker_index = worker_index
	_patrol_rng.randomize()
	_profile = profile.duplicate(true)
	_worker_model = worker_model
	# Stagger LOD checks and update work so the crew does not spike together.
	_pose_budget_refresh = float(worker_index % 5) * 0.06
	_worker_update_accumulator = float(worker_index % 4) * 0.0025
	_worker_safety_accumulator = float(worker_index % 6) * 0.015
	name = str(profile.get("node_name", "FenceWorker_%02d" % (worker_index + 1)))
	collision_layer = WORKER_COLLISION_LAYER
	collision_mask = WORKER_COLLISION_MASK
	floor_snap_length = 0.30
	floor_max_angle = deg_to_rad(48.0)
	set_process_priority(250)

	var collision := CollisionShape3D.new()
	collision.name = "Worker_Capsule_Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.31
	capsule.height = 1.90
	collision.shape = capsule
	collision.position.y = 0.95
	add_child(collision)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.visible = true
	# The supplied Worker.glb rig faces +Z, while CharacterBody3D faces -Z.
	_visual_root.rotation.y = PI
	var height_scale := float(profile.get("height_scale", 1.0))
	var width_scale := float(profile.get("width_scale", 1.0))
	_visual_root.scale = Vector3(width_scale, height_scale, width_scale)
	add_child(_visual_root)

	if is_instance_valid(_worker_model):
		_worker_model.name = "Rigged_Digital_World_Worker"
		_worker_model.visible = true
		_visual_root.add_child(_worker_model)
		_force_worker_renderables_visible(_worker_model)
		_apply_mobile_crowd_render_budget(_worker_model)
		_cache_worker_skeleton()
		_cache_worker_animations()
		var human_motion_layer := Node.new()
		human_motion_layer.name = "HumanMotionLayer"
		human_motion_layer.set_script(WorkerHumanMotionLayerScript)
		add_child(human_motion_layer)
		human_motion_layer.call("bind", _skeleton, _worker_index)
		set_meta("worker_human_motion_layer_enabled", true)
		set_meta("worker_human_motion_features", "breathing_weight_shift_head_scans_nods_shoulder_roll_hand_gestures_glove_adjustment_head_scratch_dust_brush_social_gestures")
		set_meta("worker_animation_catalog_count", _worker_animation_clips.size())
		set_meta("worker_native_animation_library_ready", _worker_animation_clips.size() >= 20)
		set_meta("worker_visual_height_metres", float(_worker_model.get_meta("worker_normalized_height_metres", 1.84)) * height_scale)
		set_meta("worker_visual_width_scale", width_scale)
		set_meta("worker_body_profile", "broader_player_proportioned_humanoid")
		set_meta("worker_source_height_metres", float(_worker_model.get_meta("worker_source_height_metres", 0.0)))
		set_meta("worker_height_normalization_factor", float(_worker_model.get_meta("worker_height_normalization_factor", 1.0)))
		set_meta("finger_grip_bone_count", 0)
		set_meta("finger_grip_animation_enabled", false)
		set_meta("integrated_head_protection", bool(_worker_model.get_meta("integrated_head_protection", false)))
		set_meta("integrated_clothing", bool(_worker_model.get_meta("integrated_clothing", false)))
		set_meta("complete_construction_uniform", bool(_worker_model.get_meta("complete_construction_uniform", false)))

	set_meta("worker_model_source", "Digital_World_Worker_GLb")
	set_meta("workwear_geometry_style", "built_in_character_clothing")
	set_meta("clothing_system_enabled", false)
	set_meta("hardhat_geometry_style", "source_asset_geometry")
	set_meta("hardhat_attached_to_head_bone", false)
	set_meta("worker_profile_id", str(profile.get("id", "")))
	set_meta("worker_role", str(profile.get("label", "PATROL WORKER")))
	set_meta("human_asset_based", true)
	set_meta("has_box_geometry", false)
	set_meta("physics_collision_layer", collision_layer)
	set_meta("physics_collision_mask", collision_mask)
	set_meta("worker_walk_animation", _walk_animation_name)
	set_meta("worker_animation_update_mode", "distance_lod_manual_blended_in_place_native_clips")
	set_meta("worker_animation_transition_blend_seconds", WorkerAnimationSystemScript.DEFAULT_TRANSITION_BLEND_SECONDS)
	set_meta("worker_auto_walk_idle_cycle", true)
	set_meta("worker_animation_rates_hz", "30_near_20_mid_12_far_6_distant")
	set_meta("worker_visibility_culling_enabled", false)
	set_meta("worker_process_throttle_mode", "distance_scaled_elapsed_time_accumulator")
	set_meta("worker_visibility_cull_distance_metres", 0.0)
	set_meta("worker_avoidance_refresh_interval_seconds", AVOIDANCE_REFRESH_INTERVAL)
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
	set_meta("worker_locomotion_mode", "native_walk_loop_synced_to_real_ground_displacement")
	set_meta("worker_patrol_standoff_metres", 1.55)
	set_meta("worker_patrol_states", "walking_inspecting_meeting_discussing_resuming_walk")
	set_meta("worker_behavior_profile", "continuous_roaming_with_inspection_and_peer_discussion")
	set_meta("worker_social_interactions_enabled", true)
	set_meta("worker_route_teleport_enabled", false)
	set_meta("worker_physics_mode", "character_body_respects_ground_fence_and_gate_colliders")
	set_meta("carries_tools_or_materials", false)
	add_to_group("campus_fence_workers")


func set_patrol_route(waypoints: Array, start_index: int, initial_delay: float = 0.0) -> void:
	_construction_roam_mode = false
	_station_roam_mode = false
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
	_social_partner_instance_id = 0
	_social_phase = ""
	_social_timer = 0.0
	_social_approach_timeout = 0.0
	_inspection_animation_started = false
	_has_cached_movement_target = false
	_avoidance_refresh_timer = 0.0
	_apply_current_waypoint()
	_configure_station_roaming()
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
	set_meta("worker_local_roaming_enabled", _station_roam_mode)
	set_meta("worker_local_roaming_half_width_metres", _construction_roam_half_width)
	set_meta("worker_local_roaming_half_depth_metres", _construction_roam_half_depth)
	set_meta("patrol_look_duration_seconds", _patrol_timer)
	# Select the pose only after the worker-specific movement speed is known.
	if _patrol_state == "walking":
		_play_worker_animation(_get_walk_animation_for_worker(), _get_locomotion_playback_speed(_get_walk_animation_for_worker(), _patrol_speed))
	elif _patrol_state == "observing_fence":
		_play_worker_animation(_get_idle_animation_for_worker(), 1.0)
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




func set_gate_work_cycle(
	work_position: Vector3,
	standby_position: Vector3,
	look_target: Vector3,
	initial_delay: float = 0.0,
	_unused_source_argument: Node3D = null,
	_unused_output_argument: Node3D = null,
	_unused_target_argument: Vector3 = Vector3.ZERO,
	task_mode: String = "gate",
	task_role: String = "",
	_unused_variant_argument: int = -1
) -> void:
	# Gate crews are visual site crews only. The manager advances the build
	# stages; each worker independently walks and stands nearby.
	_task_mode = "gate"
	_task_role = task_role.strip_edges()
	_custom_work_role = _task_role if not _task_role.is_empty() else _custom_work_role
	_gate_work_position = work_position
	_gate_standby_position = standby_position
	_gate_look_target = look_target
	_task_source_root = null
	_task_output_root = null
	_task_target_position = Vector3.ZERO
	_task_items_placed = 0
	_task_load_attached = false
	_task_is_cart = false
	_task_is_two_hand_load = false
	_task_animation_phase = 0.0
	if is_instance_valid(_task_tool_node):
		_task_tool_node.queue_free()
	_task_tool_node = null
	if is_instance_valid(_task_item_node):
		_task_item_node.queue_free()
	_task_item_node = null

	var forward_axis := work_position - standby_position
	forward_axis.y = 0.0
	if forward_axis.length_squared() <= 0.001:
		forward_axis = Vector3.FORWARD
	forward_axis = forward_axis.normalized()
	var side_axis := Vector3.UP.cross(forward_axis)
	if side_axis.length_squared() <= 0.001:
		side_axis = Vector3.RIGHT
	else:
		side_axis = side_axis.normalized()
	set_construction_roam_cycle(
		(work_position + standby_position) * 0.5,
		side_axis,
		forward_axis,
		0.88,
		1.15,
		initial_delay,
		look_target,
		_custom_work_role,
		task_mode
	)
	set_meta("gate_work_cycle_enabled", true)
	set_meta("gate_work_states", "standing_walking_independent_random_site_roaming")
	set_meta("gate_work_uses_squat_pose", false)
	set_meta("gate_worker_pose", "standing")
	set_meta("worker_uses_bend_work_pose", false)
	set_meta("worker_uses_squat_work_pose", false)


func set_construction_site_bounds(site_root: Node3D, width_metres: float, depth_metres: float, edge_margin_metres: float = 0.85) -> void:
	_construction_site_bounds_root = site_root
	var safe_margin_x := minf(maxf(edge_margin_metres, 0.0), maxf(width_metres * 0.25, 0.0))
	var safe_margin_z := minf(maxf(edge_margin_metres, 0.0), maxf(depth_metres * 0.25, 0.0))
	_construction_site_bounds_local = Rect2(
		Vector2(-width_metres * 0.5 + safe_margin_x, -depth_metres * 0.5 + safe_margin_z),
		Vector2(maxf(width_metres - safe_margin_x * 2.0, 0.1), maxf(depth_metres - safe_margin_z * 2.0, 0.1))
	)
	_construction_site_bounds_enabled = true
	_construction_site_boundary_clamp_count = 0
	global_position = clamp_to_construction_site(global_position)
	set_meta("construction_site_bounds_enabled", true)
	set_meta("construction_site_bounds_local", _construction_site_bounds_local)
	set_meta("construction_site_boundary_margin_metres", edge_margin_metres)


func clamp_to_construction_site(world_position: Vector3) -> Vector3:
	if not _construction_roam_mode or not _construction_site_bounds_enabled or not is_instance_valid(_construction_site_bounds_root):
		return world_position
	var local_position := _construction_site_bounds_root.to_local(world_position)
	var safe_x := clampf(local_position.x, _construction_site_bounds_local.position.x, _construction_site_bounds_local.end.x)
	var safe_z := clampf(local_position.z, _construction_site_bounds_local.position.y, _construction_site_bounds_local.end.y)
	if not is_equal_approx(safe_x, local_position.x) or not is_equal_approx(safe_z, local_position.z):
		_construction_site_boundary_clamp_count += 1
		set_meta("construction_site_boundary_clamp_count", _construction_site_boundary_clamp_count)
	local_position.x = safe_x
	local_position.z = safe_z
	return _construction_site_bounds_root.to_global(local_position)


func set_construction_roam_cycle(
	center: Vector3,
	side_axis: Vector3,
	forward_axis: Vector3,
	half_width: float,
	half_depth: float,
	initial_delay: float,
	look_target: Vector3,
	work_role: String,
	construction_mode: String
) -> void:
	_construction_roam_mode = true
	_station_roam_mode = false
	_gate_work_mode = false
	_task_mode = construction_mode
	_task_role = work_role
	_custom_work_role = work_role
	_construction_roam_rng.randomize()

	_construction_roam_center = center
	_construction_roam_center.y = global_position.y
	_construction_roam_forward_axis = forward_axis
	_construction_roam_forward_axis.y = 0.0
	if _construction_roam_forward_axis.length_squared() <= 0.001:
		_construction_roam_forward_axis = Vector3.FORWARD
	_construction_roam_forward_axis = _construction_roam_forward_axis.normalized()
	_construction_roam_side_axis = side_axis
	_construction_roam_side_axis.y = 0.0
	_construction_roam_side_axis -= _construction_roam_forward_axis * _construction_roam_side_axis.dot(_construction_roam_forward_axis)
	if _construction_roam_side_axis.length_squared() <= 0.001:
		_construction_roam_side_axis = Vector3.UP.cross(_construction_roam_forward_axis)
	_construction_roam_side_axis = _construction_roam_side_axis.normalized()
	_construction_roam_half_width = maxf(half_width, 0.35)
	_construction_roam_half_depth = maxf(half_depth, 0.45)
	_gate_look_target = look_target
	_roam_inspection_target = _gate_look_target
	_roam_safe_outward = _construction_roam_forward_axis

	global_position = _construction_roam_center
	reset_physics_interpolation()
	_patrol_waypoints.clear()
	_patrol_state = "observing_fence"
	_action_state = "standing"
	_at_workstation = true
	_patrol_timer = maxf(initial_delay, 0.0) + _construction_roam_rng.randf_range(0.15, 1.35)
	_patrol_speed = PATROL_REFERENCE_SPEED * _construction_roam_rng.randf_range(0.76, 1.18)
	_patrol_target_position = _construction_roam_center
	_patrol_fence_target = _gate_look_target
	_patrol_outward = _construction_roam_forward_axis
	_measured_walk_speed = 0.0
	_last_physics_position = global_position
	_has_physics_position = true
	_has_cached_movement_target = false
	_avoidance_refresh_timer = 0.0
	velocity = Vector3.ZERO
	_stop_walk_animation()
	_apply_patrol_idle_pose()

	set_meta("worker_site_movement_mode", "independent_random_stand_walk")
	set_meta("worker_site_roaming_enabled", true)
	set_meta("worker_site_roam_seed", _construction_roam_rng.seed)
	set_meta("worker_site_roam_half_width_metres", _construction_roam_half_width)
	set_meta("worker_site_roam_half_depth_metres", _construction_roam_half_depth)
	set_meta("worker_site_walk_speed_metres_per_second", _patrol_speed)
	set_meta("worker_individual_walk_and_stand_cycle", true)
	set_meta("worker_interaction_mode", "hands_off_site_roaming_only")
	set_meta("worker_can_use_tools", false)
	set_meta("worker_can_carry_materials", false)
	set_meta("worker_can_install_components", false)
	set_meta("worker_can_pull_material_cart", false)
	set_meta("worker_has_physical_tool", false)
	set_meta("worker_tool_present", false)
	set_meta("worker_tool_type", "none")
	set_meta("worker_material_type", "none")
	set_meta("worker_task_item_present", false)
	set_meta("worker_uses_bend_work_pose", false)
	set_meta("worker_uses_squat_work_pose", false)
	set_meta("worker_work_action_sequence", "stand_walk_random_loop")
	set_meta("worker_idle_physics_mode", "sleep_while_standing_on_ground")
	set_physics_process(not is_on_floor())
	set_process(_work_enabled)


func _resolve_task_specification() -> void:
	var role_key := _task_role.to_lower()
	_task_tool_kind = "hammer"
	_task_item_kind = "steel_component"
	if _task_mode == "gate":
		match _task_variant_index:
			0:
				_task_tool_kind = "club_hammer"
				_task_item_kind = "gate_steel_rail"
			1:
				_task_tool_kind = "spanner"
				_task_item_kind = "gate_hinge_assembly"
			_:
				_task_tool_kind = "impact_driver"
				_task_item_kind = "gate_hardware_trolley"
	else:
		if role_key.contains("supervisor"):
			_task_tool_kind = "clipboard"
			_task_item_kind = "plan_case"
		elif role_key.contains("survey") or role_key.contains("setting out"):
			_task_tool_kind = "measuring_staff"
			_task_item_kind = "survey_tripod"
		elif role_key.contains("foundation"):
			_task_tool_kind = "tie_tool"
			_task_item_kind = "rebar_bundle"
		elif role_key.contains("concrete"):
			_task_tool_kind = "masonry_trowel"
			_task_item_kind = "mortar_bucket"
		elif role_key.contains("structural"):
			_task_tool_kind = "club_hammer"
			_task_item_kind = "steel_beam"
		elif role_key.contains("masonry"):
			_task_tool_kind = "brick_hammer"
			_task_item_kind = "masonry_block"
		elif role_key.contains("glazing"):
			_task_tool_kind = "glass_suction_handle"
			_task_item_kind = "glass_panel"
		elif role_key.contains("electrical"):
			_task_tool_kind = "cable_tool"
			_task_item_kind = "cable_drum_trolley"
		elif role_key.contains("interior"):
			_task_tool_kind = "impact_driver"
			_task_item_kind = "timber_panel"
		else:
			_task_tool_kind = "inspection_board"
			_task_item_kind = "inspection_case"
	_task_is_two_hand_load = _task_item_kind in [
		"gate_steel_rail",
		"steel_beam",
		"rebar_bundle",
		"glass_panel",
		"timber_panel"
	]


func _ensure_task_hand_attachments() -> void:
	if not is_instance_valid(_right_hand_attachment):
		_right_hand_attachment = _create_hand_attachment("right")
	if not is_instance_valid(_left_hand_attachment):
		_left_hand_attachment = _create_hand_attachment("left")


func _create_hand_attachment(side: String) -> Node3D:
	var hand_key := "hand_" + side
	if is_instance_valid(_skeleton) and _bone_indices.has(hand_key):
		var bone_index := int(_bone_indices[hand_key])
		var attachment := BoneAttachment3D.new()
		attachment.name = "Worker_%s_Hand_Attachment" % side.capitalize()
		attachment.bone_name = StringName(_skeleton.get_bone_name(bone_index))
		_skeleton.add_child(attachment)
		return attachment

	var fallback := Node3D.new()
	fallback.name = "Worker_%s_Hand_Attachment_Fallback" % side.capitalize()
	fallback.position = Vector3(0.34 if side == "right" else -0.34, 1.03, -0.10)
	if is_instance_valid(_visual_root):
		_visual_root.add_child(fallback)
	else:
		add_child(fallback)
	return fallback


func _create_task_tool() -> void:
	if is_instance_valid(_task_tool_node):
		_task_tool_node.queue_free()
	_task_tool_node = Node3D.new()
	_task_tool_node.name = "WorkerTool_%s" % _task_tool_kind
	_right_hand_attachment.add_child(_task_tool_node)
	_task_tool_node.position = Vector3(0.02, -0.035, -0.02)
	var steel := _task_material(Color("#66757B"), 0.42, 0.74)
	var dark := _task_material(Color("#273238"), 0.70, 0.08)
	var timber := _task_material(Color("#91633D"), 0.86, 0.0)
	var safety := _task_material(Color("#D58A26"), 0.75, 0.05)
	var paper := _task_material(Color.WHITE, 0.92, 0.0)

	match _task_tool_kind:
		"club_hammer", "brick_hammer":
			_task_add_cylinder(_task_tool_node, "HammerHandle", 0.026, 0.38, Vector3(0.0, -0.13, 0.0), timber)
			_task_add_box(_task_tool_node, "HammerHead", Vector3(0.23, 0.075, 0.085), Vector3(0.0, 0.075, 0.0), steel)
		"spanner", "tie_tool":
			_task_add_cylinder(_task_tool_node, "WrenchShaft", 0.025, 0.34, Vector3(0.0, -0.06, 0.0), steel)
			_task_add_box(_task_tool_node, "WrenchJaw", Vector3(0.13, 0.08, 0.05), Vector3(0.0, 0.13, 0.0), steel)
			_task_add_box(_task_tool_node, "WrenchGrip", Vector3(0.075, 0.10, 0.07), Vector3(0.0, -0.19, 0.0), dark)
		"impact_driver", "cable_tool":
			_task_add_box(_task_tool_node, "PowerToolHousing", Vector3(0.11, 0.23, 0.16), Vector3(0.0, -0.015, 0.0), safety)
			_task_add_cylinder(_task_tool_node, "PowerToolChuck", 0.035, 0.19, Vector3(0.0, 0.095, -0.13), steel, Vector3(PI * 0.5, 0.0, 0.0))
			_task_add_box(_task_tool_node, "PowerToolBattery", Vector3(0.09, 0.075, 0.10), Vector3(0.0, -0.15, 0.015), dark)
		"masonry_trowel":
			_task_add_cylinder(_task_tool_node, "TrowelHandle", 0.026, 0.18, Vector3(0.0, -0.12, 0.0), timber)
			_task_add_box(_task_tool_node, "TrowelNeck", Vector3(0.04, 0.10, 0.04), Vector3(0.0, -0.015, 0.0), steel)
			_task_add_box(_task_tool_node, "TrowelBlade", Vector3(0.20, 0.025, 0.14), Vector3(0.0, 0.075, -0.015), steel)
		"clipboard", "inspection_board":
			_task_add_box(_task_tool_node, "InspectionClipboard", Vector3(0.23, 0.33, 0.035), Vector3(0.0, 0.03, 0.0), dark)
			_task_add_box(_task_tool_node, "ClipboardPaper", Vector3(0.19, 0.27, 0.012), Vector3(0.0, 0.035, -0.025), paper)
			_task_add_box(_task_tool_node, "ClipboardClip", Vector3(0.08, 0.025, 0.018), Vector3(0.0, 0.19, -0.025), steel)
		"measuring_staff":
			_task_add_cylinder(_task_tool_node, "SurveyStaff", 0.022, 0.72, Vector3(0.0, 0.0, 0.0), safety)
			_task_add_box(_task_tool_node, "SurveyStaffTip", Vector3(0.055, 0.08, 0.055), Vector3(0.0, -0.37, 0.0), steel)
		"glass_suction_handle":
			_task_add_box(_task_tool_node, "GlassGripBar", Vector3(0.34, 0.06, 0.07), Vector3(0.0, 0.0, 0.0), safety)
			_task_add_cylinder(_task_tool_node, "GlassSuctionLeft", 0.075, 0.045, Vector3(-0.13, -0.09, 0.0), dark, Vector3(0.0, 0.0, PI * 0.5))
			_task_add_cylinder(_task_tool_node, "GlassSuctionRight", 0.075, 0.045, Vector3(0.13, -0.09, 0.0), dark, Vector3(0.0, 0.0, PI * 0.5))
		_:
			_task_add_cylinder(_task_tool_node, "ToolGrip", 0.025, 0.32, Vector3(0.0, -0.08, 0.0), timber)
			_task_add_box(_task_tool_node, "ToolWorkingHead", Vector3(0.15, 0.07, 0.08), Vector3(0.0, 0.12, 0.0), steel)
	set_meta("worker_tool_present", true)
	set_meta("worker_tool_type", _task_tool_kind)


func _spawn_task_material() -> void:
	_task_item_node = null
	_task_cart_wheels.clear()
	_task_is_cart = _task_item_kind in ["gate_hardware_trolley", "cable_drum_trolley"]
	_task_load_attached = false
	if _task_items_placed >= _task_max_materials:
		set_meta("worker_task_item_present", false)
		return

	var item := Node3D.new()
	item.name = "WorkerMaterial_%s_%02d" % [_task_item_kind, _task_items_placed + 1]
	item.set_meta("construction_material_item", true)
	item.set_meta("material_kind", _task_item_kind)
	item.set_meta("assigned_worker", name)
	var steel := _task_material(Color("#66757B"), 0.42, 0.74)
	var light_steel := _task_material(Color("#9AA6A8"), 0.34, 0.80)
	var timber := _task_material(Color("#91633D"), 0.86, 0.0)
	var concrete := _task_material(Color("#AAA9A2"), 0.94, 0.0)
	var glass: Material = ArchitecturalGlassLibrary.create_material()
	var safety := _task_material(Color("#D58A26"), 0.76, 0.04)
	var paper := _task_material(Color("#E4E0D5"), 0.92, 0.0)

	match _task_item_kind:
		"gate_steel_rail", "steel_beam":
			_task_add_box(item, "SteelComponent", Vector3(1.10, 0.13, 0.12), Vector3.ZERO, steel)
			_task_add_box(item, "ComponentEndPlate", Vector3(0.15, 0.19, 0.16), Vector3(-0.48, 0.0, 0.0), light_steel)
		"gate_hinge_assembly":
			_task_add_box(item, "HingeMountPlate", Vector3(0.20, 0.28, 0.07), Vector3.ZERO, steel)
			_task_add_cylinder(item, "HingeBarrel", 0.055, 0.38, Vector3(0.0, 0.0, 0.08), light_steel)
			_task_add_cylinder(item, "HingePin", 0.018, 0.43, Vector3(0.0, 0.0, 0.08), safety)
		"survey_tripod":
			for angle in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
				_task_add_cylinder(item, "TripodLeg", 0.018, 0.72, Vector3(cos(angle) * 0.18, -0.08, sin(angle) * 0.18), steel, Vector3(sin(angle) * 0.32, 0.0, -cos(angle) * 0.32))
			_task_add_box(item, "SurveyInstrument", Vector3(0.20, 0.13, 0.16), Vector3(0.0, 0.34, 0.0), safety)
		"rebar_bundle":
			for rod_index in range(4):
				_task_add_cylinder(item, "RebarRod", 0.025, 0.92, Vector3((float(rod_index) - 1.5) * 0.06, float(rod_index % 2) * 0.045, 0.0), steel, Vector3(0.0, 0.0, PI * 0.5))
			_task_add_box(item, "RebarTie", Vector3(0.42, 0.05, 0.07), Vector3(0.0, -0.08, 0.0), safety)
		"mortar_bucket":
			_task_add_cylinder(item, "MortarBucket", 0.16, 0.28, Vector3(0.0, 0.0, 0.0), concrete)
			_task_add_cylinder(item, "BucketLip", 0.17, 0.035, Vector3(0.0, 0.15, 0.0), steel)
		"masonry_block":
			_task_add_box(item, "MasonryBlock", Vector3(0.46, 0.22, 0.32), Vector3.ZERO, concrete)
			_task_add_box(item, "BlockCoreFace", Vector3(0.28, 0.025, 0.24), Vector3(0.0, 0.125, 0.0), light_steel)
		"glass_panel":
			_task_add_box(item, "SafetyGlassPanel", Vector3(0.055, 0.82, 0.62), Vector3.ZERO, glass)
			_task_add_box(item, "GlassEdgeTop", Vector3(0.07, 0.04, 0.64), Vector3(0.0, 0.43, 0.0), light_steel)
		"cable_drum_trolley", "gate_hardware_trolley":
			_task_add_box(item, "TrolleyBed", Vector3(0.86, 0.12, 0.66), Vector3(0.0, 0.32, 0.0), steel)
			for side in [-1.0, 1.0]:
				var wheel := MeshInstance3D.new()
				wheel.name = "TrolleyWheel"
				var wheel_mesh := CylinderMesh.new()
				wheel_mesh.top_radius = 0.16
				wheel_mesh.bottom_radius = 0.16
				wheel_mesh.height = 0.07
				wheel.mesh = wheel_mesh
				wheel.rotation.z = PI * 0.5
				wheel.position = Vector3(side * 0.48, 0.19, 0.08)
				wheel.material_override = steel
				item.add_child(wheel)
				_task_cart_wheels.append(wheel)
			_task_add_cylinder(item, "CableDrumCore", 0.27, 0.52, Vector3(0.0, 0.62, 0.0), timber, Vector3(PI * 0.5, 0.0, 0.0))
			_task_add_cylinder(item, "CableDrumFlangeLeft", 0.34, 0.055, Vector3(-0.30, 0.62, 0.0), safety, Vector3(0.0, 0.0, PI * 0.5))
			_task_add_cylinder(item, "CableDrumFlangeRight", 0.34, 0.055, Vector3(0.30, 0.62, 0.0), safety, Vector3(0.0, 0.0, PI * 0.5))
			_task_add_cylinder(item, "TrolleyPullHandle", 0.025, 0.90, Vector3(-0.32, 0.82, -0.63), steel, Vector3(PI * 0.30, 0.0, 0.0))
		"timber_panel":
			_task_add_box(item, "TimberFitoutPanel", Vector3(0.10, 0.78, 0.58), Vector3.ZERO, timber)
			_task_add_box(item, "PanelEdgeTrim", Vector3(0.12, 0.06, 0.62), Vector3(0.0, -0.35, 0.0), safety)
		"plan_case", "inspection_case":
			_task_add_box(item, "DrawingCase", Vector3(0.42, 0.10, 0.28), Vector3.ZERO, timber)
			_task_add_box(item, "DrawingSheets", Vector3(0.34, 0.025, 0.22), Vector3(0.0, 0.065, 0.0), paper)
		_:
			_task_add_box(item, "ConstructionMaterial", Vector3(0.48, 0.26, 0.30), Vector3.ZERO, concrete)

	if is_instance_valid(_task_source_root):
		_task_source_root.add_child(item)
		item.position = Vector3(0.62, 0.78, 0.30) if not _task_is_cart else Vector3(0.62, 0.08, 0.25)
	else:
		add_child(item)
		item.position = Vector3(0.0, 0.72, 0.55)
	_task_item_node = item
	_task_pickup_position = item.global_position
	set_meta("worker_task_item_present", true)
	set_meta("worker_task_item_name", item.name)
	set_meta("worker_task_item_instance_id", item.get_instance_id())


func _begin_gate_approach() -> void:
	if _task_items_placed >= _task_max_materials:
		_action_state = "walking_to_gate"
	else:
		_action_state = "walking_to_materials"
	_at_workstation = false
	_measured_walk_speed = 0.0
	set_physics_process(true)


func _begin_material_pickup() -> void:
	if not is_instance_valid(_task_item_node):
		_begin_tool_work()
		return
	_action_state = "collecting_material"
	_at_workstation = false
	_patrol_timer = 0.76 + float(posmod(_worker_index * 5, 4)) * 0.08
	_measured_walk_speed = 0.0
	velocity = Vector3.ZERO
	_face_target(_task_pickup_position + Vector3.UP * 0.8, 1.0)
	_apply_material_reach_pose()
	set_physics_process(not is_on_floor())
	set_meta("worker_handling_material", true)
	set_meta("worker_last_material_action", "pickup")


func _attach_task_item_to_worker() -> void:
	if not is_instance_valid(_task_item_node):
		return
	if _task_is_cart:
		_task_item_node.reparent(self, true)
		_task_item_node.position = Vector3(0.0, 0.05, 0.50)
		_task_item_node.rotation = Vector3.ZERO
		_task_load_attached = true
		set_meta("worker_pull_cart_active", true)
	elif _task_is_two_hand_load:
		_task_item_node.reparent(self, true)
		_task_item_node.position = Vector3(0.0, 1.12, -0.58)
		_task_item_node.rotation = Vector3.ZERO
		_task_load_attached = true
		set_meta("worker_pull_cart_active", false)
		set_meta("worker_material_attached_to_both_hands", true)
		if is_instance_valid(_task_tool_node):
			_task_tool_node.reparent(self, true)
			_task_tool_node.position = Vector3(0.34, 0.86, 0.08)
			_task_tool_node.rotation = Vector3.ZERO
	else:
		_task_item_node.reparent(_left_hand_attachment, true)
		_task_item_node.position = Vector3(0.025, -0.045, -0.035)
		_task_item_node.rotation = Vector3.ZERO
		_task_load_attached = true
		set_meta("worker_pull_cart_active", false)
	set_meta("worker_carrying_material", true)
	set_meta("worker_material_attached_to_hand", not _task_is_cart)
	set_meta("worker_material_attached_to_trolley", _task_is_cart)


func _begin_material_carry() -> void:
	_attach_task_item_to_worker()
	_action_state = "carrying_material_to_site"
	_at_workstation = false
	_patrol_timer = 0.0
	_measured_walk_speed = 0.0
	set_physics_process(true)
	set_meta("worker_last_material_action", "carry_or_pull")


func _begin_material_placement() -> void:
	_action_state = "placing_material"
	_at_workstation = true
	_patrol_timer = 0.72
	_measured_walk_speed = 0.0
	velocity = Vector3.ZERO
	_face_target(_task_target_position, 1.0)
	_apply_material_place_pose()
	set_physics_process(not is_on_floor())
	set_meta("worker_last_material_action", "position")


func _finish_material_placement() -> void:
	if is_instance_valid(_task_item_node):
		var output_parent: Node3D = _task_output_root if is_instance_valid(_task_output_root) else (get_parent() as Node3D)
		if is_instance_valid(output_parent):
			_task_item_node.reparent(output_parent, true)
		_task_item_node.global_position = _task_target_position
		_task_item_node.global_rotation = global_rotation
		_task_item_node.set_meta("placed_by_worker", name)
		_task_item_node.set_meta("material_installed_at_work_target", true)
		_task_item_node = null
	_task_load_attached = false
	_task_cart_wheels.clear()
	_task_items_placed += 1
	set_meta("worker_task_item_present", false)
	if _task_items_placed < _task_max_materials:
		_spawn_task_material()
	set_meta("worker_carrying_material", false)
	set_meta("worker_material_attached_to_hand", false)
	set_meta("worker_material_attached_to_both_hands", false)
	set_meta("worker_material_attached_to_trolley", false)
	set_meta("worker_pull_cart_active", false)
	set_meta("worker_material_items_placed", _task_items_placed)
	set_meta("worker_last_material_action", "placed_at_work_target")
	_begin_tool_work()


func _begin_tool_work() -> void:
	if is_instance_valid(_task_tool_node) and _task_tool_node.get_parent() != _right_hand_attachment:
		_task_tool_node.reparent(_right_hand_attachment, true)
		_task_tool_node.position = Vector3(0.02, -0.035, -0.02)
		_task_tool_node.rotation = Vector3.ZERO
	_action_state = "tool_working"
	_at_workstation = true
	_patrol_timer = 1.45 + float(posmod(_worker_index * 3, 4)) * 0.18
	_task_animation_phase = 0.0
	_measured_walk_speed = 0.0
	velocity = Vector3.ZERO
	_face_target(_task_target_position, 1.0)
	_apply_tool_work_pose(0.0)
	set_physics_process(not is_on_floor())
	set_meta("worker_tool_action_count", int(get_meta("worker_tool_action_count", 0)) + 1)
	set_meta("worker_last_tool_action", _task_tool_kind)


func _begin_gate_inspection() -> void:
	_action_state = "standing_inspecting_gate"
	_at_workstation = true
	_patrol_timer = 0.48 + float(posmod(_worker_index * 5, 4)) * 0.10
	_measured_walk_speed = 0.0
	_face_target(_task_target_position, 1.0)
	_apply_work_ready_pose()
	set_physics_process(not is_on_floor())


func _begin_gate_return() -> void:
	_action_state = "walking_back_to_standby"
	_at_workstation = false
	_measured_walk_speed = 0.0
	set_physics_process(true)


func _begin_gate_standby() -> void:
	_action_state = "standing_looking_at_gate" if _task_mode == "gate" else "standing_at_worksite"
	_at_workstation = false
	_patrol_timer = 0.45 + float(posmod(_worker_index * 3, 4)) * 0.10
	_measured_walk_speed = 0.0
	_face_target(_gate_look_target, 1.0)
	_apply_work_ready_pose()
	set_physics_process(not is_on_floor())


func _process_gate_work_cycle(delta: float, pose_delta: float) -> void:
	match _action_state:
		"standing_looking_at_gate", "standing_at_worksite":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_gate_look_target, clampf(delta * 2.8, 0.0, 1.0))
			if pose_delta > 0.0 and not _advance_worker_animation(_get_idle_animation_for_worker(), pose_delta, 1.0):
				_apply_work_ready_pose()
			if _patrol_timer <= 0.0:
				_begin_gate_approach()
		"walking_to_materials", "walking_to_gate", "carrying_material_to_site", "walking_back_to_standby":
			var walk_clip := _get_walk_animation_for_worker()
			if _action_state == "carrying_material_to_site":
				if _task_is_cart and _worker_animation_clips.has("push_loop"):
					walk_clip = str(_worker_animation_clips["push_loop"])
				elif _worker_animation_clips.has("walk_carry_loop"):
					walk_clip = str(_worker_animation_clips["walk_carry_loop"])
			if _measured_walk_speed > 0.06:
				var speed_ratio := _get_locomotion_playback_speed(walk_clip, _measured_walk_speed)
				var native_walk_active := _advance_worker_animation(walk_clip, pose_delta, speed_ratio)
				if not native_walk_active and pose_delta > 0.0:
					_apply_procedural_walk_pose()
			else:
				_stop_walk_animation()
			if _action_state == "carrying_material_to_site":
				_animate_task_cart(delta)
				if pose_delta > 0.0 and not _worker_animation_clips.has("walk_carry_loop") and not _worker_animation_clips.has("push_loop"):
					_apply_material_carry_pose()
		"collecting_material":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_task_pickup_position + Vector3.UP * 0.8, clampf(delta * 3.0, 0.0, 1.0))
			if pose_delta > 0.0 and not _advance_worker_animation(str(_worker_animation_clips.get("crouch_idle_loop", "")), pose_delta, 1.0):
				_apply_material_reach_pose()
			if _patrol_timer <= 0.0:
				_begin_material_carry()
		"placing_material":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_task_target_position, clampf(delta * 3.0, 0.0, 1.0))
			if pose_delta > 0.0 and not _advance_worker_animation(str(_worker_animation_clips.get("interact", "")), pose_delta, 1.0):
				_apply_material_place_pose()
			if _patrol_timer <= 0.0:
				_finish_material_placement()
		"tool_working":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_task_animation_phase += delta * 7.2
			_face_target(_task_target_position, clampf(delta * 2.6, 0.0, 1.0))
			if pose_delta > 0.0 and not _advance_worker_animation(str(_worker_animation_clips.get("fixing_kneeling", "")), pose_delta, 1.0):
				_apply_tool_work_pose(_task_animation_phase)
			_animate_task_tool(delta)
			if _patrol_timer <= 0.0:
				_begin_gate_inspection()
		"standing_inspecting_gate":
			_patrol_timer = maxf(_patrol_timer - delta, 0.0)
			_face_target(_task_target_position, clampf(delta * 2.8, 0.0, 1.0))
			if pose_delta > 0.0 and not _advance_worker_animation(str(_worker_animation_clips.get("interact", "")), pose_delta, 1.0):
				_apply_work_ready_pose()
			if _patrol_timer <= 0.0:
				if _task_items_placed >= _task_max_materials:
					_begin_tool_work()
				else:
					_begin_gate_return()


func _gate_work_physics_process(delta: float) -> void:
	var target := _gate_standby_position
	match _action_state:
		"walking_to_materials":
			target = _task_pickup_position
		"walking_to_gate":
			target = _gate_work_position
		"carrying_material_to_site":
			target = _gate_work_position
		"walking_back_to_standby":
			target = _gate_standby_position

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
		match _action_state:
			"walking_to_materials":
				_begin_material_pickup()
			"walking_to_gate":
				_begin_tool_work()
			"carrying_material_to_site":
				_begin_material_placement()
			"walking_back_to_standby":
				_begin_gate_standby()
		return

	var direction := to_target / maxf(remaining_distance, 0.001)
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


func _apply_work_ready_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.13)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.15)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, 0.12)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, 0.10)
	_apply_bone_rotation("neck", Vector3.RIGHT, sin(_patrol_timer * 1.1 + float(_worker_index)) * 0.025)
	set_meta("gate_worker_pose", "upright_ready_or_inspecting")


func _apply_material_reach_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.78)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.52)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, -0.58)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, -0.40)
	set_meta("gate_worker_pose", "standing_reaching_for_material")


func _apply_material_carry_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	if _task_is_cart:
		_apply_bone_rotation("upperarm_left", Vector3.RIGHT, 0.46)
		_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, -0.28)
		_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.42)
		_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, -0.40)
		set_meta("gate_worker_pose", "upright_pulling_wheeled_material_trolley")
		return
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.66)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.46)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, -0.78)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, -0.42)
	set_meta("gate_worker_pose", "upright_carrying_material_with_both_hands" if _task_is_two_hand_load else "upright_carrying_material")


func _apply_material_place_pose() -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.70)
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.64)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, -0.72)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, -0.62)
	set_meta("gate_worker_pose", "standing_positioning_material")


func _apply_tool_work_pose(phase: float) -> void:
	if not is_instance_valid(_skeleton):
		return
	_skeleton.reset_bone_poses()
	var swing := sin(phase) * 0.48
	var reach := 0.0
	if _task_tool_kind in ["club_hammer", "brick_hammer"]:
		reach = 0.18 + maxf(0.0, cos(phase)) * 0.26
	elif _task_tool_kind in ["impact_driver", "cable_tool"]:
		reach = 0.32 + sin(phase * 0.5) * 0.04
	elif _task_tool_kind == "masonry_trowel":
		reach = 0.22 + absf(swing) * 0.12
	else:
		reach = 0.12
	_apply_bone_rotation("upperarm_right", Vector3.RIGHT, -0.66 - reach + swing * 0.32)
	_apply_bone_rotation("lowerarm_right", Vector3.RIGHT, -0.72 + swing * 0.62)
	_apply_bone_rotation("upperarm_left", Vector3.RIGHT, -0.36)
	_apply_bone_rotation("lowerarm_left", Vector3.RIGHT, -0.48)
	set_meta("gate_worker_pose", "upright_using_physical_tool")


func _animate_task_tool(delta: float) -> void:
	if not is_instance_valid(_task_tool_node):
		return
	var pulse := sin(_task_animation_phase)
	if _task_tool_kind in ["club_hammer", "brick_hammer"]:
		_task_tool_node.rotation.z = pulse * 0.38
	elif _task_tool_kind in ["impact_driver", "cable_tool"]:
		_task_tool_node.rotation.x = sin(_task_animation_phase * 1.7) * 0.10
		_task_tool_node.rotate_object_local(Vector3.FORWARD, delta * 8.0)
	elif _task_tool_kind == "masonry_trowel":
		_task_tool_node.rotation.x = pulse * 0.18
	elif _task_tool_kind in ["spanner", "tie_tool"]:
		_task_tool_node.rotation.y = pulse * 0.34
	else:
		_task_tool_node.rotation.z = pulse * 0.06


func _animate_task_cart(delta: float) -> void:
	if not _task_is_cart or not _task_load_attached:
		return
	for wheel in _task_cart_wheels:
		if is_instance_valid(wheel):
			wheel.rotate_object_local(Vector3.RIGHT, delta * maxf(_measured_walk_speed, 0.25) * 2.8)


func _task_material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _task_add_box(parent: Node3D, node_name: String, size: Vector3, local_position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = local_position
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	return mesh_instance


func _task_add_cylinder(
	parent: Node3D,
	node_name: String,
	radius: float,
	height: float,
	local_position: Vector3,
	material: Material,
	local_rotation: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = local_position
	mesh_instance.rotation = local_rotation
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	return mesh_instance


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
		var partner_id := _social_partner_instance_id
		_social_partner_instance_id = 0
		_social_phase = ""
		if partner_id != 0:
			var partner := instance_from_id(partner_id) as CharacterBody3D
			if is_instance_valid(partner):
				partner.call("_finish_worker_discussion", false)
		set_physics_process(false)
		_measured_walk_speed = 0.0
		if is_instance_valid(_animation_system):
			_animation_system.stop()
		else:
			if is_instance_valid(_animation_player):
				_animation_player.stop()
		_active_animation_name = ""
		return

	# Re-enable the visual state machine immediately after a scene/clock pause.
	# This prevents workers from remaining frozen until a full LOD interval passes.
	_worker_update_accumulator = maxf(_worker_update_accumulator, _pose_update_interval)
	var gate_is_moving := _gate_work_mode and _action_state in [
		"walking_to_materials",
		"walking_to_gate",
		"carrying_material_to_site",
		"walking_back_to_standby"
	]
	var needs_physics := gate_is_moving or _patrol_state == "walking" or not is_on_floor()
	set_physics_process(needs_physics)
	if not _gate_work_mode:
		if _social_phase == "approaching":
			_play_worker_animation(_get_walk_animation_for_worker(), _get_locomotion_playback_speed(_get_walk_animation_for_worker(), _patrol_speed))
		elif _social_phase in ["waiting", "talking"]:
			var social_clip := _get_talking_animation_for_worker() if _social_phase == "talking" else _get_idle_animation_for_worker()
			_play_worker_animation(social_clip, 1.0)
		elif _patrol_state == "walking":
			_play_worker_animation(_get_walk_animation_for_worker(), _get_locomotion_playback_speed(_get_walk_animation_for_worker(), _patrol_speed))
		elif _patrol_state == "observing_fence":
			_play_worker_animation(_get_inspection_animation_for_worker() if _inspection_animation_started else _get_idle_animation_for_worker(), 1.0)


func get_action_state() -> String:
	return _action_state


func is_carrying_load() -> bool:
	return _task_load_attached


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


func _configure_station_roaming() -> void:
	if _patrol_waypoints.is_empty():
		return
	var current_waypoint: Dictionary = _patrol_waypoints[_patrol_waypoint_index]
	var current_position: Vector3 = current_waypoint.get("position", _patrol_target_position)
	_construction_roam_center = current_position
	_construction_roam_center.y = global_position.y
	_roam_inspection_target = _patrol_fence_target
	_roam_safe_outward = _patrol_outward

	var tangent := Vector3.ZERO
	if _patrol_waypoints.size() > 1:
		var next_index := wrapi(_patrol_waypoint_index + 1, 0, _patrol_waypoints.size())
		var next_waypoint: Dictionary = _patrol_waypoints[next_index]
		var next_position: Vector3 = next_waypoint.get("position", _patrol_target_position)
		tangent = next_position - current_position
	tangent.y = 0.0
	if tangent.length_squared() <= 0.001:
		tangent = -global_basis.z
	_construction_roam_forward_axis = tangent.normalized()

	var safe_outward := _roam_safe_outward
	safe_outward.y = 0.0
	safe_outward -= _construction_roam_forward_axis * safe_outward.dot(_construction_roam_forward_axis)
	if safe_outward.length_squared() <= 0.001:
		safe_outward = Vector3.UP.cross(_construction_roam_forward_axis)
	_construction_roam_side_axis = safe_outward.normalized()
	_construction_roam_half_width = 0.80
	_construction_roam_half_depth = 5.60
	_construction_roam_rng.randomize()
	_station_roam_mode = true
	_patrol_fence_target = _roam_inspection_target
	_patrol_outward = _roam_safe_outward


func _get_observation_duration() -> float:
	if _construction_roam_mode or _station_roam_mode:
		return _construction_roam_rng.randf_range(1.8, 5.2)
	# Every stop has a slightly different inspection dwell, independent of
	# other workers, so the crew never moves like one synchronized loop.
	return _patrol_rng.randf_range(3.0, 6.4)


func _get_next_local_roam_target() -> Vector3:
	var current_offset := global_position - _construction_roam_center
	current_offset.y = 0.0
	for attempt in range(14):
		var side_offset := _construction_roam_rng.randf_range(-_construction_roam_half_width, _construction_roam_half_width)
		var forward_offset := _construction_roam_rng.randf_range(-_construction_roam_half_depth, _construction_roam_half_depth)
		var candidate := _construction_roam_center + _construction_roam_side_axis * side_offset + _construction_roam_forward_axis * forward_offset
		candidate.y = global_position.y
		if global_position.distance_to(candidate) >= 0.72:
			return candidate

	var side_sign := -1.0 if current_offset.dot(_construction_roam_side_axis) > 0.0 else 1.0
	var forward_sign := -1.0 if current_offset.dot(_construction_roam_forward_axis) > 0.0 else 1.0
	var fallback := _construction_roam_center
	fallback += _construction_roam_side_axis * side_sign * _construction_roam_half_width * 0.92
	fallback += _construction_roam_forward_axis * forward_sign * _construction_roam_half_depth * 0.92
	fallback.y = global_position.y
	return fallback


func _begin_fence_observation(extra_delay: float = 0.0) -> void:
	_patrol_state = "observing_fence"
	_action_state = "standing" if _construction_roam_mode else "observing_fence"
	_at_workstation = true
	_measured_walk_speed = 0.0
	_inspection_animation_started = false
	_patrol_timer = _get_observation_duration() + maxf(extra_delay, 0.0)
	set_meta("patrol_look_duration_seconds", _patrol_timer)
	_face_target(_patrol_fence_target, 1.0)
	var inspection_clip := _get_inspection_animation_for_worker()
	if not inspection_clip.is_empty():
		_inspection_animation_started = true
		_play_worker_animation(inspection_clip, 1.0)
	else:
		var idle_clip := _get_idle_animation_for_worker()
		if not idle_clip.is_empty():
			_play_worker_animation(idle_clip, 1.0)
		else:
			_active_animation_name = ""
			_apply_patrol_idle_pose()
	set_physics_process(not is_on_floor())


func _start_next_patrol_leg() -> void:
	if _construction_roam_mode or _station_roam_mode:
		_patrol_target_position = _get_next_local_roam_target()
		_patrol_fence_target = _roam_inspection_target
		_patrol_outward = _roam_safe_outward
		_has_cached_movement_target = false
		_avoidance_refresh_timer = 0.0
		_patrol_state = "walking"
		_action_state = "walking"
		_at_workstation = false
		_measured_walk_speed = 0.0
		_play_worker_animation(_get_walk_animation_for_worker(), _get_locomotion_playback_speed(_get_walk_animation_for_worker(), _patrol_speed))
		set_physics_process(true)
		return

	# All assigned patrols now use a bounded local work zone. Do not fall
	# back to the old full-perimeter loop if a route is temporarily unavailable.
	_begin_fence_observation()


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

	var peer_values := get_tree().get_nodes_in_group("campus_fence_workers")
	peer_values.append_array(get_tree().get_nodes_in_group("campus_gate_workers"))
	for peer_value in peer_values:
		var peer := peer_value as CharacterBody3D
		if not is_instance_valid(peer) or peer == self:
			continue
		var separation := peer.global_position - global_position
		separation.y = 0.0
		var distance := separation.length()
		if peer.get_instance_id() == _social_partner_instance_id:
			continue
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
		if _action_state in ["walking_to_materials", "walking_to_gate", "carrying_material_to_site", "walking_back_to_standby"]:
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
	# Recalculate group and machine avoidance several times per second while
	# retaining continuous CharacterBody3D movement and collision resolution.
	_avoidance_refresh_timer -= delta
	if not _has_cached_movement_target or _avoidance_refresh_timer <= 0.0:
		_cached_movement_target = _get_dynamic_avoidance_target(preferred_direction)
		_cached_movement_target = clamp_to_construction_site(_cached_movement_target)
		_has_cached_movement_target = true
		_avoidance_refresh_timer = AVOIDANCE_REFRESH_INTERVAL
	var movement_target := _cached_movement_target
	var to_target := movement_target - global_position
	to_target.y = 0.0
	var remaining_distance := to_target.length()
	if not _avoidance_active and route_distance <= PATROL_ARRIVAL_DISTANCE:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = -0.05
			move_and_slide()
		if _social_phase == "approaching":
			_arrive_for_worker_discussion()
		else:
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
	if _construction_roam_mode and _construction_site_bounds_enabled:
		global_position = clamp_to_construction_site(global_position)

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

	_refresh_pose_update_budget(delta)

	# Machine safety is deliberately independent from visual LOD. It stays
	# responsive even when a worker is too far away for detailed animation.
	_worker_safety_accumulator += delta
	if _worker_safety_accumulator >= AVOIDANCE_REFRESH_INTERVAL:
		_worker_safety_accumulator = fposmod(_worker_safety_accumulator, AVOIDANCE_REFRESH_INTERVAL)
		if _patrol_state == "observing_fence" and _get_machine_yield_offset(_get_safe_avoidance_side()) > 0.01:
			_patrol_state = "walking"
			_action_state = "walking"
			_at_workstation = false
			_patrol_timer = 0.0
			set_physics_process(true)

	_worker_update_accumulator += delta
	if _worker_update_accumulator < _pose_update_interval:
		return

	# Run the whole visual/task state machine at the current distance budget.
	# Accumulated time preserves task durations and production state transitions.
	var update_delta := _worker_update_accumulator
	_worker_update_accumulator = 0.0
	# Keep visible distant workers alive at a lightweight 2 Hz pose budget.
	var pose_delta := update_delta
	_social_cooldown = maxf(_social_cooldown - update_delta, 0.0)

	if _gate_work_mode:
		_process_gate_work_cycle(update_delta, pose_delta)
		return

	if _social_phase == "approaching":
		_social_approach_timeout = maxf(_social_approach_timeout - update_delta, 0.0)
		if _social_approach_timeout <= 0.0:
			_finish_worker_discussion(true)
			return
	elif _social_phase == "waiting":
		var waiting_partner := instance_from_id(_social_partner_instance_id) as CharacterBody3D
		if not is_instance_valid(waiting_partner):
			_finish_worker_discussion(false)
			return
		var partner_phase := str(waiting_partner.get("_social_phase"))
		if partner_phase in ["waiting", "talking"]:
			_start_worker_discussion()
		if _social_phase == "waiting" and pose_delta > 0.0:
			_face_target(waiting_partner.global_position + Vector3.UP * 1.05, clampf(update_delta * 3.0, 0.0, 1.0))
			if not _advance_worker_animation(_get_idle_animation_for_worker(), pose_delta, 1.0):
				_apply_patrol_idle_pose()
		return
	elif _social_phase == "talking":
		var talking_partner := instance_from_id(_social_partner_instance_id) as CharacterBody3D
		if not is_instance_valid(talking_partner):
			_finish_worker_discussion(false)
			return
		_social_timer = maxf(_social_timer - update_delta, 0.0)
		_face_target(talking_partner.global_position + Vector3.UP * 1.05, clampf(update_delta * 3.0, 0.0, 1.0))
		if pose_delta > 0.0:
			_advance_worker_animation(_get_talking_animation_for_worker(), pose_delta, 1.0)
		if _social_timer <= 0.0:
			_finish_worker_discussion(true)
		return

	if _patrol_state == "observing_fence":
		_patrol_timer = maxf(_patrol_timer - update_delta, 0.0)
		_face_target(_patrol_fence_target, clampf(update_delta * 3.5, 0.0, 1.0))
		if _inspection_animation_started:
			if not is_instance_valid(_animation_player) or not _animation_player.is_playing():
				_inspection_animation_started = false
				_play_worker_animation(_get_idle_animation_for_worker(), 1.0)
			elif pose_delta > 0.0:
				_advance_worker_animation(_get_inspection_animation_for_worker(), pose_delta, 1.0)
		elif pose_delta > 0.0:
			if not _advance_worker_animation(_get_idle_animation_for_worker(), pose_delta, 1.0):
				_apply_patrol_idle_pose()
		if _patrol_timer <= 0.0:
			if not _try_start_worker_discussion():
				_start_next_patrol_leg()
		return

	if _patrol_state == "walking":
		if _measured_walk_speed > 0.06:
			var walk_clip := _get_walk_animation_for_worker()
			var speed_ratio := _get_locomotion_playback_speed(walk_clip, _measured_walk_speed)
			if not _advance_worker_animation(walk_clip, pose_delta, speed_ratio) and pose_delta > 0.0:
				_apply_procedural_walk_pose()
		else:
			_stop_walk_animation()
		return


func _try_start_worker_discussion() -> bool:
	if _social_partner_instance_id != 0 or _social_cooldown > 0.0 or get_tree() == null:
		return false
	if _patrol_rng.randf() > 0.28:
		return false

	var nearest_peer: CharacterBody3D = null
	var nearest_distance := SOCIAL_DISCUSSION_SEARCH_DISTANCE
	var peer_values := get_tree().get_nodes_in_group("campus_fence_workers")
	peer_values.append_array(get_tree().get_nodes_in_group("campus_gate_workers"))
	for peer_value in peer_values:
		if not peer_value is CharacterBody3D:
			continue
		var peer := peer_value as CharacterBody3D
		if not is_instance_valid(peer) or peer == self or not bool(peer.get("_work_enabled")):
			continue
		if str(peer.get("_patrol_state")) != "observing_fence" or int(peer.get("_social_partner_instance_id")) != 0:
			continue
		if float(peer.get("_social_cooldown")) > 0.0:
			continue
		var separation := peer.global_position - global_position
		separation.y = 0.0
		var distance := separation.length()
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_peer = peer

	if not is_instance_valid(nearest_peer):
		return false

	var direction := nearest_peer.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() <= 0.001:
		direction = -global_basis.z
	direction = direction.normalized()
	var side := Vector3(-direction.z, 0.0, direction.x)
	var meeting_center := (global_position + nearest_peer.global_position) * 0.5
	meeting_center.y = global_position.y
	var own_meeting_point := meeting_center - side * 0.78
	var peer_meeting_point := meeting_center + side * 0.78
	var duration := _patrol_rng.randf_range(SOCIAL_DISCUSSION_MIN_DURATION, SOCIAL_DISCUSSION_MAX_DURATION)

	if not bool(nearest_peer.call("_begin_worker_discussion", self, peer_meeting_point, duration)):
		return false
	if not _begin_worker_discussion(nearest_peer, own_meeting_point, duration):
		nearest_peer.call("_finish_worker_discussion", false)
		return false

	set_meta("worker_last_social_partner", nearest_peer.name)
	set_meta("worker_social_state", "walking_to_colleague")
	return true


func _begin_worker_discussion(peer: CharacterBody3D, target_position: Vector3, duration: float) -> bool:
	if not is_instance_valid(peer) or _social_partner_instance_id != 0 or not _work_enabled:
		return false
	_social_partner_instance_id = peer.get_instance_id()
	_social_phase = "approaching"
	_social_timer = maxf(duration, 2.0)
	_social_approach_timeout = SOCIAL_DISCUSSION_APPROACH_TIMEOUT
	_patrol_target_position = target_position
	_patrol_fence_target = peer.global_position + Vector3.UP * 1.05
	_patrol_outward = Vector3.ZERO
	_has_cached_movement_target = false
	_avoidance_refresh_timer = 0.0
	_patrol_state = "walking"
	_action_state = "walking_to_discussion"
	_at_workstation = false
	_measured_walk_speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	set_meta("worker_social_partner_id", _social_partner_instance_id)
	set_meta("worker_social_state", "walking_to_colleague")
	set_physics_process(true)
	_play_worker_animation(_get_walk_animation_for_worker(), _get_locomotion_playback_speed(_get_walk_animation_for_worker(), _patrol_speed))
	return true


func _arrive_for_worker_discussion() -> void:
	velocity = Vector3.ZERO
	_measured_walk_speed = 0.0
	_social_phase = "waiting"
	_patrol_state = "socializing"
	_action_state = "waiting_for_discussion_partner"
	_at_workstation = true
	set_meta("worker_social_state", "waiting_for_colleague")
	_face_target(_patrol_fence_target, 1.0)
	_play_worker_animation(_get_idle_animation_for_worker(), 1.0)
	set_physics_process(not is_on_floor())


func _start_worker_discussion() -> void:
	if _social_phase not in ["waiting", "talking"]:
		return
	var peer := instance_from_id(_social_partner_instance_id) as CharacterBody3D
	if not is_instance_valid(peer):
		_finish_worker_discussion(false)
		return
	_social_phase = "talking"
	_patrol_state = "socializing"
	_action_state = "discussing"
	_social_approach_timeout = 0.0
	set_meta("worker_social_state", "discussing_with_colleague")
	_face_target(peer.global_position + Vector3.UP * 1.05, 1.0)
	_play_worker_animation(_get_talking_animation_for_worker(), 1.0)
	set_physics_process(not is_on_floor())


func _finish_worker_discussion(notify_partner: bool = true) -> void:
	var previous_partner_id := _social_partner_instance_id
	_social_partner_instance_id = 0
	_social_phase = ""
	_social_timer = 0.0
	_social_approach_timeout = 0.0
	_social_cooldown = _patrol_rng.randf_range(SOCIAL_DISCUSSION_COOLDOWN_MIN, SOCIAL_DISCUSSION_COOLDOWN_MAX)
	set_meta("worker_social_partner_id", 0)
	set_meta("worker_social_state", "cooldown")
	if notify_partner and previous_partner_id != 0:
		var previous_partner := instance_from_id(previous_partner_id) as CharacterBody3D
		if is_instance_valid(previous_partner):
			previous_partner.call("_finish_worker_discussion", false)
	if _work_enabled:
		_patrol_fence_target = _roam_inspection_target
		_patrol_outward = _roam_safe_outward
		_begin_fence_observation(_patrol_rng.randf_range(0.35, 1.1))


func _stop_walk_animation() -> void:
	# Stop locomotion by blending into standing, never by snapping to the rest pose.
	var idle_clip := _get_idle_animation_for_worker()
	if not idle_clip.is_empty():
		_play_worker_animation(idle_clip, 1.0)
	elif is_instance_valid(_skeleton):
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
			if bone_name.contains("hand") or bone_name.contains("wrist"):
				_bone_indices["hand_" + side] = bone_index
			elif _is_upper_arm_bone(bone_name):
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
	_animation_system = WorkerAnimationSystemScript.new()
	_animation_system.bind(_animation_player)
	_walk_animation_name = ""
	_idle_animation_name = ""
	_active_animation_name = ""
	_worker_animation_clips.clear()
	if not is_instance_valid(_animation_player):
		return

	_animation_player.active = true
	_animation_player.process_mode = Node.PROCESS_MODE_INHERIT
	_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for animation_name in _animation_player.get_animation_list():
		var short_name := str(animation_name)
		var separator_index := short_name.rfind("/")
		if separator_index >= 0:
			short_name = short_name.substr(separator_index + 1)
		short_name = short_name.to_lower()
		# Godot's GLB importer strips "_loop" from several animation names.
		# Restore the canonical keys used by worker state selection so the
		# runtime can address all native looping clips consistently.
		if short_name in [
			"crouch_idle", "driving", "idle", "idle_talking", "push",
			"sitting_idle", "sitting_talking", "walk", "walk_carry", "walk_formal"
		]:
			short_name += "_loop"
		if short_name in ["rest", "reset"]:
			continue
		var animation := _animation_player.get_animation(animation_name)
		if animation == null or animation.length <= 0.0:
			continue
		_worker_animation_clips[short_name] = str(animation_name)
		if short_name.ends_with("_loop"):
			# Locomotion must remain a seamless in-place gait. A non-looping
			# imported "walk" clip restarts at its first frame and looks like
			# the worker is snapping back on every stride.
			animation.loop_mode = Animation.LOOP_LINEAR

	_walk_animation_name = str(_worker_animation_clips.get("walk_loop", _worker_animation_clips.get("walk_formal_loop", _worker_animation_clips.get("walk", ""))))
	_idle_animation_name = str(_worker_animation_clips.get("idle_loop", _worker_animation_clips.get("idle", "")))
	var catalog_names := PackedStringArray()
	for clip_name in _worker_animation_clips.keys():
		catalog_names.append(str(clip_name))
	catalog_names.sort()
	set_meta("worker_animation_catalog", ",".join(catalog_names))
	set_meta("worker_animation_catalog_count", _worker_animation_clips.size())
	set_meta("worker_native_animation_library_ready", _worker_animation_clips.size() >= 20)
	set_meta("worker_walk_animation", _walk_animation_name)
	set_meta("worker_idle_animation", _idle_animation_name)
	set_meta("worker_animation_process_mode", "manual_advance_with_crossfade")
	set_meta("worker_root_motion_policy", "in_place_physics_driven_locomotion")
	set_meta("worker_root_motion_normalized_clip_count", int(_worker_model.get_meta("worker_root_motion_normalized_clip_count", 0)))
	set_meta("worker_root_motion_track_count", int(_worker_model.get_meta("worker_root_motion_track_count", 0)))
	set_meta("worker_walk_clip_required_for_full_body_gait", not _walk_animation_name.is_empty())
	set_meta("worker_locomotion_clip_looping", true)
	set_meta("worker_inspection_clip", _get_inspection_animation_for_worker())
	set_meta("worker_discussion_clip", _get_talking_animation_for_worker())


func _refresh_pose_update_budget(delta: float) -> void:
	_pose_budget_refresh -= delta
	if _pose_budget_refresh > 0.0:
		return
	# Stagger refreshes so the crew does not all reclassify on one frame.
	_pose_budget_refresh = 0.42 + float(_worker_index % 5) * 0.035
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d() if viewport != null else null
	if not is_instance_valid(camera):
		_apply_distance_lod(0.0)
	else:
		_apply_distance_lod(camera.global_position.distance_to(global_position))


func _apply_distance_lod(distance: float) -> void:
	if distance <= NEAR_ANIMATION_DISTANCE:
		_worker_lod_tier = "near"
		_pose_update_interval = NEAR_POSE_INTERVAL
	elif distance <= MID_ANIMATION_DISTANCE:
		_worker_lod_tier = "mid"
		_pose_update_interval = MID_POSE_INTERVAL
	elif distance <= FAR_ANIMATION_DISTANCE:
		_worker_lod_tier = "far"
		_pose_update_interval = FAR_POSE_INTERVAL
	else:
		_worker_lod_tier = "distant"
		_pose_update_interval = DISTANT_POSE_INTERVAL

	# Distance changes sampling only. The renderer handles frustum culling;
	# this actor never hides or stops a worker because of camera distance.
	set_meta("worker_lod_tier", _worker_lod_tier)
	set_meta("worker_animation_step_hz", roundi(1.0 / _pose_update_interval))
	set_meta("worker_process_step_hz", roundi(1.0 / _pose_update_interval))
	set_meta("worker_rig_visible", is_instance_valid(_visual_root) and _visual_root.visible)
	set_meta("worker_visibility_culling_enabled", false)


func _get_locomotion_playback_speed(animation_name: String, actual_speed: float) -> float:
	if not is_instance_valid(_animation_player) or animation_name.is_empty() or not _animation_player.has_animation(animation_name):
		return 1.0
	var animation := _animation_player.get_animation(animation_name)
	if animation == null:
		return 1.0
	var native_speed := float(animation.get_meta("worker_native_root_motion_speed", PATROL_REFERENCE_SPEED))
	native_speed *= float(_profile.get("width_scale", 1.0))
	return clampf(actual_speed / maxf(native_speed, 0.05), 0.65, 2.40)


func _get_idle_animation_for_worker() -> String:
	return _idle_animation_name


func _get_inspection_animation_for_worker() -> String:
	return str(_worker_animation_clips.get("interact", _idle_animation_name))


func _get_talking_animation_for_worker() -> String:
	return str(_worker_animation_clips.get("idle_talking_loop", _worker_animation_clips.get("sitting_talking_loop", _idle_animation_name)))


func _get_walk_animation_for_worker() -> String:
	if _walk_animation_name.is_empty():
		return ""
	if _worker_index % 4 == 0 and _worker_animation_clips.has("walk_formal_loop"):
		return str(_worker_animation_clips["walk_formal_loop"])
	return _walk_animation_name


func _advance_worker_animation(animation_name: String, pose_delta: float, playback_speed: float = 1.0) -> bool:
	if not is_instance_valid(_animation_player) or animation_name.is_empty() or not _animation_player.has_animation(animation_name):
		return false
	if is_instance_valid(_visual_root) and not _visual_root.visible:
		return true
	if not _play_worker_animation(animation_name, playback_speed):
		return false
	if pose_delta > 0.0:
		_animation_system.advance(pose_delta)
	set_meta("worker_active_animation", animation_name)
	set_meta("worker_animation_play_count", int(get_meta("worker_animation_play_count", 0)) + 1)
	set_meta("worker_animation_transition_count", _animation_system.get_transition_count())
	set_meta("worker_last_animation_blend_seconds", _animation_system.get_last_blend_seconds())
	return true


func _play_worker_animation(animation_name: String, playback_speed: float) -> bool:
	if not is_instance_valid(_animation_player) or animation_name.is_empty() or not _animation_player.has_animation(animation_name):
		return false
	if not is_instance_valid(_animation_system):
		_animation_system = WorkerAnimationSystemScript.new()
		_animation_system.bind(_animation_player)
	var played := bool(_animation_system.play_clip(animation_name, playback_speed))
	if played:
		_active_animation_name = animation_name
		set_meta("worker_active_animation", animation_name)
		set_meta("worker_animation_transition_count", _animation_system.get_transition_count())
		set_meta("worker_last_animation_blend_seconds", _animation_system.get_last_blend_seconds())
	return played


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
		geometry.visibility_range_end = 0.0
	for child in node.get_children():
		_apply_mobile_crowd_render_budget(child)