extends SceneTree

const LIBRARY_SCRIPT = preload("res://scripts/characters/digital_world_human_animation_library.gd")
const MODEL_PATHS := [
	"res://assets/characters/realistic/maleasset_rigged-v1.glb",
	"res://assets/characters/realistic/Femaleasset_rigged-v1.glb"
]
const EXPECTED_ANIMATIONS := ["standing", "walking", "running", "sitting", "getting_up", "jumping"]
const REMOVED_ANIMATIONS := ["waving", "wave", "turning", "falling", "talking", "laughing", "complaining_shouting"]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var reference_bone_names: Array[String] = []
	for model_path in MODEL_PATHS:
		var packed_character := load(model_path) as PackedScene
		if packed_character == null:
			_fail("Could not load model scene: " + model_path)
			return
		var character := packed_character.instantiate()
		root.add_child(character)
		await process_frame
		var animation_player := _find_animation_player(character)
		var skeleton := _find_skeleton(character)
		if animation_player == null or skeleton == null:
			_fail("The model is missing an AnimationPlayer or Skeleton3D: " + model_path)
			character.queue_free()
			return

		var bone_names: Array[String] = []
		for bone_index in range(skeleton.get_bone_count()):
			bone_names.append(skeleton.get_bone_name(bone_index))
		if reference_bone_names.is_empty():
			reference_bone_names = bone_names
		elif reference_bone_names != bone_names:
			_fail("Male and female skeleton bone order/names do not match.")
			character.queue_free()
			return

		var installation: Dictionary = LIBRARY_SCRIPT.install(animation_player, skeleton)
		if not bool(installation.get("ok", false)):
			_fail("Library installation failed for %s: %s" % [model_path, str(installation)])
			character.queue_free()
			return
		var library := animation_player.get_animation_library(&"digital_world")
		if library == null or library.get_animation_list().size() != 6:
			_fail("The library must expose exactly six animations for " + model_path)
			character.queue_free()
			return
		var actual_names: Array[String] = []
		for animation_name in library.get_animation_list():
			actual_names.append(str(animation_name))
		actual_names.sort()
		var expected_names: Array[String] = EXPECTED_ANIMATIONS.duplicate()
		expected_names.sort()
		if actual_names != expected_names:
			_fail("Unexpected animation set: " + str(actual_names))
			character.queue_free()
			return
		for animation_name in REMOVED_ANIMATIONS:
			if library.has_animation(StringName(animation_name)):
				_fail("Removed animation '%s' is still exposed." % animation_name)
				character.queue_free()
				return

		for animation_name in EXPECTED_ANIMATIONS:
			var clip := library.get_animation(StringName(animation_name))
			if clip == null or clip.get_track_count() < 1 or not _has_root_rotation_track(clip):
				_fail("Animation '%s' has no usable tracks or root rotation hold." % animation_name)
				character.queue_free()
				return
		if library.get_animation(&"sitting").length < 2.2:
			_fail("Sitting transition is too abrupt.")
			character.queue_free()
			return
		if library.get_animation(&"getting_up").length < 1.85:
			_fail("Standing-up transition is too abrupt.")
			character.queue_free()
			return

		var hips_index := _find_bone(skeleton, ["hips", "pelvis"])
		var thigh_index := _find_bone(skeleton, ["upperlegleft", "thighleft", "leftupperleg"])
		var calf_index := _find_bone(skeleton, ["lowerlegleft", "calfleft", "leftlowerleg"])
		if hips_index < 0 or thigh_index < 0 or calf_index < 0:
			_fail("The rig is missing hips, thigh, or calf bones.")
			character.queue_free()
			return
		var sitting := library.get_animation(&"sitting")
		var hips_track := _find_bone_property_track(sitting, skeleton, hips_index, "position")
		var thigh_track := _find_bone_property_track(sitting, skeleton, thigh_index, "rotation")
		var calf_track := _find_bone_property_track(sitting, skeleton, calf_index, "rotation")
		if hips_track < 0 or thigh_track < 0 or calf_track < 0:
			_fail("The squat is missing a hip, thigh, or knee articulation track.")
			character.queue_free()
			return
		if sitting.track_get_key_count(hips_track) < 5:
			_fail("The squat must lower smoothly through multiple hip keys.")
			character.queue_free()
			return
		var hips_start: Vector3 = sitting.track_get_key_value(hips_track, 0)
		var hips_end: Vector3 = sitting.track_get_key_value(hips_track, sitting.track_get_key_count(hips_track)-1)
		if hips_end.y > hips_start.y - 0.30:
			_fail("The squat does not lower the hips enough to read as sitting.")
			character.queue_free()
			return
		var thigh_end: Quaternion = sitting.track_get_key_value(thigh_track, sitting.track_get_key_count(thigh_track)-1)
		var calf_end: Quaternion = sitting.track_get_key_value(calf_track, sitting.track_get_key_count(calf_track)-1)
		var expected_thigh := skeleton.get_bone_rest(thigh_index).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(45.0))
		var expected_calf := skeleton.get_bone_rest(calf_index).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(-42.0))
		if thigh_end.angle_to(expected_thigh) > 0.02 or calf_end.angle_to(expected_calf) > 0.02:
			_fail("The squat knee pose is not using the intended opposing thigh/shin angles.")
			character.queue_free()
			return

		for pair in [{"alias":"standing","source":"idle"},{"alias":"walking","source":"walk"}]:
			var aligned_clip := library.get_animation(StringName(pair["alias"]))
			var source_clip := animation_player.get_animation(StringName(pair["source"]))
			for side in ["left", "right"]:
				var arm_index := _find_bone(skeleton, ["upperarm"+side, side+"upperarm"])
				if arm_index < 0:
					_fail("The rig is missing its %s upper-arm bone." % side)
					character.queue_free()
					return
				var aligned_track := _find_bone_property_track(aligned_clip, skeleton, arm_index, "rotation")
				var source_track := _find_bone_property_track(source_clip, skeleton, arm_index, "rotation")
				if aligned_track < 0 or source_track < 0:
					_fail("Could not locate imported %s arm tracks." % side)
					character.queue_free()
					return
				var aligned_rotation: Quaternion = aligned_clip.track_get_key_value(aligned_track, 0)
				var source_rotation: Quaternion = source_clip.track_get_key_value(source_track, 0)
				if source_rotation.angle_to(aligned_rotation) < deg_to_rad(8.0):
					_fail("The %s arm was not pulled inward in %s." % [side, pair["alias"]])
					character.queue_free()
					return

		animation_player.play("digital_world/sitting", LIBRARY_SCRIPT.DEFAULT_CROSSFADE_TIME, LIBRARY_SCRIPT.get_playback_speed(&"sitting"))
		await process_frame
		animation_player.advance(0.5)
		if not animation_player.is_playing():
			_fail("Sitting transition did not start for " + model_path)
			character.queue_free()
			return
		animation_player.stop()
		character.queue_free()
		await process_frame
	print("HUMAN_ANIMATION_LIBRARY_SMOKE_TEST: PASS")
	quit(0)


