extends Node
## Project-owned full-body human motion library.
## Imported GLB clips are never sampled or played. Poses are composed from the
## humanoid rest pose and the actor's measured physical state.

const ENGINE_VERSION := "procedural_human_motion_6_global_pose_foot_ik"
const STRIDE_LENGTH_METRES := 0.48
const WALK_STANCE_RATIO := 0.52
const SWING_FOOT_LIFT_METRES := 0.14
const REFERENCE_WALK_SPEED := 1.08
const NEAR_STEP := 1.0 / 30.0
const FACTORY_STEP := 1.0 / 60.0
const MID_STEP := 1.0 / 20.0
const FAR_STEP := 1.0 / 12.0
const DISTANT_STEP := 1.0 / 6.0

const IDLE_ACTIONS := [
	"look_left", "look_right", "glance_down", "look_up", "look_far_distance",
	"small_nod", "shoulder_roll", "weight_shift", "ankle_shift", "foot_adjust",
	"hand_gesture_left", "hand_gesture_right", "adjust_glove", "adjust_sleeve",
	"check_wrist", "scratch_head", "brush_shoulder", "inspect_ground",
	"look_over_shoulder", "bend_to_inspect", "crouch_inspect", "squat_inspect",
	"stretch_back", "brief_stretch", "hands_on_hips", "fold_arms", "relax_arms",
	"point_outward", "turn_body", "reach_down", "look_at_colleague",
	"reset_posture", "look_around"
]
const TALK_ACTIONS := [
	"talk_gesture_left", "talk_gesture_right", "talk_nod", "talk_explain",
	"talk_shrug", "talk_point", "talk_open_hand", "talk_lean_in"
]
const WORK_ACTIONS := [
	"work_measure", "work_clipboard", "work_point", "work_hammer",
	"work_driver", "work_trowel", "work_place", "work_lift",
	"work_carry_hold", "work_reach", "work_inspect", "work_brace",
	"work_finish", "work_survey"
]
const LOCOMOTION_ACTIONS := ["walking", "carrying_walk"]
const REQUIRED_WALK_BONES := [
	"hips", "spine", "spine_mid", "chest", "neck", "head",
	"thigh_left", "thigh_right", "calf_left", "calf_right",
	"foot_left", "foot_right", "toe_left", "toe_right",
	"shoulder_left", "shoulder_right",
	"upperarm_left", "upperarm_right", "lowerarm_left", "lowerarm_right",
	"hand_left", "hand_right"
]

var _skeleton: Skeleton3D
var _actor: CharacterBody3D
var _rng := RandomNumberGenerator.new()
var _worker_index := 0
var _bones: Dictionary = {}
var _rest_rotations: Dictionary = {}
var _rest_positions: Dictionary = {}
var _step := NEAR_STEP
var _accumulator := 0.0
var _life_time := 0.0
var _action_time := 0.0
var _action_duration := 1.6
var _action_name := ""
var _action_strength := 1.0
var _walking_phase := 0.0
var _talk_phase := 0.0
var _motion_direction := 1.0
var _recent_actions: Array[String] = []
var _requested_action_name := ""
var _requested_action_duration := 1.5
var _motion_update_count := 0
var _action_count := 0
var _was_walking := false
var _was_talking := false
var _leg_ik_lengths: Dictionary = {}
var _foot_anchors_world: Dictionary = {}
var _foot_anchor_height_offsets: Dictionary = {}
var _foot_lateral_offsets: Dictionary = {}
var _last_foot_stance: Dictionary = {"left": false, "right": false}
var _was_locomoting := false
var _foot_ik_ready := false
var _foot_plant_update_count := 0


func bind(skeleton: Skeleton3D, worker_index: int) -> void:
	_skeleton = skeleton
	_actor = get_parent() as CharacterBody3D
	_worker_index = worker_index
	set_physics_process_priority(251)
	_rng.seed = int(hash("%s:%s:%s" % [
		str(Time.get_ticks_usec()),
		str(get_instance_id()),
		str(worker_index)
	]))
	if is_instance_valid(_skeleton):
		_skeleton.reset_bone_poses()
		_cache_bones()
		_cache_leg_ik()
		_cache_foot_anchor_height_offsets()
	set_process(false)
	set_physics_process(is_instance_valid(_skeleton) and is_instance_valid(_actor))
	var missing_walk_bones := PackedStringArray()
	for required_bone in REQUIRED_WALK_BONES:
		if not _bones.has(str(required_bone)):
			missing_walk_bones.append(str(required_bone))
	set_meta("motion_layer_required_locomotion_bones_available", missing_walk_bones.is_empty())
	set_meta("motion_layer_missing_locomotion_bones", missing_walk_bones)
	set_meta("motion_layer_bone_count", _bones.size())
	set_meta("motion_layer_individual_seed", _rng.seed)
	set_meta("motion_layer_action_catalog_size", get_action_catalog().size())
	set_meta("motion_layer_engine_version", ENGINE_VERSION)
	set_meta("motion_layer_enabled", is_physics_processing())
	set_meta("motion_layer_update_mode", "physics_process_after_actor_movement")
	set_meta("motion_layer_foot_ik_ready", _foot_ik_ready)
	set_meta("motion_layer_foot_ik_enabled", _foot_ik_ready)
	set_meta("motion_layer_foot_contact_solver", "world_space_stance_anchors_two_bone_ik")
	set_meta("motion_layer_pose_owner", "procedural_full_body_rest_pose_composition")
	set_meta("motion_layer_builtin_animation_playback", false)


func _cache_leg_ik() -> void:
	_leg_ik_lengths.clear()
	_foot_ik_ready = true
	for side_value in ["left", "right"]:
		var side: String = str(side_value)
		var thigh_key: String = "thigh_" + side
		var calf_key: String = "calf_" + side
		var foot_key: String = "foot_" + side
		if not _bones.has(thigh_key) or not _bones.has(calf_key) or not _bones.has(foot_key):
			_foot_ik_ready = false
			continue
		var thigh_index := int(_bones[thigh_key])
		var calf_index := int(_bones[calf_key])
		var foot_index := int(_bones[foot_key])
		if _skeleton.get_bone_parent(calf_index) != thigh_index or _skeleton.get_bone_parent(foot_index) != calf_index:
			_foot_ik_ready = false
			continue
		var thigh_length := _skeleton.get_bone_rest(calf_index).origin.length()
		var calf_length := _skeleton.get_bone_rest(foot_index).origin.length()
		if thigh_length <= 0.001 or calf_length <= 0.001:
			_foot_ik_ready = false
			continue
		_leg_ik_lengths[side] = {"thigh": thigh_length, "calf": calf_length}
	_foot_ik_ready = _foot_ik_ready and _leg_ik_lengths.size() == 2


