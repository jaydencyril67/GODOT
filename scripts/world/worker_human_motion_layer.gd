extends Node
## Lightweight additive human-motion layer. Runs after the actor's manually
## advanced native clip, so it enriches rather than replaces the source rig.
## Only a small set of upper-body bones is touched; no per-frame allocations
## or scene nodes are created during motion updates.

const NEAR_STEP := 1.0 / 30.0
const MID_STEP := 1.0 / 20.0
const FAR_STEP := 1.0 / 12.0
const DISTANT_STEP := 1.0 / 6.0

const IDLE_ACTIONS := [
	"look_left", "look_right", "glance_down", "small_nod",
	"shoulder_roll", "weight_shift", "hand_gesture_left", "hand_gesture_right",
	"adjust_glove", "scratch_head", "brush_shoulder", "inspect_ground",
	"look_over_shoulder", "bend_to_inspect", "stretch_back", "hands_on_hips",
	"look_up", "foot_adjust", "crouch_inspect", "squat_inspect",
	"turn_body", "reach_down", "check_wrist", "fold_arms",
	"relax_arms", "point_outward", "look_at_colleague", "ankle_shift",
	"look_far_distance", "adjust_sleeve", "brief_stretch", "reset_posture"
]
const TALK_ACTIONS := [
	"talk_gesture_left", "talk_gesture_right", "talk_nod", "talk_explain",
	"talk_shrug", "talk_point", "talk_open_hand", "talk_lean_in"
]

var _skeleton: Skeleton3D
var _actor: CharacterBody3D
var _rng := RandomNumberGenerator.new()
var _worker_index := 0
var _bones: Dictionary = {}
var _last_overlay: Dictionary = {}
var _step := NEAR_STEP
var _accumulator := 0.0
var _life_time := 0.0
var _action_time := 0.0
var _action_duration := 1.0
var _action_name := "none"
var _action_strength := 1.0
var _look_target := 0.0
var _walking_phase := 0.0
var _talk_phase := 0.0
var _smoothed_look_direction := 0.0
var _recent_actions: Array[String] = []
var _motion_update_count := 0
var _action_count := 0
var _was_walking := false


func bind(skeleton: Skeleton3D, worker_index: int) -> void:
	_skeleton = skeleton
	_actor = get_parent() as CharacterBody3D
	_worker_index = worker_index
	# Actor priority is 250; run after its manual AnimationPlayer advance so
	# additive poses are applied to the freshly evaluated native pose.
	set_process_priority(251)
	_rng.randomize()
	_rng.seed = int(hash("%s:%s:%s" % [
		str(Time.get_ticks_usec()),
		str(get_instance_id()),
		str(worker_index)
	]))
	_cache_bones()
	set_process(is_instance_valid(_skeleton))
	set_meta("motion_layer_bone_count", _bones.size())
	set_meta("motion_layer_individual_seed", _rng.seed)
	set_meta("motion_layer_action_catalog_size", IDLE_ACTIONS.size() + TALK_ACTIONS.size())
	set_meta("motion_layer_engine_version", "natural_human_motion_2")
	set_meta("motion_layer_enabled", is_instance_valid(_skeleton))


func _cache_bones() -> void:
	_bones.clear()
	if not is_instance_valid(_skeleton):
		return
	for bone_index in range(_skeleton.get_bone_count()):
		var raw_bone_name := str(_skeleton.get_bone_name(bone_index)).to_lower()
		var normalized_bone_name := raw_bone_name.replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "")
		if normalized_bone_name.contains("head") and not normalized_bone_name.contains("end") and not _bones.has("head"):
			_bones["head"] = bone_index
		elif normalized_bone_name.contains("neck") and not _bones.has("neck"):
			_bones["neck"] = bone_index
		elif normalized_bone_name.contains("spine") and not _bones.has("spine"):
			_bones["spine"] = bone_index
		elif (normalized_bone_name.contains("hips") or normalized_bone_name.ends_with("pelvis")) and not _bones.has("hips"):
			_bones["hips"] = bone_index
		else:
			var side := _side(normalized_bone_name)
			if side == "":
				continue
			if normalized_bone_name.contains("clavicle") or normalized_bone_name.contains("shoulder"):
				_bones["shoulder_" + side] = bone_index
			elif normalized_bone_name.contains("upperarm") or normalized_bone_name.ends_with("leftarm") or normalized_bone_name.ends_with("rightarm") or normalized_bone_name.ends_with("arml") or normalized_bone_name.ends_with("armr"):
				_bones["upperarm_" + side] = bone_index
			elif normalized_bone_name.contains("lowerarm") or normalized_bone_name.contains("forearm"):
				_bones["lowerarm_" + side] = bone_index
			elif normalized_bone_name.contains("hand") or normalized_bone_name.contains("wrist"):
				_bones["hand_" + side] = bone_index
			elif normalized_bone_name.contains("thigh") or normalized_bone_name.contains("upleg"):
				_bones["thigh_" + side] = bone_index
			elif normalized_bone_name.contains("calf") or normalized_bone_name.contains("shin") or normalized_bone_name.contains("lowerleg") or normalized_bone_name.ends_with("leg"):
				_bones["calf_" + side] = bone_index
			elif normalized_bone_name.contains("foot") or normalized_bone_name.contains("ankle"):
				_bones["foot_" + side] = bone_index


