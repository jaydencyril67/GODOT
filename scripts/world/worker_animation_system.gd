extends RefCounted
## Shared native-clip playback controller with a lightweight, per-worker natural-motion layer.
## The imported animation remains the primary pose. Secondary motion is applied after
## each manual advance and restored before the next one, so it never accumulates or
## restarts the underlying walk/idle/talking clips.

const DEFAULT_TRANSITION_BLEND_SECONDS := 0.20
const MOTION_ENGINE_VERSION := "natural_motion_2"
const IDLE_ACTIONS := [
	"look_around",
	"look_over_shoulder",
	"weight_shift",
	"inspect_bend",
	"stretch",
	"head_scratch",
	"shoulder_roll",
	"arm_adjust"
]
const MOTION_ACTIONS := [
	"look_around",
	"look_over_shoulder",
	"weight_shift",
	"inspect_bend",
	"stretch",
	"head_scratch",
	"shoulder_roll",
	"arm_adjust",
	"talk_gesture",
	"talk_shrug"
]

var _animation_player: AnimationPlayer
var _skeleton: Skeleton3D
var _active_animation_name := ""
var _requested_animation_name := ""
var _motion_context := "none"
var _transition_count := 0
var _last_blend_seconds := 0.0
var _motion_rng := RandomNumberGenerator.new()
var _motion_seed := 0
var _motion_clock := 0.0
var _motion_phase_offset := 0.0
var _motion_action := ""
var _motion_action_elapsed := 0.0
var _motion_action_duration := 0.0
var _motion_action_cooldown := 0.65
var _motion_direction := 1.0
var _talk_gesture_cooldown := 0.45
var _recent_actions: Array[String] = []
var _bone_indices: Dictionary = {}
var _overlay_base_rotations: Dictionary = {}
var _overlay_base_positions: Dictionary = {}
var _motion_update_count := 0
var _motion_action_count := 0
var _last_motion_action := ""


static func prepare_locomotion_clips(animation_player: AnimationPlayer, imported_scale: float = 1.0) -> Dictionary:
	var names := PackedStringArray()
	var speeds: Dictionary = {}
	var count := 0
	var track_count := 0
	if not is_instance_valid(animation_player):
		return {"normalized_clip_count": 0, "root_motion_track_count": 0, "normalized_clip_names": names, "native_clip_speeds": speeds}
	var locomotion_keys := ["walk_loop", "walk_formal_loop", "walk_carry_loop", "push_loop"]
	for animation_name in animation_player.get_animation_list():
		var short_name := _short_name(animation_name).to_lower()
		# Godot's GLB importer removes "_loop" from several imported names.
		# Restore the canonical keys used by the worker actor and this controller.
		if short_name in ["push", "walk", "walk_carry", "walk_formal"]:
			short_name += "_loop"
		if not locomotion_keys.has(short_name):
			continue
		var animation := animation_player.get_animation(animation_name)
		if animation == null or animation.length <= 0.0:
			continue
		animation.loop_mode = Animation.LOOP_LINEAR
		for track_index in range(animation.get_track_count()):
			if animation.track_get_type(track_index) != Animation.TYPE_POSITION_3D:
				continue
			if not _is_root_translation_track(animation.track_get_path(track_index)):
				continue
			var key_count := animation.track_get_key_count(track_index)
			if key_count < 2:
				continue
			var first_value: Variant = animation.track_get_key_value(track_index, 0)
			var last_value: Variant = animation.track_get_key_value(track_index, key_count - 1)
			if not first_value is Vector3 or not last_value is Vector3:
				continue
			var delta: Vector3 = last_value - first_value
			delta.y = 0.0
			var native_speed := delta.length() / maxf(animation.length, 0.001) * maxf(imported_scale, 0.001)
			# Strip forward root motion. CharacterBody3D is the sole world-space mover.
			for key_index in range(key_count):
				animation.track_set_key_value(track_index, key_index, first_value)
			animation.set_meta("worker_root_motion_normalized", true)
			animation.set_meta("worker_native_root_motion_speed", native_speed)
			animation.set_meta("worker_root_motion_distance_metres", native_speed * animation.length)
			names.append(short_name)
			speeds[short_name] = native_speed
			count += 1
			track_count += 1
			break
	return {"normalized_clip_count": count, "root_motion_track_count": track_count, "normalized_clip_names": names, "native_clip_speeds": speeds}