func _cache_foot_anchor_height_offsets() -> void:
	_foot_anchor_height_offsets.clear()
	_foot_lateral_offsets.clear()
	if not is_instance_valid(_skeleton) or not is_instance_valid(_actor):
		return
	for side_value in ["left", "right"]:
		var side: String = str(side_value)
		var foot_key: String = "foot_" + side
		if not _bones.has(foot_key):
			continue
		# Binding also happens for construction workers before their actor enters
		# the SceneTree. Cache foot offsets in actor space without global queries.
		var foot_actor_space := _get_bone_position_in_actor_space(foot_key)
		_foot_anchor_height_offsets[side] = foot_actor_space.y
		_foot_lateral_offsets[side] = foot_actor_space.x


func _get_skeleton_transform_in_actor_space() -> Transform3D:
	var transform_in_actor := Transform3D.IDENTITY
	var cursor: Node = _skeleton
	while is_instance_valid(cursor) and cursor != _actor:
		if cursor is Node3D:
			transform_in_actor = (cursor as Node3D).transform * transform_in_actor
		cursor = cursor.get_parent()
	return transform_in_actor if cursor == _actor else Transform3D.IDENTITY


func _get_bone_position_in_actor_space(bone_key: String) -> Vector3:
	if not _bones.has(bone_key) or not is_instance_valid(_skeleton):
		return Vector3.ZERO
	var bone_pose := _skeleton.get_bone_global_pose(int(_bones[bone_key]))
	return _get_skeleton_transform_in_actor_space() * bone_pose.origin


func _get_bone_world_position(bone_key: String) -> Vector3:
	var actor_space_position := _get_bone_position_in_actor_space(bone_key)
	if is_instance_valid(_actor) and _actor.is_inside_tree():
		return _actor.global_transform * actor_space_position
	return actor_space_position


func _get_side_cycle_phase(side: String, phase: float) -> float:
	return fposmod(phase + (PI if side == "right" else 0.0), TAU)


func _is_stance_phase(side: String, phase: float) -> bool:
	return _get_side_cycle_phase(side, phase) < TAU * WALK_STANCE_RATIO


func _capture_foot_anchor(side: String) -> void:
	# A stance anchor is derived from the actor's measured root position and
	# the same half-step used when the initial stance is established. Do not
	# recapture the animated foot pose here: any small IK residual would
	# otherwise become the next stance's permanent world-space drift.
	var actor_forward := -_actor.global_basis.z.normalized()
	var actor_right := _actor.global_basis.x.normalized()
	var half_step := STRIDE_LENGTH_METRES * WALK_STANCE_RATIO * 0.5
	var lateral_offset := float(_foot_lateral_offsets.get(side, 0.0))
	var anchor := _actor.global_position + actor_forward * half_step + actor_right * lateral_offset
	anchor.y = _actor.global_position.y + float(_foot_anchor_height_offsets.get(side, 0.0))
	_foot_anchors_world[side] = anchor


func _get_swing_foot_target_world(side: String, side_phase: float) -> Vector3:
	var stance_duration := TAU * WALK_STANCE_RATIO
	var swing_duration := TAU - stance_duration
	var swing_progress := clampf((side_phase - stance_duration) / swing_duration, 0.0, 1.0)
	var eased_progress := swing_progress * swing_progress * (3.0 - 2.0 * swing_progress)
	var half_step := STRIDE_LENGTH_METRES * WALK_STANCE_RATIO * 0.5
	var forward_offset := lerpf(-half_step, half_step, eased_progress)
	var actor_forward := -_actor.global_basis.z.normalized()
	var actor_right := _actor.global_basis.x.normalized()
	var lateral_offset := float(_foot_lateral_offsets.get(side, 0.0))
	var target := _actor.global_position + actor_forward * forward_offset + actor_right * lateral_offset
	var height_offset := float(_foot_anchor_height_offsets.get(side, 0.0))
	target.y = _actor.global_position.y + height_offset + sin(swing_progress * PI) * SWING_FOOT_LIFT_METRES
	return target


func _cache_bones() -> void:
	_bones.clear()
	_rest_rotations.clear()
	_rest_positions.clear()
	if not is_instance_valid(_skeleton):
		return
	var spine_count := 0
	for bone_index in range(_skeleton.get_bone_count()):
		var raw_name := str(_skeleton.get_bone_name(bone_index)).to_lower()
		var bone_name := raw_name.replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "")
		var side := _side(bone_name)
		if bone_name.contains("head") and not bone_name.contains("end"):
			_store_bone("head", bone_index)
		elif bone_name.contains("neck"):
			_store_bone("neck", bone_index)
		elif bone_name.contains("hips") or bone_name.ends_with("pelvis"):
			_store_bone("hips", bone_index)
		elif bone_name.contains("spine"):
			if spine_count == 0:
				_store_bone("spine", bone_index)
			elif spine_count == 1:
				_store_bone("spine_mid", bone_index)
			else:
				_store_bone("chest", bone_index)
			spine_count += 1
		elif side != "":
			if bone_name.contains("clavicle") or bone_name.contains("shoulder"):
				_store_bone("shoulder_" + side, bone_index)
			# Match forearms before the short "arml"/"armr" aliases.
			# Names such as lowerarm_l also end in "arml", so checking the
			# broad upper-arm aliases first silently consumes both elbow joints.
			elif bone_name.contains("lowerarm") or bone_name.contains("forearm"):
				_store_bone("lowerarm_" + side, bone_index)
			elif bone_name.contains("upperarm") or bone_name.ends_with("leftarm") or bone_name.ends_with("rightarm") or bone_name.ends_with("arml") or bone_name.ends_with("armr"):
				_store_bone("upperarm_" + side, bone_index)
			elif bone_name.contains("hand") or bone_name.contains("wrist"):
				_store_bone("hand_" + side, bone_index)
			elif bone_name.contains("thigh") or bone_name.contains("upleg"):
				_store_bone("thigh_" + side, bone_index)
			elif bone_name.contains("calf") or bone_name.contains("shin") or bone_name.contains("lowerleg") or bone_name.ends_with("leg"):
				_store_bone("calf_" + side, bone_index)
			elif bone_name.contains("toe") or (bone_name.contains("ball") and not bone_name.contains("leaf")):
				_store_bone("toe_" + side, bone_index)
			elif bone_name.contains("foot") or bone_name.contains("ankle"):
				_store_bone("foot_" + side, bone_index)


func _store_bone(key: String, bone_index: int) -> void:
	if _bones.has(key):
		return
	_bones[key] = bone_index
	var rest_transform := _skeleton.get_bone_rest(bone_index)
	_rest_rotations[key] = rest_transform.basis.get_rotation_quaternion()
	_rest_positions[key] = rest_transform.origin


