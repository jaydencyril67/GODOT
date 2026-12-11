class_name DigitalWorldHumanAnimationLibrary
extends RefCounted
## Shared, runtime-built animation library for Digital World rigged humans.
## A focused six-clip library for natural humanoid locomotion and sit/stand transitions.
## Imported locomotion is retained, while sitting and standing-up are authored per rig.

const LIBRARY_NAME: StringName = &"digital_world"
const LIBRARY_VERSION := 3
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
	aliases_added += int(_add_alias(library, animation_player, &"standing", &"idle", true, skeleton, bone_map, 16.0))
	aliases_added += int(_add_alias(library, animation_player, &"walking", &"walk", true, skeleton, bone_map, 14.0))
	aliases_added += int(_add_alias(library, animation_player, &"running", &"run", true, skeleton, bone_map, 10.0))
	aliases_added += int(_add_alias(library, animation_player, &"jumping", &"jump", false, skeleton, bone_map, 10.0))

	if aliases_added != 4:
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
		_make_sitting(skeleton, bone_map, skeleton_path),
		_make_getting_up(skeleton, bone_map, skeleton_path)
	]
	for animation in custom_animations:
		_add_missing_bone_rest_tracks(animation, skeleton, skeleton_path, bone_map)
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
		"only_supported_animations": library.get_animation_list().size() == 6,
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
		"sitting":
			return "Sitting"
		"getting_up":
			return "Standing up from sitting"
		_:
			return short_name.capitalize()

static func get_playback_speed(animation_name: StringName) -> float:
	var short_name := str(animation_name)
	if short_name.contains("/"):
		short_name = short_name.get_slice("/", 1)
	match short_name:
		"standing":
			return 0.90
		"walking":
			return 0.76
		"running":
			return 0.84
		"jumping":
			return 0.86
		"sitting", "getting_up":
			return 0.90
		_:
			return 1.0

static func _add_alias(
	library: AnimationLibrary,
	animation_player: AnimationPlayer,
	alias_name: StringName,
	source_name: StringName,
	should_loop: bool,
	skeleton: Skeleton3D,
	bone_map: Dictionary,
	arm_inward_angle: float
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
	_apply_arm_alignment(animation_copy, skeleton, bone_map, arm_inward_angle)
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


static func _apply_arm_alignment(
	animation: Animation,
	skeleton: Skeleton3D,
	bone_map: Dictionary,
	inward_angle: float
) -> int:
	# Opposite local-space offsets draw the upper arms inward without flattening their swing.
	var corrected_keys := 0
	for side in ["left", "right"]:
		var side_sign := 1.0 if side == "left" else -1.0
		var shoulder_key: String = "shoulder_" + str(side)
		var upper_arm_key: String = "upper_arm_" + str(side)
		if bone_map.has(shoulder_key):
			corrected_keys += _apply_bone_rotation_bias(
				animation, skeleton, int(bone_map[shoulder_key]),
				Vector3.FORWARD, inward_angle * side_sign * 0.30
			)
		if bone_map.has(upper_arm_key):
			corrected_keys += _apply_bone_rotation_bias(
				animation, skeleton, int(bone_map[upper_arm_key]),
				Vector3.FORWARD, inward_angle * side_sign
			)
	return corrected_keys


static func _apply_bone_rotation_bias(
	animation: Animation,
	skeleton: Skeleton3D,
	bone_index: int,
	axis: Vector3,
	angle_degrees: float
) -> int:
	if absf(angle_degrees) < 0.001:
		return 0
	var target_name := _normalize_bone_name(skeleton.get_bone_name(bone_index))
	var correction := Quaternion(axis.normalized(), deg_to_rad(angle_degrees))
	var adjusted_key_count := 0
	for track_index in range(animation.get_track_count()):
		var track_type := animation.track_get_type(track_index)
		if track_type != Animation.TYPE_ROTATION_3D and track_type != Animation.TYPE_VALUE:
			continue
		var path := animation.track_get_path(track_index)
		var targets_bone := false
		for sub_index in range(path.get_subname_count()):
			var sub_name := str(path.get_subname(sub_index))
			if _normalize_bone_name(sub_name) == target_name:
				targets_bone = true
				break
			var parts := sub_name.split("/", false)
			if parts.size() >= 3 and parts[0] == "bones" and parts[2] == "rotation":
				if int(parts[1]) == bone_index:
					targets_bone = true
					break
		if not targets_bone:
			continue
		for key_index in range(animation.track_get_key_count(track_index)):
			var key_value: Variant = animation.track_get_key_value(track_index, key_index)
			if key_value is Quaternion:
				animation.track_set_key_value(
					track_index, key_index,
					(key_value as Quaternion * correction).normalized()
				)
				adjusted_key_count += 1
			elif key_value is Vector3:
				var euler_value: Vector3 = key_value
				animation.track_set_key_value(
					track_index, key_index,
					euler_value + axis.normalized() * deg_to_rad(angle_degrees)
				)
				adjusted_key_count += 1
	return adjusted_key_count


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
	expected_type: int
) -> bool:
	for track_index in range(animation.get_track_count()):
		var path := animation.track_get_path(track_index)
		if path == property_path:
			return true
		if path == named_bone_path and animation.track_get_type(track_index) == expected_type:
			return true
	return false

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
	var motion_scale := 1.0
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
	var position_scale := 1.0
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