func bind(animation_player: AnimationPlayer) -> void:
	_restore_pose_overlay()
	_animation_player = animation_player
	_skeleton = null
	_bone_indices.clear()
	_active_animation_name = ""
	_requested_animation_name = ""
	_motion_context = "none"
	_transition_count = 0
	_last_blend_seconds = 0.0
	_motion_action = ""
	_motion_action_elapsed = 0.0
	_recent_actions.clear()
	_overlay_base_rotations.clear()
	_overlay_base_positions.clear()
	_motion_update_count = 0
	_motion_action_count = 0
	_last_motion_action = ""
	_motion_rng.randomize()
	if is_instance_valid(_animation_player):
		_motion_seed = int(hash("%s:%s:%s" % [
			str(Time.get_ticks_usec()),
			str(_animation_player.get_instance_id()),
			str(randi())
		]))
		_motion_rng.seed = _motion_seed
		_motion_phase_offset = _motion_rng.randf_range(0.0, TAU)
		_motion_action_cooldown = _motion_rng.randf_range(0.25, 1.05)
		_talk_gesture_cooldown = _motion_rng.randf_range(0.35, 0.95)
		_skeleton = _find_skeleton(_animation_player.get_parent())
		_cache_skeleton_bones()
		_animation_player.active = true
		_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func play_clip(animation_name: String, playback_speed: float = 1.0, blend_seconds: float = DEFAULT_TRANSITION_BLEND_SECONDS) -> bool:
	if not is_instance_valid(_animation_player) or animation_name.is_empty() or not _animation_player.has_animation(animation_name):
		return false
	_animation_player.active = true
	_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var speed := maxf(playback_speed, 0.01)
	var next_context := _classify_motion_context(animation_name)
	if _requested_animation_name != animation_name:
		_restore_pose_overlay()
		_requested_animation_name = animation_name
		if next_context != _motion_context:
			_motion_action = ""
			_motion_action_elapsed = 0.0
			_motion_action_cooldown = _motion_rng.randf_range(0.25, 1.05)
			_talk_gesture_cooldown = _motion_rng.randf_range(0.35, 0.95)
		_motion_context = next_context
	if _active_animation_name == animation_name and _animation_player.is_playing():
		_animation_player.speed_scale = speed
		return true
	var blend := 0.0
	if not _active_animation_name.is_empty():
		blend = DEFAULT_TRANSITION_BLEND_SECONDS if blend_seconds < 0.0 else blend_seconds
	_animation_player.play(animation_name, blend, speed)
	_active_animation_name = animation_name
	_last_blend_seconds = blend
	_transition_count += 1
	return true


func advance(delta: float) -> void:
	if not is_instance_valid(_animation_player) or delta <= 0.0:
		return
	# Remove only the previous frame's additive pose before the imported clip
	# advances. Bones not keyed by the clip therefore cannot drift over time.
	_restore_pose_overlay()
	if _animation_player.is_playing():
		_animation_player.advance(delta)
	if not is_instance_valid(_skeleton):
		return
	_motion_clock += delta
	match _motion_context:
		"idle":
			_update_idle_motion(delta)
		"talk":
			_update_talking_motion(delta)
		"locomotion":
			_apply_locomotion_overlay()
	_motion_update_count += 1


func stop() -> void:
	_restore_pose_overlay()
	if is_instance_valid(_animation_player):
		_animation_player.stop()
	_active_animation_name = ""
	_requested_animation_name = ""
	_motion_context = "none"
	_motion_action = ""
	_motion_action_elapsed = 0.0