func _side(bone_name: String) -> String:
	if bone_name.contains("left") or bone_name.ends_with("l"):
		return "left"
	if bone_name.contains("right") or bone_name.ends_with("r"):
		return "right"
	return ""


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_skeleton) or not is_instance_valid(_actor) or delta <= 0.0:
		return
	_life_time += delta
	_accumulator += delta
	_step = _get_step()
	if _accumulator < _step:
		return
	var dt := minf(_accumulator, 0.20)
	_accumulator = fposmod(_accumulator, _step)
	_update_action(dt)
	_apply_motion(dt)
	_motion_update_count += 1
	set_meta("motion_layer_update_count", _motion_update_count)
	set_meta("motion_layer_current_action", _action_name)


func _get_step() -> float:
	if bool(_actor.get_meta("worker_factory_force_60hz_motion", false)):
		return FACTORY_STEP
	match str(_actor.get_meta("worker_lod_tier", "near")):
		"mid":
			return MID_STEP
		"far":
			return FAR_STEP
		"distant":
			return DISTANT_STEP
		_:
			return NEAR_STEP


func get_action_catalog() -> PackedStringArray:
	var result := PackedStringArray()
	for action_name in IDLE_ACTIONS:
		result.append(str(action_name))
	for action_name in TALK_ACTIONS:
		result.append(str(action_name))
	for action_name in WORK_ACTIONS:
		result.append(str(action_name))
	for action_name in LOCOMOTION_ACTIONS:
		result.append(str(action_name))
	return result


func get_current_action() -> String:
	return _action_name


func get_motion_update_count() -> int:
	return _motion_update_count


func get_action_count() -> int:
	return _action_count


func request_action(action_name: String, duration_seconds: float = -1.0) -> bool:
	if not IDLE_ACTIONS.has(action_name) and not TALK_ACTIONS.has(action_name) and not WORK_ACTIONS.has(action_name):
		return false
	_requested_action_name = action_name
	_requested_action_duration = maxf(duration_seconds, 0.35) if duration_seconds > 0.0 else 1.65
	_action_name = action_name
	_action_time = 0.0
	_action_duration = _requested_action_duration
	_action_strength = _rng.randf_range(0.82, 1.0)
	_motion_direction = -1.0 if _rng.randf() < 0.5 else 1.0
	_action_count += 1
	set_meta("motion_layer_last_action", action_name)
	return true


func _update_action(delta: float) -> void:
	var state := _get_actor_state()
	var walking := state.begins_with("walking") or state == "carrying_material_to_site"
	var talking := state == "discussing" or str(_actor.get_meta("worker_social_state", "")) == "discussing_with_colleague"
	if walking:
		_was_walking = true
		_was_talking = false
		_action_name = "carrying_walk" if state == "carrying_material_to_site" else "walking"
		_action_time = 0.0
		_walking_phase = _get_actor_numeric_state("_walk_phase", "worker_factory_walk_phase", 0.0)
		return
	if _was_walking:
		_was_walking = false
		_action_name = ""
		_action_time = 0.0
	if talking:
		_was_talking = true
		if not TALK_ACTIONS.has(_action_name) or _action_time >= _action_duration:
			_start_random_action(true)
		_action_time += delta
		_talk_phase += delta
		return
	if _was_talking:
		_was_talking = false
		_action_name = ""
		_action_time = 0.0
	var work_action := _get_work_action(state)
	if not work_action.is_empty():
		if _action_name != work_action:
			_set_action(work_action, _rng.randf_range(1.2, 2.2))
		else:
			_action_time += delta
		return
	if not _requested_action_name.is_empty():
		_action_name = _requested_action_name
		_action_time += delta
		if _action_time >= _requested_action_duration:
			_requested_action_name = ""
			_action_name = ""
			_action_time = 0.0
		return
	if not IDLE_ACTIONS.has(_action_name) or _action_time >= _action_duration:
		_start_random_action(false)
	_action_time += delta


func _get_actor_state() -> String:
	if is_instance_valid(_actor) and _actor.has_method("get_action_state"):
		return str(_actor.call("get_action_state"))
	if is_instance_valid(_actor):
		return str(_actor.get_meta("worker_action_state", "idle"))
	return "idle"


func _get_actor_numeric_state(property_name: String, metadata_name: String, fallback: float) -> float:
	if not is_instance_valid(_actor):
		return fallback
	if _actor.has_meta(metadata_name):
		return float(_actor.get_meta(metadata_name, fallback))
	for property_info in _actor.get_property_list():
		if str(property_info.get("name", "")) == property_name:
			return float(_actor.get(property_name))
	return fallback


func _get_work_action(state: String) -> String:
	match state:
		"collecting_material":
			return "work_reach"
		"placing_material":
			return "work_place"
		"tool_working":
			var tool_kind := str(_actor.get("_task_tool_kind"))
			if tool_kind in ["hammer", "club_hammer", "brick_hammer"]:
				return "work_hammer"
			if tool_kind in ["impact_driver", "cable_tool"]:
				return "work_driver"
			if tool_kind == "masonry_trowel":
				return "work_trowel"
			if tool_kind in ["clipboard", "inspection_board", "measuring_staff", "plan_case", "inspection_case"]:
				return "work_measure"
			return "work_brace"
		"standing_inspecting_gate":
			var inspection_tool := str(_actor.get("_task_tool_kind"))
			return "work_clipboard" if inspection_tool in ["clipboard", "inspection_board", "measuring_staff", "plan_case", "inspection_case"] else "work_inspect"
		"standing_looking_at_gate", "standing_at_worksite":
			return "work_survey"
		_:
			return ""


func _set_action(action_name: String, duration: float) -> void:
	if _action_name != action_name:
		_action_count += 1
		_action_name = action_name
		_action_time = 0.0
		_action_strength = _rng.randf_range(0.78, 1.0)
		_motion_direction = -1.0 if _rng.randf() < 0.5 else 1.0
		_recent_actions.append(action_name)
		while _recent_actions.size() > 4:
			_recent_actions.pop_front()
		set_meta("motion_layer_last_action", action_name)
	_action_duration = maxf(duration, 0.35)


func _start_random_action(talking: bool) -> void:
	var choices: Array = TALK_ACTIONS if talking else IDLE_ACTIONS
	var available: Array = []
	for candidate in choices:
		if not _recent_actions.has(str(candidate)):
			available.append(candidate)
	if available.is_empty():
		available = choices.duplicate()
	var selected := str(available[_rng.randi_range(0, available.size() - 1)])
	_set_action(selected, _rng.randf_range(0.78, 1.7) if talking else _rng.randf_range(1.1, 2.8))


