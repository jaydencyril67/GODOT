extends Node
## Lightweight additive human-motion layer. Runs after the actor's manually
## advanced native clip, so it enriches rather than replaces the source rig.
## Only a small set of upper-body bones is touched; no per-frame allocations
## or scene nodes are created during motion updates.

const NEAR_STEP := 1.0 / 30.0
const MID_STEP := 1.0 / 20.0
const FAR_STEP := 1.0 / 12.0
const DISTANT_STEP := 1.0 / 6.0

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


func bind(skeleton: Skeleton3D, worker_index: int) -> void:
	_skeleton = skeleton
	_actor = get_parent() as CharacterBody3D
	_worker_index = worker_index
	# Actor priority is 250; run after its manual AnimationPlayer advance so
	# additive poses are applied to the freshly evaluated native pose.
	set_process_priority(251)
	_rng.seed = int(worker_index + 1) * 92821 + 417
	_cache_bones()
	set_process(is_instance_valid(_skeleton))
	set_meta("motion_layer_bone_count", _bones.size())
	set_meta("motion_layer_individual_seed", _rng.seed)


func _cache_bones() -> void:
	_bones.clear()
	if not is_instance_valid(_skeleton):
		return
	for i in range(_skeleton.get_bone_count()):
		var raw := str(_skeleton.get_bone_name(i)).to_lower()
		var normalized_bone_name := raw.replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "")
		if (normalized_bone_name.contains("head") and not _bones.has("head")):
			_bones["head"] = i
		elif normalized_bone_name.contains("neck") and not _bones.has("neck"):
			_bones["neck"] = i
		elif normalized_bone_name.contains("spine") and not _bones.has("spine"):
			_bones["spine"] = i
		elif (normalized_bone_name.contains("hips") or normalized_bone_name.ends_with("pelvis")) and not _bones.has("hips"):
			_bones["hips"] = i
		elif _side(normalized_bone_name) != "":
			var side := _side(normalized_bone_name)
			if normalized_bone_name.contains("upperarm") or normalized_bone_name.ends_with("leftarm") or normalized_bone_name.ends_with("rightarm") or normalized_bone_name.ends_with("arml") or normalized_bone_name.ends_with("armr"):
				_bones["upperarm_" + side] = i
			elif normalized_bone_name.contains("lowerarm") or normalized_bone_name.contains("forearm"):
				_bones["lowerarm_" + side] = i
			elif normalized_bone_name.contains("hand") or normalized_bone_name.contains("wrist"):
				_bones["hand_" + side] = i


func _side(bone_name: String) -> String:
	if bone_name.contains("left") or bone_name.ends_with("l"):
		return "left"
	if bone_name.contains("right") or bone_name.ends_with("r"):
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
		_walking_phase += delta * clampf(float(_actor.get_meta("worker_measured_walk_speed", 1.0)), 0.5, 1.8)
		_action_name = "walking"
		return
	if is_talking:
		_talk_phase += delta
		if _action_name not in ["talk_gesture_left", "talk_gesture_right", "talk_nod"]:
			_start_random_action(true)
		_action_time += delta
		if _action_time >= _action_duration:
			_start_random_action(true)
		return

	_action_time += delta
	if _action_time >= _action_duration:
		_start_random_action(false)


func _start_random_action(talking: bool) -> void:
	var choices: Array[String] = [
		"look_left", "look_right", "glance_down", "small_nod",
		"shoulder_roll", "weight_shift", "hand_gesture_left",
		"hand_gesture_right", "adjust_glove", "scratch_head",
		"brush_shoulder", "inspect_ground", "look_over_shoulder",
		"bend_to_inspect", "stretch_back", "hands_on_hips", "look_up"
	]
	if talking:
		choices = ["talk_gesture_left", "talk_gesture_right", "talk_nod", "talk_explain"]
	_action_name = choices[_rng.randi_range(0, choices.size() - 1)]
	_action_time = 0.0
	_action_duration = _rng.randf_range(1.05, 2.65) if not talking else _rng.randf_range(0.8, 1.65)
	_action_strength = _rng.randf_range(0.72, 1.0)
	_look_target = 0.0
	match _action_name:
		"look_left", "look_over_shoulder":
			_look_target = _rng.randf_range(0.24, 0.48)
		"look_right":
			_look_target = -_rng.randf_range(0.24, 0.48)
		"glance_down", "inspect_ground":
			_look_target = _rng.randf_range(-0.10, 0.10)
		"look_up":
			_look_target = _rng.randf_range(-0.08, 0.08)