func get_active_animation_name() -> String:
	return _active_animation_name


func get_transition_count() -> int:
	return _transition_count


func get_last_blend_seconds() -> float:
	return _last_blend_seconds


func get_motion_action_catalog() -> PackedStringArray:
	var result := PackedStringArray()
	for action_name in MOTION_ACTIONS:
		result.append(str(action_name))
	return result


func get_motion_seed() -> int:
	return _motion_seed


func get_current_motion() -> String:
	return _motion_action


func get_motion_update_count() -> int:
	return _motion_update_count


func get_motion_action_count() -> int:
	return _motion_action_count


func get_last_motion_action() -> String:
	return _last_motion_action


## Allows a higher-level worker task or interaction to request a natural body
## action without replacing the actor's locomotion or social state machine.
func request_motion(action_name: String, duration_seconds: float = -1.0) -> bool:
	if not MOTION_ACTIONS.has(action_name):
		return false
	if _motion_context not in ["idle", "talk"]:
		return false
	_begin_motion_action(action_name, duration_seconds)
	return true


func _update_idle_motion(delta: float) -> void:
	_apply_idle_baseline()
	_motion_action_cooldown = maxf(_motion_action_cooldown - delta, 0.0)
	if _motion_action.is_empty():
		if _motion_action_cooldown <= 0.0:
			_begin_motion_action(_choose_idle_action())
		return
	_motion_action_elapsed += delta
	var progress := clampf(_motion_action_elapsed / maxf(_motion_action_duration, 0.01), 0.0, 1.0)
	_apply_motion_action(_motion_action, progress)
	if progress >= 1.0:
		_motion_action = ""
		_motion_action_elapsed = 0.0
		_motion_action_cooldown = _motion_rng.randf_range(0.45, 1.55)


func _update_talking_motion(delta: float) -> void:
	_apply_idle_baseline()
	_talk_gesture_cooldown = maxf(_talk_gesture_cooldown - delta, 0.0)
	if _motion_action.is_empty():
		if _talk_gesture_cooldown <= 0.0:
			var gesture := "talk_gesture" if _motion_rng.randf() < 0.72 else "talk_shrug"
			_begin_motion_action(gesture, _motion_rng.randf_range(0.65, 1.20))
		return
	_motion_action_elapsed += delta
	var progress := clampf(_motion_action_elapsed / maxf(_motion_action_duration, 0.01), 0.0, 1.0)
	_apply_motion_action(_motion_action, progress)
	if progress >= 1.0:
		_motion_action = ""
		_motion_action_elapsed = 0.0
		_talk_gesture_cooldown = _motion_rng.randf_range(0.55, 1.65)


func _choose_idle_action() -> String:
	var selected := str(IDLE_ACTIONS[_motion_rng.randi_range(0, IDLE_ACTIONS.size() - 1)])
	for attempt in range(8):
		var candidate := str(IDLE_ACTIONS[_motion_rng.randi_range(0, IDLE_ACTIONS.size() - 1)])
		if not _recent_actions.has(candidate):
			selected = candidate
			break
	_remember_action(selected)
	return selected


func _begin_motion_action(action_name: String, duration_seconds: float = -1.0) -> void:
	if not MOTION_ACTIONS.has(action_name):
		return
	_motion_action = action_name
	_motion_action_elapsed = 0.0
	var default_duration := _motion_rng.randf_range(1.05, 2.15)
	if action_name == "inspect_bend":
		default_duration = _motion_rng.randf_range(1.45, 2.45)
	elif action_name in ["stretch", "head_scratch"]:
		default_duration = _motion_rng.randf_range(1.15, 1.95)
	elif action_name in ["talk_gesture", "talk_shrug"]:
		default_duration = _motion_rng.randf_range(0.65, 1.20)
	_motion_action_duration = maxf(duration_seconds, 0.35) if duration_seconds > 0.0 else default_duration
	_motion_direction = -1.0 if _motion_rng.randf() < 0.5 else 1.0
	_motion_action_count += 1
	_last_motion_action = action_name
	_remember_action(action_name)