func _apply_motion(_delta: float) -> void:
	var overlays: Dictionary = {}
	var offsets: Dictionary = {}
	var segment_targets: Dictionary = {}
	var state := _get_actor_state()
	var walking := _action_name in LOCOMOTION_ACTIONS
	var talking := state == "discussing" or str(_actor.get_meta("worker_social_state", "")) == "discussing_with_colleague"
	var progress := clampf(_action_time / maxf(_action_duration, 0.01), 0.0, 1.0)
	var action_envelope := sin(progress * PI) * _action_strength
	var breath := sin(_life_time * 1.55 + float(_worker_index) * 0.37)
	var secondary_breath := sin(_life_time * 0.78 + float(_worker_index) * 0.61)

	# A quiet living baseline: breathing, balance corrections and head stability.
	_add(overlays, "spine", Vector3(0.012 * breath, 0.0, 0.006 * secondary_breath))
	_add(overlays, "spine_mid", Vector3(0.009 * breath, 0.0, 0.0))
	_add(overlays, "chest", Vector3(0.006 * breath, 0.0, 0.0))
	_add(overlays, "hips", Vector3(0.0, 0.0, 0.010 * sin(_life_time * 0.56 + _worker_index)))
	_add(overlays, "neck", Vector3(-0.008 * breath, 0.0, 0.0))

	if walking:
		_apply_locomotion(overlays, offsets, segment_targets)
	else:
		_apply_standing_balance(overlays, offsets)

	if talking:
		_apply_talking_pose(overlays, action_envelope)
	elif _is_task_state(state):
		_apply_work_state(state, overlays, offsets)
	elif not walking:
		_apply_idle_action(_action_name, action_envelope, overlays, offsets)

	_apply_overlays(overlays, offsets, segment_targets)
	if walking and _foot_ik_ready:
		_apply_foot_contact_ik(_walking_phase)
	else:
		if not walking:
			_was_locomoting = false
		_actor.set_meta("worker_motion_foot_ik_active", false)
		_actor.set_meta("worker_motion_planted_foot_count", 0)


func _apply_foot_contact_ik(phase: float) -> void:
	_skeleton.force_update_bone_child_transform(int(_bones["hips"]))
	if not _was_locomoting:
		var stance_duration := TAU * WALK_STANCE_RATIO
		var step_distance := STRIDE_LENGTH_METRES * WALK_STANCE_RATIO
		var half_step := step_distance * 0.5
		var actor_forward := -_actor.global_basis.z.normalized()
		var actor_right := _actor.global_basis.x.normalized()
		for side_value in ["left", "right"]:
			var side: String = str(side_value)
			var side_phase := _get_side_cycle_phase(side, phase)
			var stance_now := side_phase < stance_duration
			_last_foot_stance[side] = stance_now
			if stance_now:
				var stance_progress := clampf(side_phase / stance_duration, 0.0, 1.0)
				var forward_offset := half_step - step_distance * stance_progress
				var lateral_offset := float(_foot_lateral_offsets.get(side, 0.0))
				var anchor := _actor.global_position + actor_forward * forward_offset + actor_right * lateral_offset
				anchor.y = _actor.global_position.y + float(_foot_anchor_height_offsets.get(side, 0.0))
				_foot_anchors_world[side] = anchor
		_was_locomoting = true
	else:
		for side_value in ["left", "right"]:
			var side: String = str(side_value)
			var stance_now := _is_stance_phase(side, phase)
			var stance_before := bool(_last_foot_stance.get(side, false))
			if stance_now and not stance_before:
				_capture_foot_anchor(side)
			_last_foot_stance[side] = stance_now

	var planted_count := 0
	var maximum_contact_error := 0.0
	for side_value in ["left", "right"]:
		var side: String = str(side_value)
		var stance_now := bool(_last_foot_stance.get(side, false))
		var target_world: Vector3
		if stance_now:
			target_world = _foot_anchors_world.get(side, _get_bone_world_position("foot_" + side))
		else:
			var side_phase := _get_side_cycle_phase(side, phase)
			target_world = _get_swing_foot_target_world(side, side_phase)
		var error_metres := _solve_leg_to_target(side, target_world)
		if stance_now:
			maximum_contact_error = maxf(maximum_contact_error, error_metres)
			planted_count += 1
			_actor.set_meta("worker_foot_plant_error_" + side + "_m", error_metres)
	_foot_plant_update_count += 1
	_actor.set_meta("worker_motion_foot_ik_active", planted_count > 0)
	_actor.set_meta("worker_motion_planted_foot_count", planted_count)
	_actor.set_meta("worker_motion_max_foot_plant_error_m", maximum_contact_error)
	_actor.set_meta("worker_motion_foot_plant_update_count", _foot_plant_update_count)
	set_meta("motion_layer_foot_plant_update_count", _foot_plant_update_count)


func _solve_leg_to_target(side: String, target_world: Vector3) -> float:
	var thigh_key := "thigh_" + side
	var calf_key := "calf_" + side
	var foot_key := "foot_" + side
	var thigh_index := int(_bones[thigh_key])
	var calf_index := int(_bones[calf_key])
	var lengths: Dictionary = _leg_ik_lengths[side]
	var thigh_length := float(lengths["thigh"])
	var calf_length := float(lengths["calf"])
	var target_skeleton := _skeleton.to_local(target_world)
	var hip_position := _skeleton.get_bone_global_pose(thigh_index).origin
	var hip_to_foot := target_skeleton - hip_position
	var raw_distance := hip_to_foot.length()
	if raw_distance <= 0.0001:
		return 0.0
	var minimum_reach := absf(thigh_length - calf_length) + 0.002
	var maximum_reach := thigh_length + calf_length - 0.002
	_actor.set_meta("worker_motion_" + side + "_hip_ankle_distance_m", raw_distance)
	_actor.set_meta("worker_motion_" + side + "_leg_max_reach_m", maximum_reach)
	_actor.set_meta("worker_motion_" + side + "_reach_overflow_m", maxf(raw_distance - maximum_reach, 0.0))
	var reach := clampf(raw_distance, minimum_reach, maximum_reach)
	var direction := hip_to_foot / raw_distance
	var ankle_target := hip_position + direction * reach

	# Bend the knee forward in the character's local facing direction.
	var forward_pole := Vector3.BACK
	var pole := forward_pole - direction * forward_pole.dot(direction)
	if pole.length_squared() <= 0.00001:
		pole = Vector3.RIGHT - direction * direction.x
	if pole.length_squared() <= 0.00001:
		pole = Vector3.UP - direction * direction.y
	pole = pole.normalized()

	var along := (thigh_length * thigh_length - calf_length * calf_length + reach * reach) / (2.0 * reach)
	var knee_height := sqrt(maxf(thigh_length * thigh_length - along * along, 0.0))
	var knee_target := hip_position + direction * along + pole * knee_height
	if not _aim_bone_segment_to_direction(thigh_key, calf_key, knee_target - hip_position):
		return INF
	_skeleton.force_update_bone_child_transform(thigh_index)
	var actual_knee := _skeleton.get_bone_global_pose(calf_index).origin
	if not _aim_bone_segment_to_direction(calf_key, foot_key, ankle_target - actual_knee):
		return INF
	_skeleton.force_update_bone_child_transform(calf_index)
	_skeleton.force_update_bone_child_transform(int(_bones["hips"]))
	var actual_foot_world := _get_bone_world_position(foot_key)
	var target_error := actual_foot_world.distance_to(target_world)
	_actor.set_meta("worker_motion_" + side + "_foot_target_error_m", target_error)
	return target_error