static func _make_sitting(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("sitting", 2.25, false)
	# A controlled, chair-like squat: hips lower, thighs hinge at the hips,
	# shins counter-rotate at the knees, and feet remain close to planted.
	_add_vertical_position_track(animation, skeleton, skeleton_path, bone_map, "hips", [
		Vector2(0.0, 0.0), Vector2(0.45, -0.035), Vector2(1.05, -0.17),
		Vector2(1.7, -0.31), Vector2(2.25, -0.36)
	])
	for side in ["left", "right"]:
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, 10.0), Vector2(1.05, 28.0),
			Vector2(1.7, 42.0), Vector2(2.25, 45.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, -10.0), Vector2(1.05, -25.0),
			Vector2(1.7, -38.0), Vector2(2.25, -42.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "foot_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, 4.0), Vector2(1.05, 11.0),
			Vector2(1.7, 17.0), Vector2(2.25, 18.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, 2.0), Vector2(1.05, 5.0),
			Vector2(1.7, 7.0), Vector2(2.25, 8.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 0.0), Vector2(0.45, 8.0), Vector2(1.05, 16.0),
			Vector2(1.7, 22.0), Vector2(2.25, 24.0)
		])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(0.45, 2.0), Vector2(1.05, 5.0),
		Vector2(1.7, 6.0), Vector2(2.25, 6.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.RIGHT, [
		Vector2(0.0, 0.0), Vector2(1.05, 1.5), Vector2(2.25, 2.0)
	])
	return animation


static func _make_getting_up(skeleton: Skeleton3D, bone_map: Dictionary, skeleton_path: NodePath) -> Animation:
	var animation := _new_animation("getting_up", 1.9, false)
	# Reverse of the sitting pose so knees and hips return smoothly to neutral.
	_add_vertical_position_track(animation, skeleton, skeleton_path, bone_map, "hips", [
		Vector2(0.0, -0.36), Vector2(0.35, -0.31), Vector2(0.95, -0.17),
		Vector2(1.5, -0.035), Vector2(1.9, 0.0)
	])
	for side in ["left", "right"]:
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, 45.0), Vector2(0.35, 42.0), Vector2(0.95, 28.0),
			Vector2(1.5, 10.0), Vector2(1.9, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_leg_" + side, Vector3.RIGHT, [
			Vector2(0.0, -42.0), Vector2(0.35, -38.0), Vector2(0.95, -25.0),
			Vector2(1.5, -10.0), Vector2(1.9, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "foot_" + side, Vector3.RIGHT, [
			Vector2(0.0, 18.0), Vector2(0.35, 17.0), Vector2(0.95, 11.0),
			Vector2(1.5, 4.0), Vector2(1.9, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "upper_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 8.0), Vector2(0.35, 7.0), Vector2(0.95, 5.0),
			Vector2(1.5, 2.0), Vector2(1.9, 0.0)
		])
		_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "lower_arm_" + side, Vector3.RIGHT, [
			Vector2(0.0, 24.0), Vector2(0.35, 22.0), Vector2(0.95, 16.0),
			Vector2(1.5, 8.0), Vector2(1.9, 0.0)
		])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "spine", Vector3.RIGHT, [
		Vector2(0.0, 6.0), Vector2(0.35, 6.0), Vector2(0.95, 5.0),
		Vector2(1.5, 2.0), Vector2(1.9, 0.0)
	])
	_add_rotation_track(animation, skeleton, skeleton_path, bone_map, "chest", Vector3.RIGHT, [
		Vector2(0.0, 2.0), Vector2(0.95, 1.5), Vector2(1.9, 0.0)
	])
	return animation