func _remember_action(action_name: String) -> void:
	_recent_actions.append(action_name)
	while _recent_actions.size() > 3:
		_recent_actions.pop_front()


func _apply_idle_baseline() -> void:
	var breath := sin(_motion_clock * 1.35 + _motion_phase_offset) * 0.010
	var gaze := sin(_motion_clock * 0.47 + _motion_phase_offset * 0.73) * 0.075
	_rotate_bone("spine", Vector3.RIGHT, breath)
	_rotate_bone("neck", Vector3.UP, gaze * 0.55)
	_rotate_bone("head", Vector3.UP, gaze)


func _apply_locomotion_overlay() -> void:
	var stride_phase := _motion_clock * 5.8 + _motion_phase_offset
	_rotate_bone("spine", Vector3.UP, sin(stride_phase) * 0.018)
	_rotate_bone("neck", Vector3.UP, -sin(stride_phase) * 0.025)
	_rotate_bone("head", Vector3.UP, -sin(stride_phase) * 0.035)


func _apply_motion_action(action_name: String, progress: float) -> void:
	var envelope := sin(PI * clampf(progress, 0.0, 1.0))
	var oscillation := sin(progress * TAU + _motion_phase_offset)
	match action_name:
		"look_around":
			_rotate_bone("neck", Vector3.UP, oscillation * 0.25 * envelope)
			_rotate_bone("head", Vector3.UP, oscillation * 0.34 * envelope)
			_rotate_bone("head", Vector3.RIGHT, sin(progress * TAU * 0.55) * 0.07 * envelope)
		"look_over_shoulder":
			_rotate_bone("spine", Vector3.UP, _motion_direction * 0.08 * envelope)
			_rotate_bone("neck", Vector3.UP, _motion_direction * 0.20 * envelope)
			_rotate_bone("head", Vector3.UP, _motion_direction * 0.42 * envelope)
		"weight_shift":
			_rotate_bone("hips", Vector3.FORWARD, oscillation * 0.055 * envelope)
			_rotate_bone("spine", Vector3.FORWARD, -oscillation * 0.035 * envelope)
			_rotate_bone("thigh_left", Vector3.RIGHT, maxf(oscillation, 0.0) * 0.07 * envelope)
			_rotate_bone("thigh_right", Vector3.RIGHT, maxf(-oscillation, 0.0) * 0.07 * envelope)
			_offset_bone("hips", Vector3(_motion_direction * 0.018 * envelope, 0.0, 0.0))
		"inspect_bend":
			var bend := 0.31 * envelope
			_rotate_bone("hips", Vector3.RIGHT, bend * 0.48)
			_rotate_bone("spine", Vector3.RIGHT, bend)
			_rotate_bone("neck", Vector3.RIGHT, -bend * 0.42)
			_rotate_bone("head", Vector3.RIGHT, -bend * 0.18)
			_rotate_bone("thigh_left", Vector3.RIGHT, -bend * 0.14)
			_rotate_bone("thigh_right", Vector3.RIGHT, -bend * 0.14)
			_rotate_bone("upperarm_left", Vector3.RIGHT, bend * 0.30)
			_rotate_bone("upperarm_right", Vector3.RIGHT, bend * 0.30)
		"stretch":
			_rotate_bone("shoulder_left", Vector3.RIGHT, -0.22 * envelope)
			_rotate_bone("shoulder_right", Vector3.RIGHT, -0.22 * envelope)
			_rotate_bone("upperarm_left", Vector3.BACK, 0.95 * envelope)
			_rotate_bone("upperarm_right", Vector3.BACK, -0.95 * envelope)
			_rotate_bone("lowerarm_left", Vector3.RIGHT, -0.30 * envelope)
			_rotate_bone("lowerarm_right", Vector3.RIGHT, -0.30 * envelope)
			_rotate_bone("spine", Vector3.RIGHT, -0.07 * envelope)
			_rotate_bone("neck", Vector3.RIGHT, 0.035 * envelope)
		"head_scratch":
			_rotate_bone("upperarm_right", Vector3.BACK, -0.92 * envelope)
			_rotate_bone("lowerarm_right", Vector3.RIGHT, -1.08 * envelope)
			_rotate_bone("head", Vector3.FORWARD, _motion_direction * 0.10 * envelope)
			_rotate_bone("neck", Vector3.FORWARD, _motion_direction * 0.07 * envelope)
		"shoulder_roll":
			_rotate_bone("shoulder_left", Vector3.RIGHT, oscillation * 0.12 * envelope)
			_rotate_bone("shoulder_right", Vector3.RIGHT, -oscillation * 0.12 * envelope)
			_rotate_bone("upperarm_left", Vector3.RIGHT, oscillation * 0.06 * envelope)
			_rotate_bone("upperarm_right", Vector3.RIGHT, -oscillation * 0.06 * envelope)
			_rotate_bone("neck", Vector3.RIGHT, -oscillation * 0.035 * envelope)
		"arm_adjust":
			_rotate_bone("upperarm_right", Vector3.UP, -0.32 * envelope)
			_rotate_bone("lowerarm_right", Vector3.RIGHT, -0.72 * envelope)
			_rotate_bone("upperarm_left", Vector3.UP, 0.12 * envelope)
			_rotate_bone("head", Vector3.UP, _motion_direction * 0.08 * envelope)
		"talk_gesture":
			_rotate_bone("upperarm_right", Vector3.BACK, -0.42 * envelope)
			_rotate_bone("lowerarm_right", Vector3.RIGHT, -0.52 * envelope)
			_rotate_bone("upperarm_left", Vector3.BACK, 0.16 * envelope)
			_rotate_bone("head", Vector3.RIGHT, oscillation * 0.035 * envelope)
		"talk_shrug":
			_rotate_bone("shoulder_left", Vector3.RIGHT, -0.15 * envelope)
			_rotate_bone("shoulder_right", Vector3.RIGHT, -0.15 * envelope)
			_rotate_bone("upperarm_left", Vector3.BACK, 0.34 * envelope)
			_rotate_bone("upperarm_right", Vector3.BACK, -0.34 * envelope)
			_rotate_bone("head", Vector3.FORWARD, _motion_direction * 0.08 * envelope)