func _is_task_state(state: String) -> bool:
	return state in [
		"collecting_material", "placing_material", "tool_working",
		"standing_inspecting_gate", "standing_looking_at_gate", "standing_at_worksite"
	]


func _apply_locomotion(overlays: Dictionary, offsets: Dictionary, segment_targets: Dictionary) -> void:
	var actual_speed := maxf(_get_actor_numeric_state("_measured_walk_speed", "worker_factory_measured_walk_speed_mps", 0.0), 0.0)
	var speed_ratio := clampf(actual_speed / REFERENCE_WALK_SPEED, 0.0, 1.65)
	var left_stride := sin(_walking_phase)
	var right_stride := sin(_walking_phase + PI)
	var left_lift := maxf(0.0, -left_stride)
	var right_lift := maxf(0.0, -right_stride)
	var vertical_bob := absf(sin(_walking_phase * 2.0)) * 0.022 * clampf(speed_ratio, 0.25, 1.3)

	# Pelvis shifts over the support leg while the chest and head counter-balance.
	_add(overlays, "hips", Vector3(0.015, 0.018 * left_stride, 0.032 * left_stride))
	_add(overlays, "spine", Vector3(-0.035 * speed_ratio, -0.025 * left_stride, 0.018 * left_stride))
	_add(overlays, "spine_mid", Vector3(-0.022 * speed_ratio, -0.018 * left_stride, 0.0))
	_add(overlays, "chest", Vector3(-0.012 * speed_ratio, 0.018 * left_stride, -0.012 * left_stride))
	_add(overlays, "neck", Vector3(0.014 * speed_ratio, 0.018 * left_stride, 0.0))
	_add(overlays, "head", Vector3(0.012 * speed_ratio, 0.022 * left_stride, -0.008 * left_stride))
	_add_position(offsets, "hips", Vector3(0.024 * left_stride, vertical_bob, 0.0))

	# Full leg cycle: hip swing, visible swing-phase knee flex, ankle
	# recovery and toe-off. The knee stays softly unlocked in stance.
	var left_knee_flex := 0.065 + pow(left_lift, 0.78) * 0.94
	var right_knee_flex := 0.065 + pow(right_lift, 0.78) * 0.94
	_add(overlays, "thigh_left", Vector3(left_stride * 0.52, 0.0, 0.0))
	_add(overlays, "thigh_right", Vector3(right_stride * 0.52, 0.0, 0.0))
	_add(overlays, "calf_left", Vector3(left_knee_flex, 0.0, 0.0))
	_add(overlays, "calf_right", Vector3(right_knee_flex, 0.0, 0.0))
	_add(overlays, "foot_left", Vector3(-left_lift * 0.32 - left_stride * 0.10, 0.0, 0.0))
	_add(overlays, "foot_right", Vector3(-right_lift * 0.32 - right_stride * 0.10, 0.0, 0.0))
	_add(overlays, "toe_left", Vector3(left_lift * 0.15, 0.0, 0.0))
	_add(overlays, "toe_right", Vector3(right_lift * 0.15, 0.0, 0.0))

	# Keep the clavicles quiet while the upper arms hang down from the shoulders.
	# The arm targets are skeleton-space directions; _apply_overlays converts
	# them through each real parent/rest transform instead of guessing axes.
	_add(overlays, "shoulder_left", Vector3(0.0, 0.0, 0.035 * right_stride))
	_add(overlays, "shoulder_right", Vector3(0.0, 0.0, -0.035 * left_stride))
	var left_arm_swing := -left_stride * 0.35 * speed_ratio
	var right_arm_swing := -right_stride * 0.35 * speed_ratio
	segment_targets["upperarm_left"] = Vector3(-0.075, -1.0, left_arm_swing)
	segment_targets["upperarm_right"] = Vector3(0.075, -1.0, right_arm_swing)
	# Forearms stay relaxed and slightly flexed while following the opposite leg.
	segment_targets["lowerarm_left"] = Vector3(-0.035, -0.97, 0.16 + left_arm_swing * 0.68)
	segment_targets["lowerarm_right"] = Vector3(0.035, -0.97, 0.16 + right_arm_swing * 0.68)
	_add(overlays, "hand_left", Vector3(0.025 * right_stride, 0.0, 0.045 * right_stride))
	_add(overlays, "hand_right", Vector3(-0.025 * left_stride, 0.0, -0.045 * left_stride))

	if _action_name == "carrying_walk":
		_apply_carry_hold(overlays)


func _apply_standing_balance(overlays: Dictionary, offsets: Dictionary) -> void:
	var sway := sin(_life_time * 0.62 + float(_worker_index) * 0.83)
	var counter := sin(_life_time * 0.41 + float(_worker_index) * 1.17)
	_add(overlays, "hips", Vector3(0.0, 0.0, sway * 0.018))
	_add(overlays, "spine", Vector3(-0.006, 0.0, -sway * 0.012))
	_add(overlays, "spine_mid", Vector3(0.0, 0.0, counter * 0.009))
	_add(overlays, "shoulder_left", Vector3(0.0, 0.0, counter * 0.012))
	_add(overlays, "shoulder_right", Vector3(0.0, 0.0, -counter * 0.012))
	_add(overlays, "upperarm_left", Vector3(0.035, 0.0, 0.018))
	_add(overlays, "upperarm_right", Vector3(0.035, 0.0, -0.018))
	_add(overlays, "lowerarm_left", Vector3(0.055, 0.0, 0.0))
	_add(overlays, "lowerarm_right", Vector3(0.055, 0.0, 0.0))
	_add(overlays, "neck", Vector3(0.008 * counter, 0.0, 0.0))
	_add(overlays, "head", Vector3(0.0, 0.035 * sin(_life_time * 0.47 + _worker_index), 0.0))
	_add_position(offsets, "hips", Vector3(0.0, 0.0, sway * 0.006))