func _has_root_rotation_track(animation: Animation) -> bool:
	for track_index in range(animation.get_track_count()):
		if animation.track_get_path(track_index) == NodePath(".:rotation"):
			return true
	return false


func _find_bone(skeleton: Skeleton3D, aliases: Array[String]) -> int:
	for index in range(skeleton.get_bone_count()):
		var normalized := str(skeleton.get_bone_name(index)).to_lower().replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "").replace(" ", "")
		if aliases.has(normalized):
			return index
	return -1


func _find_bone_property_track(animation: Animation, skeleton: Skeleton3D, bone_index: int, property_name: String) -> int:
	var normalized_bone := str(skeleton.get_bone_name(bone_index)).to_lower().replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "").replace(" ", "")
	for track_index in range(animation.get_track_count()):
		var path := animation.track_get_path(track_index)
		for sub_index in range(path.get_subname_count()):
			var sub_name := str(path.get_subname(sub_index))
			if sub_name.to_lower().replace("mixamorig:", "").replace("_", "").replace("-", "").replace(".", "").replace(" ", "") == normalized_bone:
				return track_index
			var parts := sub_name.split("/", false)
			if parts.size() >= 3 and parts[0] == "bones" and int(parts[1]) == bone_index and parts[2] == property_name:
				return track_index
	return -1


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _fail(message: String) -> void:
	push_error("[HumanAnimationLibrarySmoke] " + message)
	print("HUMAN_ANIMATION_LIBRARY_SMOKE_TEST: FAIL")
	quit(1)