func _side(bone_name_value: String) -> String:
	if bone_name_value.contains("left") or bone_name_value.ends_with("l"):
		return "left"
	if bone_name_value.contains("right") or bone_name_value.ends_with("r"):
		return "right"
	return ""


func _process(delta: float) -> void:
	if not is_instance_valid(_skeleton) or not is_instance_valid(_actor):
		return
	_life_time += delta
	_accumulator += delta
	_step = _get_step()
	if _accumulator < _step:
		return
	var dt := minf(_accumulator, 0.20)
	_accumulator = 0.0
	_update_action(dt)
	_apply_motion(dt)
	_motion_update_count += 1
	set_meta("motion_layer_update_count", _motion_update_count)
	set_meta("motion_layer_current_action", _action_name)
	set_meta("motion_layer_completed_action_count", _action_count)


func _get_step() -> float:
	match str(_actor.get_meta("worker_lod_tier", "near")):
		"mid":
			return MID_STEP
		"far":
			return FAR_STEP
		"distant":
			return DISTANT_STEP
		_:
			return NEAR_STEP


func _update_action(delta: float) -> void:
	var state: String = str(_actor.call("get_action_state"))
	var social := str(_actor.get_meta("worker_social_state", ""))
	var is_walking := state.begins_with("walking") or state == "carrying_material_to_site"
	var is_talking := state == "discussing" or social == "discussing_with_colleague"
	if is_walking:
		var actual_speed := float(_actor.get("_measured_walk_speed"))
		_walking_phase += delta * clampf(actual_speed, 0.35, 2.8) * 4.25
		_action_name = "walking"
		_action_time = 0.0
		_was_walking = true
		return
	if _was_walking:
		_action_name = "none"
		_action_time = _action_duration
		_was_walking = false
	if is_talking:
		_talk_phase += delta
		if not TALK_ACTIONS.has(_action_name):
			_start_random_action(true)
		_action_time += delta
		if _action_time >= _action_duration:
			_start_random_action(true)
		return
	_action_time += delta
	if _action_time >= _action_duration:
		_start_random_action(false)


func get_action_catalog() -> PackedStringArray:
	var catalog := PackedStringArray()
	for action_name in IDLE_ACTIONS:
		catalog.append(str(action_name))
	for action_name in TALK_ACTIONS:
		catalog.append(str(action_name))
	return catalog


func get_current_action() -> String:
	return _action_name


func get_motion_update_count() -> int:
	return _motion_update_count


func get_action_count() -> int:
	return _action_count


func request_action(action_name: String, duration_seconds: float = -1.0) -> bool:
	if not IDLE_ACTIONS.has(action_name) and not TALK_ACTIONS.has(action_name):
		return false
	_start_random_action(TALK_ACTIONS.has(action_name), action_name, duration_seconds)
	return true