func _apply_talking_pose(overlays: Dictionary, envelope: float) -> void:
	var speech_rhythm := sin(_talk_phase * 3.1)
	var gesture := 0.15 + absf(speech_rhythm) * 0.12
	_add(overlays, "chest", Vector3(-0.018 * envelope, 0.0, 0.0))
	_add(overlays, "neck", Vector3(0.025 * speech_rhythm, 0.0, 0.0))
	_add(overlays, "head", Vector3(0.045 * speech_rhythm, 0.0, 0.0))
	_add(overlays, "upperarm_left", Vector3(-0.18 - gesture * 0.30, 0.0, 0.16 + gesture))
	_add(overlays, "lowerarm_left", Vector3(-0.10, 0.0, -0.18 - gesture * 0.25))
	_add(overlays, "upperarm_right", Vector3(-0.18 - gesture * 0.24, 0.0, -0.14 - gesture * 0.72))
	_add(overlays, "lowerarm_right", Vector3(-0.12, 0.0, 0.18 + gesture * 0.24))
	match _action_name:
		"talk_nod":
			_add(overlays, "neck", Vector3(0.14 * envelope, 0.0, 0.0))
			_add(overlays, "head", Vector3(0.09 * envelope, 0.0, 0.0))
		"talk_point":
			_add(overlays, "upperarm_right", Vector3(-0.12 * envelope, 0.0, -0.44 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.08 * envelope, 0.0, 0.05))
		"talk_open_hand", "talk_explain", "talk_gesture_left":
			_add(overlays, "upperarm_left", Vector3(-0.14 * envelope, 0.0, 0.28 * envelope))
			_add(overlays, "hand_left", Vector3(0.0, 0.0, 0.12 * envelope))
		"talk_gesture_right":
			_add(overlays, "upperarm_right", Vector3(-0.12 * envelope, 0.0, -0.32 * envelope))
		"talk_shrug":
			_add(overlays, "shoulder_left", Vector3(-0.13 * envelope, 0.0, 0.0))
			_add(overlays, "shoulder_right", Vector3(-0.13 * envelope, 0.0, 0.0))
		"talk_lean_in":
			_add(overlays, "spine", Vector3(0.10 * envelope, 0.0, 0.0))


func _apply_work_state(state: String, overlays: Dictionary, offsets: Dictionary) -> void:
	match state:
		"collecting_material":
			_apply_reach_and_bend(overlays, offsets, 0.34, 0.72)
		"placing_material":
			_apply_reach_and_bend(overlays, offsets, 0.24, 0.82)
		"tool_working":
			_apply_tool_use(overlays)
		"standing_inspecting_gate":
			if _action_name == "work_clipboard":
				_add(overlays, "upperarm_left", Vector3(-0.48, 0.0, 0.20))
				_add(overlays, "lowerarm_left", Vector3(-0.62, 0.0, -0.12))
				_add(overlays, "upperarm_right", Vector3(-0.32, 0.0, -0.16))
				_add(overlays, "lowerarm_right", Vector3(-0.58, 0.0, 0.12))
				_add(overlays, "head", Vector3(0.13, 0.0, 0.0))
			else:
				_apply_ready_pose(overlays)
		"standing_looking_at_gate", "standing_at_worksite":
			_apply_ready_pose(overlays)


func _apply_ready_pose(overlays: Dictionary) -> void:
	_add(overlays, "upperarm_left", Vector3(-0.10, 0.0, 0.08))
	_add(overlays, "upperarm_right", Vector3(-0.10, 0.0, -0.08))
	_add(overlays, "lowerarm_left", Vector3(0.10, 0.0, -0.03))
	_add(overlays, "lowerarm_right", Vector3(0.10, 0.0, 0.03))
	_add(overlays, "head", Vector3(0.0, sin(_life_time * 0.52 + _worker_index) * 0.055, 0.0))


func _apply_reach_and_bend(overlays: Dictionary, offsets: Dictionary, bend: float, reach: float) -> void:
	_add(overlays, "hips", Vector3(bend * 0.42, 0.0, 0.0))
	_add(overlays, "spine", Vector3(bend * 0.88, 0.0, 0.0))
	_add(overlays, "spine_mid", Vector3(bend * 0.44, 0.0, 0.0))
	_add(overlays, "chest", Vector3(-bend * 0.18, 0.0, 0.0))
	_add(overlays, "neck", Vector3(-bend * 0.24, 0.0, 0.0))
	_add(overlays, "head", Vector3(-bend * 0.14, 0.0, 0.0))
	_add(overlays, "thigh_left", Vector3(-bend * 0.22, 0.0, 0.0))
	_add(overlays, "thigh_right", Vector3(-bend * 0.22, 0.0, 0.0))
	_add(overlays, "calf_left", Vector3(bend * 0.22, 0.0, 0.0))
	_add(overlays, "calf_right", Vector3(bend * 0.22, 0.0, 0.0))
	_add(overlays, "upperarm_left", Vector3(-reach, 0.0, 0.18))
	_add(overlays, "upperarm_right", Vector3(-reach * 0.84, 0.0, -0.18))
	_add(overlays, "lowerarm_left", Vector3(-0.62, 0.0, -0.10))
	_add(overlays, "lowerarm_right", Vector3(-0.58, 0.0, 0.10))
	_add_position(offsets, "hips", Vector3(0.0, -0.028, 0.0))


func _apply_carry_hold(overlays: Dictionary) -> void:
	var is_cart := bool(_actor.get("_task_is_cart"))
	var two_handed := bool(_actor.get("_task_is_two_hand_load"))
	if is_cart:
		_add(overlays, "upperarm_left", Vector3(-0.40, 0.0, 0.22))
		_add(overlays, "upperarm_right", Vector3(-0.40, 0.0, -0.22))
		_add(overlays, "lowerarm_left", Vector3(-0.40, 0.0, -0.08))
		_add(overlays, "lowerarm_right", Vector3(-0.40, 0.0, 0.08))
	elif two_handed:
		_add(overlays, "upperarm_left", Vector3(-0.64, 0.0, 0.22))
		_add(overlays, "upperarm_right", Vector3(-0.64, 0.0, -0.22))
		_add(overlays, "lowerarm_left", Vector3(-0.66, 0.0, -0.10))
		_add(overlays, "lowerarm_right", Vector3(-0.66, 0.0, 0.10))
	else:
		_add(overlays, "upperarm_left", Vector3(-0.54, 0.0, 0.18))
		_add(overlays, "lowerarm_left", Vector3(-0.72, 0.0, -0.08))
		_add(overlays, "upperarm_right", Vector3(-0.18, 0.0, -0.04))


func _apply_tool_use(overlays: Dictionary) -> void:
	var phase := float(_actor.get("_task_animation_phase"))
	var pulse := sin(phase)
	var reach := 0.18
	var kind := str(_actor.get("_task_tool_kind"))
	if kind in ["club_hammer", "brick_hammer"]:
		reach = 0.22 + maxf(0.0, cos(phase)) * 0.25
	elif kind in ["impact_driver", "cable_tool"]:
		reach = 0.32 + sin(phase * 0.5) * 0.04
	elif kind == "masonry_trowel":
		reach = 0.22 + absf(pulse) * 0.12
	_add(overlays, "hips", Vector3(0.045, 0.0, 0.0))
	_add(overlays, "spine", Vector3(0.085, 0.0, 0.0))
	_add(overlays, "spine_mid", Vector3(0.045, 0.0, 0.0))
	_add(overlays, "upperarm_right", Vector3(-0.66 - reach + pulse * 0.16, 0.0, -0.12))
	_add(overlays, "lowerarm_right", Vector3(-0.72 + pulse * 0.52, 0.0, 0.05))
	_add(overlays, "hand_right", Vector3(0.0, 0.0, pulse * 0.08))
	_add(overlays, "upperarm_left", Vector3(-0.36, 0.0, 0.16))
	_add(overlays, "lowerarm_left", Vector3(-0.48, 0.0, -0.08))