func _rotate_bone(bone_key: String, axis: Vector3, angle: float) -> void:
	if not is_instance_valid(_skeleton) or not _bone_indices.has(bone_key) or absf(angle) <= 0.0001:
		return
	var bone_index := int(_bone_indices[bone_key])
	if not _overlay_base_rotations.has(bone_index):
		_overlay_base_rotations[bone_index] = _skeleton.get_bone_pose_rotation(bone_index)
	var normalized_axis := axis.normalized()
	if normalized_axis.length_squared() <= 0.0001:
		return
	var current_rotation := _skeleton.get_bone_pose_rotation(bone_index)
	_skeleton.set_bone_pose_rotation(bone_index, current_rotation * Quaternion(normalized_axis, angle))


func _offset_bone(bone_key: String, offset: Vector3) -> void:
	if not is_instance_valid(_skeleton) or not _bone_indices.has(bone_key) or offset.length_squared() <= 0.0000001:
		return
	var bone_index := int(_bone_indices[bone_key])
	if not _overlay_base_positions.has(bone_index):
		_overlay_base_positions[bone_index] = _skeleton.get_bone_pose_position(bone_index)
	var current_position := _skeleton.get_bone_pose_position(bone_index)
	_skeleton.set_bone_pose_position(bone_index, current_position + offset)