func _start_random_action(talking: bool, requested_action: String = "", requested_duration: float = -1.0) -> void:
	var choices: Array = TALK_ACTIONS if talking else IDLE_ACTIONS
	var selected := requested_action
	if selected.is_empty():
		var available: Array = []
		for candidate in choices:
			if not _recent_actions.has(str(candidate)):
				available.append(candidate)
		if available.is_empty():
			available = choices.duplicate()
		selected = str(available[_rng.randi_range(0, available.size() - 1)])
	_action_name = selected
	_action_time = 0.0
	var minimum_duration := 1.10 if not talking else 0.75
	var maximum_duration := 2.80 if not talking else 1.75
	_action_duration = _rng.randf_range(minimum_duration, maximum_duration)
	if requested_duration > 0.0:
		_action_duration = maxf(requested_duration, 0.35)
	_action_strength = _rng.randf_range(0.70, 1.0)
	_look_target = 0.0
	match _action_name:
		"look_left", "look_over_shoulder", "look_at_colleague":
			_look_target = _rng.randf_range(0.24, 0.50)
		"look_right":
			_look_target = -_rng.randf_range(0.24, 0.50)
		"glance_down", "inspect_ground", "crouch_inspect", "squat_inspect", "reach_down":
			_look_target = _rng.randf_range(-0.12, 0.12)
		"look_up", "look_far_distance":
			_look_target = _rng.randf_range(-0.08, 0.08)
	_smoothed_look_direction = _smoothed_look_direction if not _look_target == 0.0 else 0.0
	_recent_actions.append(_action_name)
	while _recent_actions.size() > 4:
		_recent_actions.pop_front()
	_action_count += 1
	set_meta("motion_layer_last_action", _action_name)