func _apply_idle_action(action_name: String, envelope: float, overlays: Dictionary, offsets: Dictionary) -> void:
	var oscillation := sin(_action_time * TAU / maxf(_action_duration, 0.01))
	var turn := _motion_direction * envelope
	match action_name:
		"look_left", "look_right", "look_around", "look_at_colleague":
			_add(overlays, "neck", Vector3(0.0, turn * 0.25, 0.0))
			_add(overlays, "head", Vector3(0.0, turn * 0.36, 0.0))
		"look_over_shoulder", "turn_body":
			_add(overlays, "hips", Vector3(0.0, turn * 0.07, 0.0))
			_add(overlays, "spine", Vector3(0.0, turn * 0.15, 0.0))
			_add(overlays, "chest", Vector3(0.0, turn * 0.10, 0.0))
			_add(overlays, "neck", Vector3(0.0, turn * 0.20, 0.0))
			_add(overlays, "head", Vector3(0.0, turn * 0.18, 0.0))
		"glance_down", "inspect_ground":
			_add(overlays, "spine", Vector3(0.10 * envelope, 0.0, 0.0))
			_add(overlays, "neck", Vector3(0.13 * envelope, 0.0, 0.0))
			_add(overlays, "head", Vector3(0.15 * envelope, 0.0, 0.0))
		"look_up", "look_far_distance":
			_add(overlays, "neck", Vector3(-0.14 * envelope, 0.0, 0.0))
			_add(overlays, "head", Vector3(-0.12 * envelope, 0.0, 0.0))
		"small_nod":
			_add(overlays, "neck", Vector3(0.13 * envelope, 0.0, 0.0))
			_add(overlays, "head", Vector3(0.09 * envelope, 0.0, 0.0))
		"shoulder_roll":
			_add(overlays, "shoulder_left", Vector3(0.0, 0.0, oscillation * 0.14 * envelope))
			_add(overlays, "shoulder_right", Vector3(0.0, 0.0, -oscillation * 0.14 * envelope))
			_add(overlays, "upperarm_left", Vector3(0.0, 0.0, oscillation * 0.07 * envelope))
			_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -oscillation * 0.07 * envelope))
		"weight_shift", "ankle_shift":
			_add(overlays, "hips", Vector3(0.0, 0.0, oscillation * 0.06 * envelope))
			_add(overlays, "spine", Vector3(0.0, 0.0, -oscillation * 0.035 * envelope))
			_add(overlays, "thigh_left", Vector3(maxf(oscillation, 0.0) * 0.07 * envelope, 0.0, 0.0))
			_add(overlays, "thigh_right", Vector3(maxf(-oscillation, 0.0) * 0.07 * envelope, 0.0, 0.0))
			_add_position(offsets, "hips", Vector3(_motion_direction * 0.014 * envelope, 0.0, 0.0))
		"hand_gesture_left":
			_add(overlays, "upperarm_left", Vector3(-0.14 * envelope, 0.0, 0.28 * envelope))
			_add(overlays, "lowerarm_left", Vector3(-0.30 * envelope, 0.0, -0.18 * envelope))
			_add(overlays, "hand_left", Vector3(0.0, 0.0, 0.12 * envelope))
		"hand_gesture_right":
			_add(overlays, "upperarm_right", Vector3(-0.14 * envelope, 0.0, -0.28 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.30 * envelope, 0.0, 0.18 * envelope))
			_add(overlays, "hand_right", Vector3(0.0, 0.0, -0.12 * envelope))
		"adjust_glove", "adjust_sleeve", "check_wrist":
			_add(overlays, "upperarm_left", Vector3(-0.25 * envelope, 0.0, 0.18 * envelope))
			_add(overlays, "lowerarm_left", Vector3(-0.48 * envelope, 0.0, -0.18 * envelope))
			_add(overlays, "upperarm_right", Vector3(-0.12 * envelope, 0.0, -0.08 * envelope))
			_add(overlays, "head", Vector3(0.18 * envelope, 0.0, 0.0))
		"scratch_head":
			_add(overlays, "upperarm_right", Vector3(-0.68 * envelope, 0.0, -0.18 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.82 * envelope, 0.0, 0.10 * envelope))
			_add(overlays, "head", Vector3(0.08 * envelope, 0.0, 0.06 * envelope))
		"brush_shoulder":
			_add(overlays, "upperarm_left", Vector3(-0.52 * envelope, 0.0, 0.28 * envelope))
			_add(overlays, "lowerarm_left", Vector3(-0.58 * envelope, 0.0, -0.10 * envelope))
		"bend_to_inspect", "crouch_inspect", "squat_inspect", "reach_down":
			var bend := 0.26 * envelope
			var knee := 0.20 if action_name == "crouch_inspect" else 0.34
			if action_name == "squat_inspect":
				knee = 0.48
				bend = 0.20 * envelope
			_add(overlays, "hips", Vector3(bend * 0.55, 0.0, 0.0))
			_add(overlays, "spine", Vector3(bend, 0.0, 0.0))
			_add(overlays, "spine_mid", Vector3(bend * 0.42, 0.0, 0.0))
			_add(overlays, "neck", Vector3(-bend * 0.35, 0.0, 0.0))
			_add(overlays, "head", Vector3(-bend * 0.18, 0.0, 0.0))
			_add(overlays, "thigh_left", Vector3(-knee * envelope, 0.0, 0.0))
			_add(overlays, "thigh_right", Vector3(-knee * envelope, 0.0, 0.0))
			_add(overlays, "calf_left", Vector3(knee * 0.68 * envelope, 0.0, 0.0))
			_add(overlays, "calf_right", Vector3(knee * 0.68 * envelope, 0.0, 0.0))
			_add(overlays, "upperarm_left", Vector3(-0.28 * envelope, 0.0, 0.14 * envelope))
			_add(overlays, "upperarm_right", Vector3(-0.28 * envelope, 0.0, -0.14 * envelope))
			_add_position(offsets, "hips", Vector3(0.0, -0.08 * envelope, 0.0))
		"stretch_back", "brief_stretch":
			_add(overlays, "spine", Vector3(-0.12 * envelope, 0.0, 0.0))
			_add(overlays, "chest", Vector3(-0.08 * envelope, 0.0, 0.0))
			_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.20 * envelope))
			_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.20 * envelope))
		"hands_on_hips":
			_add(overlays, "upperarm_left", Vector3(-0.18 * envelope, 0.0, 0.34 * envelope))
			_add(overlays, "lowerarm_left", Vector3(-0.34 * envelope, 0.0, -0.28 * envelope))
			_add(overlays, "upperarm_right", Vector3(-0.18 * envelope, 0.0, -0.34 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.34 * envelope, 0.0, 0.28 * envelope))
		"fold_arms":
			_add(overlays, "upperarm_left", Vector3(-0.34 * envelope, 0.0, 0.40 * envelope))
			_add(overlays, "lowerarm_left", Vector3(-0.52 * envelope, 0.0, -0.36 * envelope))
			_add(overlays, "upperarm_right", Vector3(-0.34 * envelope, 0.0, -0.40 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.52 * envelope, 0.0, 0.36 * envelope))
		"point_outward":
			_add(overlays, "upperarm_right", Vector3(-0.18 * envelope, 0.0, -0.52 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.10 * envelope, 0.0, 0.04 * envelope))
		"relax_arms", "reset_posture":
			_add(overlays, "upperarm_left", Vector3(0.06 * envelope, 0.0, 0.08 * envelope))
			_add(overlays, "upperarm_right", Vector3(0.06 * envelope, 0.0, -0.08 * envelope))
		"foot_adjust":
			_add(overlays, "thigh_right", Vector3(-0.12 * envelope, 0.0, 0.0))
			_add(overlays, "calf_right", Vector3(0.18 * envelope, 0.0, 0.0))
			_add(overlays, "foot_right", Vector3(-0.12 * envelope, 0.0, 0.0))
		"work_measure", "work_clipboard":
			_add(overlays, "upperarm_left", Vector3(-0.48 * envelope, 0.0, 0.20 * envelope))
			_add(overlays, "lowerarm_left", Vector3(-0.62 * envelope, 0.0, -0.12 * envelope))
			_add(overlays, "upperarm_right", Vector3(-0.32 * envelope, 0.0, -0.16 * envelope))
			_add(overlays, "lowerarm_right", Vector3(-0.58 * envelope, 0.0, 0.12 * envelope))
		"work_point":
			_add(overlays, "upperarm_right", Vector3(-0.18 * envelope, 0.0, -0.52 * envelope))
		"work_hammer", "work_driver", "work_trowel", "work_brace":
			_apply_tool_use(overlays)
		"work_reach":
			_apply_reach_and_bend(overlays, offsets, 0.34, 0.72)
		"work_place":
			_apply_reach_and_bend(overlays, offsets, 0.24, 0.82)
		"work_lift", "work_carry_hold":
			_apply_carry_hold(overlays)
		"work_inspect", "work_survey", "work_finish":
			_apply_ready_pose(overlays)


