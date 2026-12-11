class_name DigitalWorldHumanAnimationLibrary
extends RefCounted
## Shared, runtime-built animation library for Digital World rigged humans.
## Imported locomotion clips are preserved and exposed under stable game names.
## Additional gesture and transition clips are authored against the shared skeleton.

const LIBRARY_NAME: StringName = &"digital_world"
const LIBRARY_VERSION := 2
const DEFAULT_CROSSFADE_TIME := 0.42

static func install(animation_player: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	if not is_instance_valid(animation_player) or not is_instance_valid(skeleton):
		return {"ok": false, "error": "An AnimationPlayer and Skeleton3D are required."}

	var bone_map := _resolve_bones(skeleton)
	var required_bones := [
		"hips", "spine", "chest", "neck", "head",
		"upper_arm_left", "lower_arm_left", "upper_arm_right", "lower_arm_right",
		"upper_leg_left", "lower_leg_left", "upper_leg_right", "lower_leg_right",
		"foot_left", "foot_right"
	]
	var missing_bones: Array[String] = []
	for bone_key in required_bones:
		if not bone_map.has(bone_key):
			missing_bones.append(bone_key)
	if not missing_bones.is_empty():
		return {
			"ok": false,
			"error": "The character skeleton is missing required bones.",
			"missing_bones": missing_bones
		}

	var animation_root := animation_player.get_node_or_null(animation_player.root_node)
	if animation_root == null:
		animation_root = animation_player.get_parent()
	if animation_root == null:
		return {"ok": false, "error": "The AnimationPlayer root could not be resolved."}
	var skeleton_path := animation_root.get_path_to(skeleton)

	var library := AnimationLibrary.new()
	var aliases_added := 0
	aliases_added += int(_add_alias(library, animation_player, &"standing", &"idle", true))
	aliases_added += int(_add_alias(library, animation_player, &"walking", &"walk", true))
	aliases_added += int(_add_alias(library, animation_player, &"running", &"run", true))
	aliases_added += int(_add_alias(library, animation_player, &"jumping", &"jump", false))
	aliases_added += int(_add_alias(library, animation_player, &"waving", &"wave", true))

	if aliases_added != 5:
		return {
			"ok": false,
			"error": "The imported character must contain idle, walk, run and jump clips.",
			"aliases_added": aliases_added
		}

	# Give every imported loop a neutral root-rotation track so a previous turn
	# blends back to the original facing direction instead of snapping.
	for alias_name in library.get_animation_list():
		var imported_clip := library.get_animation(alias_name)
		_add_missing_bone_rest_tracks(imported_clip, skeleton, skeleton_path, bone_map)
		_add_root_rotation_hold(imported_clip, animation_root as Node3D)

	var custom_animations: Array[Animation] = [
		_make_turning(skeleton, bone_map, skeleton_path, animation_root as Node3D),
		_make_falling(skeleton, bone_map, skeleton_path),
		_make_talking(skeleton, bone_map, skeleton_path),
		_make_laughing(skeleton, bone_map, skeleton_path),
		_make_complaining(skeleton, bone_map, skeleton_path),
		_make_sitting(skeleton, bone_map, skeleton_path),
		_make_getting_up(skeleton, bone_map, skeleton_path)
	]
	for animation in custom_animations:
		_retime_animation(animation)
		_add_missing_bone_rest_tracks(animation, skeleton, skeleton_path, bone_map)
		if StringName(animation.resource_name) != &"turning":
			_add_root_rotation_hold(animation, animation_root as Node3D)
		var animation_name := StringName(animation.resource_name)
		if library.has_animation(animation_name):
			library.remove_animation(animation_name)
		var add_error := library.add_animation(animation_name, animation)
		if add_error != OK:
			return {
				"ok": false,
				"error": "Could not add animation: " + str(animation_name),
				"code": add_error
			}

	if animation_player.has_animation_library(LIBRARY_NAME):
		animation_player.remove_animation_library(LIBRARY_NAME)
	var library_error := animation_player.add_animation_library(LIBRARY_NAME, library)
	if library_error != OK:
		return {"ok": false, "error": "Godot rejected the Digital World animation library.", "code": library_error}

	return {
		"ok": true,
		"library_name": LIBRARY_NAME,
		"animation_count": library.get_animation_list().size(),
		"missing_bones": []
	}


static func get_display_name(animation_name: StringName) -> String:
	var short_name := str(animation_name)
	if short_name.contains("/"):
		short_name = short_name.get_slice("/", 1)
	match short_name:
		"standing":
			return "Standing"
		"walking":
			return "Walking"
		"running":
			return "Running"
		"jumping":
			return "Jumping"
		"waving":
			return "Waving"
		"turning":
			return "Turning"
		"falling":
			return "Falling"
		"talking":
			return "Talking"
		"laughing":
			return "Laughing"
		"complaining_shouting":
			return "Complaining / Shouting"
		"sitting":
			return "Sitting down"
		"getting_up":
			return "Getting up from sitting"
		"wave":
			return "Waving"
		_:
			return short_name.capitalize()


static func get_playback_speed(animation_name: StringName) -> float:
	var short_name := str(animation_name)
	if short_name.contains("/"):
		short_name = short_name.get_slice("/", 1)
	match short_name:
		"standing":
			return 0.92
		"walking":
			return 0.78
		"running":
			return 0.88
		"jumping":
			return 0.88
		"waving":
			return 0.86
		_:
			return 0.94


static func _add_alias(
	library: AnimationLibrary,
	animation_player: AnimationPlayer,
	alias_name: StringName,
	source_name: StringName,
	should_loop: bool
) -> bool:
	if not animation_player.has_animation(source_name):
		return false
	var source_animation := animation_player.get_animation(source_name)
	if source_animation == null:
		return false
	var animation_copy := source_animation.duplicate(true) as Animation
	if animation_copy == null:
		return false
	animation_copy.resource_name = str(alias_name)
	_soften_imported_animation(animation_copy, source_name)
	animation_copy.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	return library.add_animation(alias_name, animation_copy) == OK


static func _resolve_bones(skeleton: Skeleton3D) -> Dictionary:
	var aliases := {
		"hips": ["hips", "pelvis"],
		"spine": ["spine"],
		"chest": ["chest", "upperchest"],
		"neck": ["neck"],
		"head": ["head"],
		"upper_arm_left": ["upperarmleft", "leftupperarm"],
		"lower_arm_left": ["lowerarmleft", "forearmleft", "leftlowerarm"],
		"upper_arm_right": ["upperarmright", "rightupperarm"],
		"lower_arm_right": ["lowerarmright", "forearmright", "rightlowerarm"],
		"upper_leg_left": ["upperlegleft", "thighleft", "leftupperleg"],
		"lower_leg_left": ["lowerlegleft", "calfleft", "leftlowerleg"],
		"upper_leg_right": ["upperlegright", "thighright", "rightupperleg"],
		"lower_leg_right": ["lowerlegright", "calfright", "rightlowerleg"],
		"foot_left": ["footleft", "leftfoot"],
		"foot_right": ["footright", "rightfoot"],
		"shoulder_left": ["shoulderleft", "leftshoulder"],
		"shoulder_right": ["shoulderright", "rightshoulder"],
		"hand_left": ["handleft", "lefthand"],
		"hand_right": ["handright", "righthand"]
	}
	var bone_map: Dictionary = {}
	for bone_index in range(skeleton.get_bone_count()):
		var normalized_name := _normalize_bone_name(skeleton.get_bone_name(bone_index))
		for bone_key in aliases:
			if aliases[bone_key].has(normalized_name):
				bone_map[bone_key] = bone_index
				break
	return bone_map


static func _normalize_bone_name(value: String) -> String:
	var normalized := value.to_lower().replace("mixamorig:", "")
	if normalized.ends_with(".l") or normalized.ends_with("_l") or normalized.ends_with("-l"):
		normalized = normalized.left(normalized.length() - 2) + "left"
	elif normalized.ends_with(".r") or normalized.ends_with("_r") or normalized.ends_with("-r"):
		normalized = normalized.left(normalized.length() - 2) + "right"
	return normalized.replace("_", "").replace("-", "").replace(".", "").replace(" ", "")


static func _new_animation(animation_name: String, duration: float, should_loop: bool) -> Animation:
	var animation := Animation.new()
	animation.resource_name = animation_name
	animation.length = duration
	animation.step = 1.0 / 60.0
	animation.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	return animation




static func _soften_imported_animation(animation: Animation, source_name: StringName) -> void:
	var influence := 0.78
	match source_name:
		&"idle":
			influence = 0.88
		&"walk":
			influence = 0.68
		&"run":
			influence = 0.76
		&"jump":
			influence = 0.78
		&"wave":
			influence = 0.72

	for track_index in range(animation.get_track_count()):
		var key_count := animation.track_get_key_count(track_index)
		if key_count < 2:
			continue
		match animation.track_get_type(track_index):
			Animation.TYPE_ROTATION_3D:
				var first_rotation: Quaternion = animation.track_get_key_value(track_index, 0)
				for key_index in range(1, key_count):
					var original_rotation: Quaternion = animation.track_get_key_value(track_index, key_index)
					animation.track_set_key_value(
						track_index,
						key_index,
						first_rotation.slerp(original_rotation, influence)
					)
			Animation.TYPE_POSITION_3D:
				var first_position: Vector3 = animation.track_get_key_value(track_index, 0)
				for key_index in range(1, key_count):
					var original_position: Vector3 = animation.track_get_key_value(track_index, key_index)
					animation.track_set_key_value(
						track_index,
						key_index,
						first_position.lerp(original_position, influence)
					)


static func _add_missing_bone_rest_tracks(
	animation: Animation,
	skeleton: Skeleton3D,
	skeleton_path: NodePath,
	bone_map: Dictionary
) -> void:
	for bone_key in bone_map:
		var bone_index := int(bone_map[bone_key])
		var bone_name := skeleton.get_bone_name(bone_index)
		var rotation_path := NodePath("%s:bones/%d/rotation" % [str(skeleton_path), bone_index])
		var position_path := NodePath("%s:bones/%d/position" % [str(skeleton_path), bone_index])
		var named_bone_path := NodePath("%s:%s" % [str(skeleton_path), str(bone_name)])

		if not _has_bone_animation_track(animation, rotation_path, named_bone_path, Animation.TYPE_ROTATION_3D):
			var rotation_track := animation.add_track(Animation.TYPE_VALUE)
			animation.track_set_path(rotation_track, rotation_path)
			animation.track_set_interpolation_type(rotation_track, Animation.INTERPOLATION_LINEAR)
			var rest_rotation := skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
			animation.track_insert_key(rotation_track, 0.0, rest_rotation)
			animation.track_insert_key(rotation_track, animation.length, rest_rotation)

		if not _has_bone_animation_track(animation, position_path, named_bone_path, Animation.TYPE_POSITION_3D):
			var position_track := animation.add_track(Animation.TYPE_VALUE)
			animation.track_set_path(position_track, position_path)
			animation.track_set_interpolation_type(position_track, Animation.INTERPOLATION_LINEAR)
			var rest_position := skeleton.get_bone_rest(bone_index).origin
			animation.track_insert_key(position_track, 0.0, rest_position)
			animation.track_insert_key(position_track, animation.length, rest_position)


static func _has_bone_animation_track(
	animation: Animation,
	property_path: NodePath,
	named_bone_path: NodePath,
	expected_type: Animation.TrackType
) -> bool:
	for track_index in range(animation.get_track_count()):
		var path := animation.track_get_path(track_index)
		if path == property_path:
			return true
		if path == named_bone_path and animation.track_get_type(track_index) == expected_type:
			return true
	return false

static func _get_angular_motion_scale(animation: Animation) -> float:
	match str(animation.resource_name):
		"turning":
			return 0.68
		"falling":
			return 0.78
		"talking":
			return 0.62
		"laughing":
			return 0.56
		"complaining_shouting":
			return 0.62
		"sitting", "getting_up":
			return 0.92
		_:
			return 1.0


static func _get_vertical_motion_scale(animation: Animation) -> float:
	match str(animation.resource_name):
		"falling":
			return 0.85
		"laughing":
			return 0.8
		"sitting", "getting_up":
			return 0.98
		_:
			return 1.0


static func _get_duration_scale(animation: Animation) -> float:
	match str(animation.resource_name):
		"turning":
			return 1.4
		"falling":
			return 1.35
		"talking":
			return 1.3
		"laughing":
			return 1.48
		"complaining_shouting":
			return 1.4
		"sitting":
			return 1.6
		"getting_up":
			return 1.65
		_:
			return 1.0


static func _retime_animation(animation: Animation) -> void:
	var duration_scale := _get_duration_scale(animation)
	if is_equal_approx(duration_scale, 1.0):
		return
	for track_index in range(animation.get_track_count()):
		for key_index in range(animation.track_get_key_count(track_index)):
			var original_time := animation.track_get_key_time(track_index, key_index)
			animation.track_set_key_time(track_index, key_index, original_time * duration_scale)
	animation.length *= duration_scale
	animation.step = 1.0 / 60.0

static func _add_rotation_track(
	animation: Animation,
	skeleton: Skeleton3D,
	skeleton_path: NodePath,
	bone_map: Dictionary,
	bone_key: String,
	axis: Vector3,
	keyframes: Array[Vector2]
) -> void:
	if not bone_map.has(bone_key):
		return
	var bone_index := int(bone_map[bone_key])
	var track_index := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(
		track_index,
		NodePath("%s:bones/%d/rotation" % [str(skeleton_path), bone_index])
	)
	animation.track_set_interpolation_type(track_index, Animation.INTERPOLATION_CUBIC)
	var rest_rotation := skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
	var local_axis := axis.normalized()
	var motion_scale := _get_angular_motion_scale(animation)
	for keyframe in keyframes:
		var pose_rotation := rest_rotation * Quaternion(local_axis, deg_to_rad(keyframe.y * motion_scale))
		animation.track_insert_key(track_index, keyframe.x, pose_rotation)


static func _add_vertical_position_track(
	animation: Animation,
	skeleton: Skeleton3D,
	skeleton_path: NodePath,
	bone_map: Dictionary,
	bone_key: String,
	keyframes: Array[Vector2]
) -> void:
	if not bone_map.has(bone_key):
		return
	var bone_index := int(bone_map[bone_key])
	var track_index := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(
		track_index,
		NodePath("%s:bones/%d/position" % [str(skeleton_path), bone_index])
	)
	animation.track_set_interpolation_type(track_index, Animation.INTERPOLATION_CUBIC)
	var rest_position := skeleton.get_bone_rest(bone_index).origin
	var position_scale := _get_vertical_motion_scale(animation)
	for keyframe in keyframes:
		animation.track_insert_key(
			track_index,
			keyframe.x,
			rest_position + Vector3(0.0, keyframe.y * position_scale, 0.0)
		)



static func _add_root_rotation_hold(animation: Animation, animation_root: Node3D) -> void:
	if animation == null or not is_instance_valid(animation_root):
		return
	var root_rotation_path := NodePath(".:rotation")
	for track_index in range(animation.get_track_count()):
		if animation.track_get_path(track_index) == root_rotation_path:
			return
	var track_index := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track_index, root_rotation_path)
	animation.track_set_interpolation_type(track_index, Animation.INTERPOLATION_LINEAR)
	var rest_rotation := animation_root.rotation
	animation.track_insert_key(track_index, 0.0, rest_rotation)
	animation.track_insert_key(track_index, animation.length, rest_rotation)

