extends RefCounted
## Shared native-clip playback controller. Physics owns worker world position.
const DEFAULT_TRANSITION_BLEND_SECONDS := 0.20
var _animation_player: AnimationPlayer
var _active_animation_name := ""
var _transition_count := 0
var _last_blend_seconds := 0.0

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
	_animation_player = animation_player
	_active_animation_name = ""
	_transition_count = 0
	_last_blend_seconds = 0.0
	if is_instance_valid(_animation_player):
		_animation_player.active = true
		_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func play_clip(animation_name: String, playback_speed: float = 1.0, blend_seconds: float = DEFAULT_TRANSITION_BLEND_SECONDS) -> bool:
	if not is_instance_valid(_animation_player) or animation_name.is_empty() or not _animation_player.has_animation(animation_name):
		return false
	_animation_player.active = true
	_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var speed := maxf(playback_speed, 0.01)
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
	if is_instance_valid(_animation_player) and delta > 0.0 and _animation_player.is_playing():
		_animation_player.advance(delta)

func stop() -> void:
	if is_instance_valid(_animation_player):
		_animation_player.stop()
	_active_animation_name = ""

func get_active_animation_name() -> String:
	return _active_animation_name

func get_transition_count() -> int:
	return _transition_count

func get_last_blend_seconds() -> float:
	return _last_blend_seconds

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