func _restore_pose_overlay() -> void:
	if is_instance_valid(_skeleton):
		for bone_index_value in _overlay_base_rotations.keys():
			var bone_index := int(bone_index_value)
			if bone_index >= 0 and bone_index < _skeleton.get_bone_count():
				var base_rotation: Quaternion = _overlay_base_rotations[bone_index_value]
				_skeleton.set_bone_pose_rotation(bone_index, base_rotation)
		for bone_index_value in _overlay_base_positions.keys():
			var bone_index := int(bone_index_value)
			if bone_index >= 0 and bone_index < _skeleton.get_bone_count():
				var base_position: Vector3 = _overlay_base_positions[bone_index_value]
				_skeleton.set_bone_pose_position(bone_index, base_position)
	_overlay_base_rotations.clear()
	_overlay_base_positions.clear()


func _cache_skeleton_bones() -> void:
	_bone_indices.clear()
	if not is_instance_valid(_skeleton):
		return
	for bone_index in range(_skeleton.get_bone_count()):
		var bone_name := _normalize_bone_name(_skeleton.get_bone_name(bone_index))
		var side := _get_bone_side(bone_name)
		if bone_name.contains("head") and not bone_name.contains("end") and not _bone_indices.has("head"):
			_bone_indices["head"] = bone_index
		elif bone_name.contains("neck") and not _bone_indices.has("neck"):
			_bone_indices["neck"] = bone_index
		elif bone_name.contains("spine") and not _bone_indices.has("spine"):
			_bone_indices["spine"] = bone_index
		elif bone_name.contains("hips") or bone_name.ends_with("pelvis"):
			if not _bone_indices.has("hips"):
				_bone_indices["hips"] = bone_index
		elif side != "":
			if bone_name.contains("clavicle") or bone_name.contains("shoulder"):
				_bone_indices["shoulder_" + side] = bone_index
			elif bone_name.contains("upperarm") or bone_name.ends_with("leftarm") or bone_name.ends_with("rightarm") or bone_name.ends_with("arml") or bone_name.ends_with("armr"):
				_bone_indices["upperarm_" + side] = bone_index
			elif bone_name.contains("lowerarm") or bone_name.contains("forearm"):
				_bone_indices["lowerarm_" + side] = bone_index
			elif bone_name.contains("thigh") or bone_name.contains("upleg"):
				_bone_indices["thigh_" + side] = bone_index


			elif bone_name.contains("calf") or bone_name.contains("shin") or bone_name.contains("lowerleg") or (bone_name.contains("leg") and not (bone_name.contains("thigh") or bone_name.contains("upleg"))):
				_bone_indices["calf_" + side] = bone_index


func _normalize_bone_name(value: String) -> String:
	return value.to_lower().replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "")


func _get_bone_side(bone_name: String) -> String:
	if bone_name.contains("left") or bone_name.ends_with("l"):
		return "left"
	if bone_name.contains("right") or bone_name.ends_with("r"):
		return "right"
	return ""


func _classify_motion_context(animation_name: String) -> String:
	var short_name := _short_name(StringName(animation_name)).to_lower()
	if short_name.contains("walk") or short_name.contains("run") or short_name.contains("push"):
		return "locomotion"
	if short_name.contains("talk"):
		return "talk"
	if short_name.contains("idle") or short_name.contains("crouch") or short_name.contains("sitting"):
		return "idle"
	return "action"


func _find_skeleton(node: Node) -> Skeleton3D:
	if not is_instance_valid(node):
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


static func _short_name(animation_name: StringName) -> String:
	var value := str(animation_name)
	var separator_index := value.rfind("/")
	return value.substr(separator_index + 1) if separator_index >= 0 else value


static func _is_root_translation_track(track_path: NodePath) -> bool:
	var value := str(track_path).to_lower()
	var node_path := value.get_slice(":", 0)
	var target_node := node_path.get_file()
	var target_subname := value.get_slice(":", 1) if value.contains(":") else ""
	return target_node == "root" or target_subname == "root"