static func _add_root_turn_track(
	animation: Animation,
	animation_root: Node3D,
	keyframes: Array[Vector2]
) -> void:
	if not is_instance_valid(animation_root):
		return
	var track_index := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track_index, NodePath(".:rotation"))
	animation.track_set_interpolation_type(track_index, Animation.INTERPOLATION_CUBIC)
	var rest_rotation := animation_root.rotation
	for keyframe in keyframes:
		var pose_rotation := rest_rotation + Vector3(0.0, deg_to_rad(keyframe.y), 0.0)
		animation.track_insert_key(track_index, keyframe.x, pose_rotation)


static func _make_turning(
	skeleton: Skeleton3D,
	bone_map: Dictionary,
	skeleton_path: NodePath,
	animation_root: Node3D
) -> Animation:
	var animation := _new_animation("turning", 1.35, false)
	_add_root_turn_track(animation, animation_root, [
		Vector2(0.0, 0.0),
		Vector2(0.25, 8.0),
		Vector2(0.72, 96.0),
		Vector2(1.12, 174.0),
		Vector2(1.35, 180.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "hips", Vector3.UP, [
		Vector2(0.0, 0.0), Vector2(0.35, -5.0), Vector2(0.85, 4.0), Vector2(1.35, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.UP, [
		Vector2(0.0, 0.0), Vector2(0.35, -8.0), Vector2(0.85, 7.0), Vector2(1.35, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "head", Vector3.UP, [
		Vector2(0.0, 0.0), Vector2(0.25, 12.0), Vector2(0.85, -8.0), Vector2(1.2, 4.0), Vector2(1.35, 0.0)
	])
	return animation


static func _make_falling(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("falling", 1.15, false)
	_add_vertical_position_track(animation, skeleton, skeleton_path, bone_map, "hips", [
		Vector2(0.0, 0.0), Vector2(0.32, -0.06), Vector2(0.72, -0.30), Vector2(1.15, -0.34)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "hips", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.24, -10.0), Vector2(0.7, -34.0), Vector2(1.15, -42.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.3, 8.0), Vector2(0.72, -24.0), Vector2(1.15, -28.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.3, 12.0), Vector2(0.72, -18.0), Vector2(1.15, -22.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "neck", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.65, 12.0), Vector2(1.15, 10.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_left", Vector3.FORWARD, [
		Vector2(0.0, 0.0), Vector2(0.32, -28.0), Vector2(0.78, -58.0), Vector2(1.15, -52.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_right", Vector3.FORWARD, [
		Vector2(0.0, 0.0), Vector2(0.32, 31.0), Vector2(0.78, 60.0), Vector2(1.15, 54.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_left", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, 24.0), Vector2(1.15, 30.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_right", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, 28.0), Vector2(1.15, 34.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_leg_left", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.64, 38.0), Vector2(1.15, 46.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_leg_right", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.64, 32.0), Vector2(1.15, 42.0)
	])
	return animation


static func _make_talking(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("talking", 3.2, true)
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, 1.6), Vector2(1.15, -1.8), Vector2(1.8, 1.0), Vector2(2.5, -1.2), Vector2(3.2, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.45, -2.5), Vector2(1.05, 1.7), Vector2(1.7, -1.0), Vector2(2.45, 2.0), Vector2(3.2, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "neck", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.45, 2.8), Vector2(1.0, -1.8), Vector2(1.65, 2.0), Vector2(2.45, -2.2), Vector2(3.2, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "head", Vector3.UP, [
		Vector2(0.0, -4.0), Vector2(0.55, 5.0), Vector2(1.15, -7.0), Vector2(1.9, 4.0), Vector2(2.55, -3.0), Vector2(3.2, -4.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "head", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.6, -3.0), Vector2(1.2, 2.0), Vector2(1.9, -2.0), Vector2(2.6, 3.0), Vector2(3.2, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_right", Vector3.RIGHT, [
		Vector2(0.0, -8.0), Vector2(0.6, 10.0), Vector2(1.2, -6.0), Vector2(1.9, 12.0), Vector2(2.6, -3.0), Vector2(3.2, -8.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_right", Vector3.RIGHT, [
		Vector2(0.0, 18.0), Vector2(0.6, 30.0), Vector2(1.2, 17.0), Vector2(1.9, 34.0), Vector2(2.6, 20.0), Vector2(3.2, 18.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "hand_right", Vector3.UP, [
		Vector2(0.0, -3.0), Vector2(0.6, 8.0), Vector2(1.2, -6.0), Vector2(1.9, 9.0), Vector2(2.6, -2.0), Vector2(3.2, -3.0)
	])
	return animation


static func _make_laughing(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("laughing", 2.15, true)
	_add_vertical_position_track(animation, skeleton, skeleton_path, bone_map, "hips", [
		Vector2(0.0, 0.0), Vector2(0.28, -0.025), Vector2(0.62, 0.0), Vector2(0.98, -0.035), Vector2(1.35, 0.0), Vector2(1.75, -0.025), Vector2(2.15, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.34, -10.0), Vector2(0.68, 1.5), Vector2(1.05, -12.0), Vector2(1.42, 2.0), Vector2(1.78, -8.0), Vector2(2.15, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.34, -8.0), Vector2(0.68, 1.0), Vector2(1.05, -9.0), Vector2(1.42, 1.5), Vector2(1.78, -6.0), Vector2(2.15, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "neck", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.34, 8.0), Vector2(0.68, -2.0), Vector2(1.05, 10.0), Vector2(1.42, -1.0), Vector2(1.78, 6.0), Vector2(2.15, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "head", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.34, 15.0), Vector2(0.68, -5.0), Vector2(1.05, 18.0), Vector2(1.42, -4.0), Vector2(1.78, 10.0), Vector2(2.15, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_left", Vector3.RIGHT, [
		Vector2(0.0, -8.0), Vector2(0.4, -16.0), Vector2(1.0, -5.0), Vector2(1.5, -18.0), Vector2(2.15, -8.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_right", Vector3.RIGHT, [
		Vector2(0.0, -8.0), Vector2(0.4, -16.0), Vector2(1.0, -5.0), Vector2(1.5, -18.0), Vector2(2.15, -8.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_left", Vector3.RIGHT, [
		Vector2(0.0, 25.0), Vector2(0.4, 38.0), Vector2(1.0, 26.0), Vector2(1.5, 40.0), Vector2(2.15, 25.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_right", Vector3.RIGHT, [
		Vector2(0.0, 25.0), Vector2(0.4, 38.0), Vector2(1.0, 26.0), Vector2(1.5, 40.0), Vector2(2.15, 25.0)
	])
	return animation


static func _make_complaining(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("complaining_shouting", 2.8, true)
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, -5.0), Vector2(1.1, 3.0), Vector2(1.7, -7.0), Vector2(2.25, 2.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, -8.0), Vector2(1.1, 4.0), Vector2(1.7, -9.0), Vector2(2.25, 3.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "neck", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, 5.0), Vector2(1.1, -4.0), Vector2(1.7, 6.0), Vector2(2.25, -3.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "head", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, -8.0), Vector2(1.1, 5.0), Vector2(1.7, -10.0), Vector2(2.25, 4.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_left", Vector3.FORWARD, [
		Vector2(0.0, 0.0), Vector2(0.5, -42.0), Vector2(1.0, -8.0), Vector2(1.65, -48.0), Vector2(2.2, -6.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_right", Vector3.FORWARD, [
		Vector2(0.0, 0.0), Vector2(0.5, 38.0), Vector2(1.0, 5.0), Vector2(1.65, 44.0), Vector2(2.2, 8.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_left", Vector3.RIGHT, [
		Vector2(0.0, 18.0), Vector2(0.5, 48.0), Vector2(1.0, 22.0), Vector2(1.65, 52.0), Vector2(2.2, 18.0), Vector2(2.8, 18.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_right", Vector3.RIGHT, [
		Vector2(0.0, 18.0), Vector2(0.5, 46.0), Vector2(1.0, 20.0), Vector2(1.65, 50.0), Vector2(2.2, 18.0), Vector2(2.8, 18.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "hand_left", Vector3.UP, [
		Vector2(0.0, 0.0), Vector2(0.5, 10.0), Vector2(1.0, -5.0), Vector2(1.65, 12.0), Vector2(2.2, -3.0), Vector2(2.8, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "hand_right", Vector3.UP, [
		Vector2(0.0, 0.0), Vector2(0.5, -10.0), Vector2(1.0, 5.0), Vector2(1.65, -12.0), Vector2(2.2, 3.0), Vector2(2.8, 0.0)
	])
	return animation


static func _make_sitting(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("sitting", 1.35, false)
	_add_vertical_position_track(animation, skeleton, skeleton_path, bone_map, "hips", [
		Vector2(0.0, 0.0), Vector2(0.35, -0.10), Vector2(0.88, -0.42), Vector2(1.35, -0.44)
	])
	for side in ["left", "right"]:
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, 35.0), Vector2(0.92, 78.0), Vector2(1.35, 80.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, 36.0), Vector2(0.92, 82.0), Vector2(1.35, 84.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "foot_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.92, -36.0), Vector2(1.35, -38.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.55, 8.0), Vector2(1.1, 14.0), Vector2(1.35, 12.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.55, 30.0), Vector2(1.1, 52.0), Vector2(1.35, 50.0)
		])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.55, -5.0), Vector2(1.0, 5.0), Vector2(1.35, 4.0)
	])
	return animation


static func _make_getting_up(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("getting_up", 1.2, false)
	_add_vertical_position_track(animation, skeleton, skeleton_path, bone_map, "hips", [
		Vector2(0.0, -0.44), Vector2(0.38, -0.38), Vector2(0.82, -0.12), Vector2(1.2, 0.0)
	])
	for side in ["left", "right"]:
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 80.0), Vector2(0.38, 66.0), Vector2(0.82, 24.0), Vector2(1.2, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 84.0), Vector2(0.38, 70.0), Vector2(0.82, 25.0), Vector2(1.2, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "foot_" + side, Vector3.RIGHT, [
			Vector2(0.0, -38.0), Vector2(0.38, -24.0), Vector2(0.82, -8.0), Vector2(1.2, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 12.0), Vector2(0.38, 30.0), Vector2(0.82, 14.0), Vector2(1.2, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 50.0), Vector2(0.38, 64.0), Vector2(0.82, 24.0), Vector2(1.2, 0.0)
		])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 4.0), Vector2(0.38, -8.0), Vector2(0.82, -3.0), Vector2(1.2, 0.0)
	])
	return animation