func _apply_motion(delta: float) -> void:
	var overlays: Dictionary = {}
	var state: String = str(_actor.call("get_action_state"))
	var walking := state.begins_with("walking") or state == "carrying_material_to_site"
	var talking := state == "discussing" or str(_actor.get_meta("worker_social_state", "")) == "discussing_with_colleague"
	var action_weight := sin(clampf(_action_time / maxf(_action_duration, 0.01), 0.0, 1.0) * PI)
	action_weight = maxf(action_weight, 0.0) * _action_strength
	_smoothed_look_direction = lerpf(_smoothed_look_direction, _look_target, clampf(delta * 3.6, 0.0, 1.0))

	# Subtle breathing and posture variation are always present.
	var breath := sin(_life_time * 1.65 + float(_worker_index) * 0.37)
	_add(overlays, "spine", Vector3(0.018 * breath, 0.0, 0.012 * sin(_life_time * 0.83 + _worker_index)))
	_add(overlays, "hips", Vector3(0.0, 0.0, 0.012 * sin(_life_time * 0.72 + _worker_index * 0.7)))

	if walking:
		var gait := sin(_walking_phase)
		var opposite_gait := sin(_walking_phase + PI)
		_add(overlays, "spine", Vector3(0.025, 0.0, 0.035 * gait))
		_add(overlays, "neck", Vector3(0.0, 0.025 * sin(_life_time * 0.8 + _worker_index), 0.0))
		_add(overlays, "head", Vector3(0.0, -0.018 * gait, -0.012 * gait))
		_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.055 * gait))
		_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.055 * gait))
		_add(overlays, "lowerarm_left", Vector3(0.0, 0.0, 0.018 * gait))
		_add(overlays, "lowerarm_right", Vector3(0.0, 0.0, -0.018 * gait))
		_add(overlays, "thigh_left", Vector3(0.018 * gait, 0.0, 0.0))
		_add(overlays, "thigh_right", Vector3(0.018 * opposite_gait, 0.0, 0.0))
	else:
		var head_scan := _smoothed_look_direction * action_weight
		_add(overlays, "neck", Vector3(0.035 * sin(_life_time * 0.61), head_scan, 0.0))
		_add(overlays, "head", Vector3(-0.025 * sin(_life_time * 0.74), head_scan * 0.72, 0.0))
		_add(overlays, "hips", Vector3(0.0, 0.0, 0.018 * sin(_life_time * 0.91 + _worker_index) + 0.025 * action_weight))
		if talking:
			var gesture := sin(_talk_phase * 3.2) * 0.16
			_add(overlays, "upperarm_left", Vector3(gesture * 0.35, 0.0, 0.10 + absf(gesture)))
			_add(overlays, "lowerarm_left", Vector3(-0.10, 0.0, -0.12))
			_add(overlays, "upperarm_right", Vector3(-gesture * 0.30, 0.0, -0.10 - absf(gesture)))
			_add(overlays, "lowerarm_right", Vector3(-0.12, 0.0, 0.12))
			match _action_name:
				"talk_nod":
					_add(overlays, "neck", Vector3(0.12 * action_weight, 0.0, 0.0))
					_add(overlays, "head", Vector3(0.08 * action_weight, 0.0, 0.0))
				"talk_point":
					_add(overlays, "upperarm_right", Vector3(-0.12 * action_weight, 0.0, -0.38 * action_weight))
				"talk_open_hand", "talk_explain":
					_add(overlays, "upperarm_left", Vector3(-0.12 * action_weight, 0.0, 0.25 * action_weight))
				"talk_shrug":
					_add(overlays, "shoulder_left", Vector3(-0.12 * action_weight, 0.0, 0.0))
					_add(overlays, "shoulder_right", Vector3(-0.12 * action_weight, 0.0, 0.0))
				"talk_lean_in":
					_add(overlays, "spine", Vector3(0.10 * action_weight, 0.0, 0.0))
		else:
			var turn := _motion_direction * action_weight
			var bend := action_weight * 0.23
			match _action_name:
				"small_nod":
					_add(overlays, "neck", Vector3(0.13 * action_weight, 0.0, 0.0))
					_add(overlays, "head", Vector3(0.09 * action_weight, 0.0, 0.0))
				"shoulder_roll":
					_add(overlays, "shoulder_left", Vector3(0.0, 0.0, 0.13 * action_weight))
					_add(overlays, "shoulder_right", Vector3(0.0, 0.0, -0.13 * action_weight))
					_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.07 * action_weight))
					_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.07 * action_weight))
				"weight_shift", "ankle_shift":
					_add(overlays, "hips", Vector3(0.0, 0.0, 0.055 * action_weight))
					_add(overlays, "spine", Vector3(0.0, 0.0, -0.035 * action_weight))
					_add(overlays, "thigh_left", Vector3(0.045 * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_right", Vector3(-0.025 * action_weight, 0.0, 0.0))
					_add(overlays, "foot_left", Vector3(-0.035 * action_weight, 0.0, 0.0))
				"hand_gesture_left":
					_add(overlays, "upperarm_left", Vector3(-0.12 * action_weight, 0.0, 0.28 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.18 * action_weight, 0.0, -0.22 * action_weight))
					_add(overlays, "hand_left", Vector3(0.0, 0.0, 0.10 * action_weight))
				"hand_gesture_right":
					_add(overlays, "upperarm_right", Vector3(-0.12 * action_weight, 0.0, -0.28 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.18 * action_weight, 0.0, 0.22 * action_weight))
					_add(overlays, "hand_right", Vector3(0.0, 0.0, -0.10 * action_weight))
				"adjust_glove", "adjust_sleeve", "check_wrist":
					_add(overlays, "upperarm_left", Vector3(-0.25 * action_weight, 0.0, 0.18 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.48 * action_weight, 0.0, -0.18 * action_weight))
					_add(overlays, "upperarm_right", Vector3(-0.12 * action_weight, 0.0, -0.08 * action_weight))
					_add(overlays, "head", Vector3(0.18 * action_weight, 0.0, 0.0))
				"scratch_head":
					_add(overlays, "upperarm_right", Vector3(-0.68 * action_weight, 0.0, -0.18 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.82 * action_weight, 0.0, 0.10 * action_weight))
				"brush_shoulder":
					_add(overlays, "upperarm_left", Vector3(-0.52 * action_weight, 0.0, 0.28 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.58 * action_weight, 0.0, -0.10 * action_weight))
				"inspect_ground", "glance_down":
					_add(overlays, "spine", Vector3(bend * 0.35, 0.0, 0.0))
					_add(overlays, "neck", Vector3(0.16 * action_weight, 0.0, 0.0))
				"bend_to_inspect":
					_add(overlays, "hips", Vector3(bend * 0.62, 0.0, 0.0))
					_add(overlays, "spine", Vector3(bend, 0.0, 0.0))
					_add(overlays, "neck", Vector3(0.12 * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_left", Vector3(-0.08 * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_right", Vector3(-0.08 * action_weight, 0.0, 0.0))
					_add(overlays, "upperarm_left", Vector3(-0.18 * action_weight, 0.0, 0.16 * action_weight))
					_add(overlays, "upperarm_right", Vector3(-0.18 * action_weight, 0.0, -0.16 * action_weight))
				"crouch_inspect", "squat_inspect":
					var squat_depth := 0.38 if _action_name == "crouch_inspect" else 0.55
					_add(overlays, "hips", Vector3(-0.16 * action_weight, 0.0, 0.0))
					_add(overlays, "spine", Vector3(0.14 * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_left", Vector3(-squat_depth * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_right", Vector3(-squat_depth * action_weight, 0.0, 0.0))
					_add(overlays, "calf_left", Vector3(squat_depth * 0.72 * action_weight, 0.0, 0.0))
					_add(overlays, "calf_right", Vector3(squat_depth * 0.72 * action_weight, 0.0, 0.0))
					_add(overlays, "foot_left", Vector3(-0.08 * action_weight, 0.0, 0.0))
					_add(overlays, "foot_right", Vector3(-0.08 * action_weight, 0.0, 0.0))
				"reach_down":
					_add(overlays, "hips", Vector3(0.10 * action_weight, 0.0, 0.0))
					_add(overlays, "spine", Vector3(0.24 * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_left", Vector3(-0.10 * action_weight, 0.0, 0.0))
					_add(overlays, "thigh_right", Vector3(-0.10 * action_weight, 0.0, 0.0))
					_add(overlays, "upperarm_right", Vector3(-0.50 * action_weight, 0.0, -0.16 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.40 * action_weight, 0.0, 0.06 * action_weight))
				"turn_body", "look_over_shoulder":
					_add(overlays, "hips", Vector3(0.0, turn * 0.08, 0.0))
					_add(overlays, "spine", Vector3(0.0, turn * 0.16, 0.0))
					_add(overlays, "neck", Vector3(0.0, turn * 0.22, 0.0))
				"look_at_colleague":
					_add(overlays, "neck", Vector3(0.0, turn * 0.42, 0.0))
					_add(overlays, "head", Vector3(0.0, turn * 0.28, 0.0))
				"look_up", "look_far_distance":
					_add(overlays, "neck", Vector3(-0.14 * action_weight, 0.0, 0.0))
					_add(overlays, "head", Vector3(-0.10 * action_weight, 0.0, 0.0))
				"foot_adjust":
					_add(overlays, "thigh_right", Vector3(-0.12 * action_weight, 0.0, 0.0))
					_add(overlays, "calf_right", Vector3(0.18 * action_weight, 0.0, 0.0))
					_add(overlays, "foot_right", Vector3(-0.12 * action_weight, 0.0, 0.0))
				"hands_on_hips", "fold_arms":
					_add(overlays, "upperarm_left", Vector3(-0.18 * action_weight, 0.0, 0.34 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.34 * action_weight, 0.0, -0.28 * action_weight))
					_add(overlays, "upperarm_right", Vector3(-0.18 * action_weight, 0.0, -0.34 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.34 * action_weight, 0.0, 0.28 * action_weight))
				"point_outward":
					_add(overlays, "upperarm_right", Vector3(-0.18 * action_weight, 0.0, -0.52 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.10 * action_weight, 0.0, 0.04 * action_weight))
				"stretch_back", "brief_stretch":
					_add(overlays, "spine", Vector3(-0.13 * action_weight, 0.0, 0.0))
					_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.20 * action_weight))
					_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.20 * action_weight))
				"relax_arms":
					_add(overlays, "upperarm_left", Vector3(0.08 * action_weight, 0.0, 0.10 * action_weight))
					_add(overlays, "upperarm_right", Vector3(0.08 * action_weight, 0.0, -0.10 * action_weight))
				"reset_posture":
					_add(overlays, "spine", Vector3(-0.04 * action_weight, 0.0, 0.0))
					_add(overlays, "hips", Vector3(0.0, 0.0, -0.04 * action_weight))
				"talk_explain", "talk_gesture_left", "talk_gesture_right", "talk_open_hand", "talk_point":
					_add(overlays, "head", Vector3(0.0, turn * 0.06, 0.0))

	_apply_overlays(overlays)


func _add(overlays: Dictionary, key: String, euler: Vector3) -> void:
	if not _bones.has(key):
		return
	var q := Quaternion(Vector3.RIGHT, euler.x) * Quaternion(Vector3.UP, euler.y) * Quaternion(Vector3.BACK, euler.z)
	if overlays.has(key):
		var existing: Quaternion = overlays[key]
		overlays[key] = existing * q
	else:
		overlays[key] = q


func _apply_overlays(overlays: Dictionary) -> void:
	for key in _last_overlay.keys():
		if not _bones.has(key):
			continue
		var index := int(_bones[key])
		var current := _skeleton.get_bone_pose_rotation(index)
		var previous: Quaternion = _last_overlay[key]
		_skeleton.set_bone_pose_rotation(index, current * previous.inverse())
	for key in overlays.keys():
		var index := int(_bones[key])
		var base := _skeleton.get_bone_pose_rotation(index)
		var overlay: Quaternion = overlays[key]
		_skeleton.set_bone_pose_rotation(index, base * overlay)
	_last_overlay = overlays.duplicate()