func _add(overlays: Dictionary, key: String, euler: Vector3) -> void:
	if not _bones.has(key):
		return
	var rotation := Quaternion(Vector3.RIGHT, euler.x) * Quaternion(Vector3.UP, euler.y) * Quaternion(Vector3.BACK, euler.z)
	if overlays.has(key):
		var current: Quaternion = overlays[key]
		overlays[key] = current * rotation
	else:
		overlays[key] = rotation


func _add_position(offsets: Dictionary, key: String, offset: Vector3) -> void:
	if not _bones.has(key):
		return
	var current: Vector3 = offsets.get(key, Vector3.ZERO)
	offsets[key] = current + offset


func _apply_overlays(overlays: Dictionary, offsets: Dictionary, segment_targets: Dictionary) -> void:
	if not is_instance_valid(_skeleton):
		return
	for key in _bones.keys():
		var bone_index := int(_bones[key])
		var rest_rotation: Quaternion = _rest_rotations.get(key, Quaternion.IDENTITY)
		var pose_overlay: Quaternion = overlays.get(key, Quaternion.IDENTITY)
		_skeleton.set_bone_pose_rotation(bone_index, rest_rotation * pose_overlay)
		var rest_position: Vector3 = _rest_positions.get(key, Vector3.ZERO)
		var position_offset: Vector3 = offsets.get(key, Vector3.ZERO)
		_skeleton.set_bone_pose_position(bone_index, rest_position + position_offset)

	if segment_targets.is_empty():
		return
	# Aim the upper arms first, then refresh the skeleton so the forearms use
	# their already-posed upper-arm parent transforms.
	for side in ["left", "right"]:
		var upper_key: String = "upperarm_" + side
		if segment_targets.has(upper_key):
			_apply_directed_segment_pose(upper_key, segment_targets[upper_key])
	for side in ["left", "right"]:
		var lower_key: String = "lowerarm_" + side
		if segment_targets.has(lower_key):
			_apply_directed_segment_pose(lower_key, segment_targets[lower_key])


func _apply_directed_segment_pose(bone_key: String, desired_skeleton_direction: Vector3) -> void:
	var child_key := ""
	if bone_key.begins_with("upperarm_"):
		child_key = bone_key.replace("upperarm_", "lowerarm_")
	elif bone_key.begins_with("lowerarm_"):
		child_key = bone_key.replace("lowerarm_", "hand_")
	if not child_key.is_empty():
		_aim_bone_segment_to_direction(bone_key, child_key, desired_skeleton_direction)


func _aim_bone_segment_to_direction(bone_key: String, child_key: String, desired_skeleton_direction: Vector3) -> bool:
	if not _bones.has(bone_key) or not _bones.has(child_key):
		return false
	var bone_index := int(_bones[bone_key])
	var child_index := int(_bones[child_key])
	if _skeleton.get_bone_parent(child_index) != bone_index or desired_skeleton_direction.length_squared() <= 0.000001:
		return false

	# Re-aim from the live posed segment, not guessed rest-space axes. This
	# keeps the result correct for imported rigs whose bones have rotated rests.
	var parent_index := _skeleton.get_bone_parent(bone_index)
	var parent_basis := Basis.IDENTITY
	if parent_index >= 0:
		_skeleton.force_update_bone_child_transform(parent_index)
		parent_basis = _skeleton.get_bone_global_pose(parent_index).basis.orthonormalized()
	var bone_pose := _skeleton.get_bone_global_pose(bone_index)
	var child_pose := _skeleton.get_bone_global_pose(child_index)
	var current_segment := child_pose.origin - bone_pose.origin
	if current_segment.length_squared() <= 0.000001:
		return false

	var correction := Quaternion(current_segment.normalized(), desired_skeleton_direction.normalized())
	var corrected_global_basis := Basis(correction) * bone_pose.basis.orthonormalized()
	var corrected_local_basis := parent_basis.inverse() * corrected_global_basis
	_skeleton.set_bone_pose_rotation(bone_index, corrected_local_basis.orthonormalized().get_rotation_quaternion())
	_skeleton.force_update_bone_child_transform(bone_index)
	return true