func _apply_motion(_delta: float) -> void:
	var overlays: Dictionary = {}
	var state: String = str(_actor.call("get_action_state"))
	var walking := state.begins_with("walking") or state == "carrying_material_to_site"
	var talking := state == "discussing" or str(_actor.get_meta("worker_social_state", "")) == "discussing_with_colleague"
	var action_weight := sin(clampf(_action_time / maxf(_action_duration, 0.01), 0.0, 1.0) * PI)
	action_weight = maxf(action_weight, 0.0) * _action_strength

	# Natural breathing and posture are always present, including while idle.
	_add(overlays, "spine", Vector3(0.018 * sin(_life_time * 1.7 + _worker_index), 0.0, 0.012 * sin(_life_time * 0.83)))
	_add(overlays, "hips", Vector3(0.0, 0.0, 0.012 * sin(_life_time * 0.72 + _worker_index * 0.7)))

	if walking:
		var gait := sin(_walking_phase * 5.4 + float(_worker_index) * 0.6)
		_add(overlays, "spine", Vector3(0.025, 0.0, 0.035 * gait))
		_add(overlays, "neck", Vector3(0.0, 0.025 * sin(_life_time * 0.8 + _worker_index), 0.0))
		_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.055 * gait))
		_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.055 * gait))
	else:
		var head_scan := lerpf(0.0, _look_target, action_weight)
		_add(overlays, "neck", Vector3(0.035 * sin(_life_time * 0.61), head_scan, 0.0))
		_add(overlays, "head", Vector3(-0.025 * sin(_life_time * 0.74), head_scan * 0.72, 0.0))
		_add(overlays, "hips", Vector3(0.0, 0.0, 0.018 * sin(_life_time * 0.91 + _worker_index) + 0.025 * action_weight))
		if talking:
			var gesture := sin(_talk_phase * 3.2) * 0.16
			_add(overlays, "upperarm_left", Vector3(gesture * 0.35, 0.0, 0.10 + absf(gesture)))
			_add(overlays, "lowerarm_left", Vector3(-0.10, 0.0, -0.12))
			_add(overlays, "upperarm_right", Vector3(-gesture * 0.30, 0.0, -0.10 - absf(gesture)))
			_add(overlays, "lowerarm_right", Vector3(-0.12, 0.0, 0.12))
		else:
			match _action_name:
				"small_nod", "talk_nod":
					_add(overlays, "neck", Vector3(0.13 * action_weight, 0.0, 0.0))
					_add(overlays, "head", Vector3(0.09 * action_weight, 0.0, 0.0))
				"shoulder_roll":
					_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.13 * action_weight))
					_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.13 * action_weight))
				"weight_shift":
					_add(overlays, "hips", Vector3(0.0, 0.0, 0.055 * action_weight))
					_add(overlays, "spine", Vector3(0.0, 0.0, -0.035 * action_weight))
				"hand_gesture_left", "talk_gesture_left", "talk_explain":
					_add(overlays, "upperarm_left", Vector3(-0.12 * action_weight, 0.0, 0.28 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.18 * action_weight, 0.0, -0.22 * action_weight))
					_add(overlays, "hand_left", Vector3(0.0, 0.0, 0.10 * action_weight))
				"hand_gesture_right", "talk_gesture_right":
					_add(overlays, "upperarm_right", Vector3(-0.12 * action_weight, 0.0, -0.28 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.18 * action_weight, 0.0, 0.22 * action_weight))
					_add(overlays, "hand_right", Vector3(0.0, 0.0, -0.10 * action_weight))
				"adjust_glove":
					_add(overlays, "upperarm_left", Vector3(-0.25 * action_weight, 0.0, 0.18 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.48 * action_weight, 0.0, -0.18 * action_weight))
					_add(overlays, "upperarm_right", Vector3(-0.12 * action_weight, 0.0, -0.08 * action_weight))
				"scratch_head":
					_add(overlays, "upperarm_right", Vector3(-0.68 * action_weight, 0.0, -0.18 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.82 * action_weight, 0.0, 0.10 * action_weight))
				"brush_shoulder":
					_add(overlays, "upperarm_left", Vector3(-0.52 * action_weight, 0.0, 0.28 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.58 * action_weight, 0.0, -0.10 * action_weight))
				"inspect_ground":
					_add(overlays, "spine", Vector3(0.10 * action_weight, 0.0, 0.0))
					_add(overlays, "neck", Vector3(0.16 * action_weight, 0.0, 0.0))
				"bend_to_inspect":
					_add(overlays, "hips", Vector3(0.16 * action_weight, 0.0, 0.0))
					_add(overlays, "spine", Vector3(0.28 * action_weight, 0.0, 0.0))
					_add(overlays, "neck", Vector3(0.12 * action_weight, 0.0, 0.0))
					_add(overlays, "upperarm_left", Vector3(-0.18 * action_weight, 0.0, 0.16 * action_weight))
					_add(overlays, "upperarm_right", Vector3(-0.18 * action_weight, 0.0, -0.16 * action_weight))
				"stretch_back":
					_add(overlays, "spine", Vector3(-0.13 * action_weight, 0.0, 0.0))
					_add(overlays, "upperarm_left", Vector3(0.0, 0.0, 0.20 * action_weight))
					_add(overlays, "upperarm_right", Vector3(0.0, 0.0, -0.20 * action_weight))
				"hands_on_hips":
					_add(overlays, "upperarm_left", Vector3(-0.18 * action_weight, 0.0, 0.34 * action_weight))
					_add(overlays, "lowerarm_left", Vector3(-0.34 * action_weight, 0.0, -0.28 * action_weight))
					_add(overlays, "upperarm_right", Vector3(-0.18 * action_weight, 0.0, -0.34 * action_weight))
					_add(overlays, "lowerarm_right", Vector3(-0.34 * action_weight, 0.0, 0.28 * action_weight))
				"look_up":
					_add(overlays, "neck", Vector3(-0.16 * action_weight, 0.0, 0.0))
					_add(overlays, "head", Vector3(-0.12 * action_weight, 0.0, 0.0))
				"look_over_shoulder":
					_add(overlays, "spine", Vector3(0.0, _look_target * 0.22 * action_weight, 0.0))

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
