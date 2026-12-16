extends RefCounted
## Reusable retargeting for the shared Worker.glb animation library.
## Character scenes stay independent of any preview/factory workspace.

const WORKER_CHARACTER_SCENE: PackedScene = preload("res://assets/characters/realistic/Worker.glb")
const EXPECTED_ANIMATION_COUNT := 20
const EXPECTED_BONE_COUNT := 71

var _shared_worker_animations: Dictionary = {}
var _shared_worker_skeleton_path := NodePath()


func prepare_shared_animations() -> bool:
	_shared_worker_animations.clear()
	_shared_worker_skeleton_path = NodePath()
	var worker_instance := WORKER_CHARACTER_SCENE.instantiate() as Node3D
	if not is_instance_valid(worker_instance):
		push_error("[WorkerAnimationRetargeter] Could not instantiate Worker.glb as the shared animation source.")
		return false

	var source_player := _find_animation_player(worker_instance)
	var source_skeleton := _find_skeleton(worker_instance)
	if source_player == null or source_skeleton == null:
		push_error("[WorkerAnimationRetargeter] Worker.glb is missing its AnimationPlayer or Skeleton3D.")
		worker_instance.free()
		return false

	var source_animation_root := source_player.get_node_or_null(source_player.root_node)
	if source_animation_root == null:
		source_animation_root = worker_instance
	_shared_worker_skeleton_path = source_animation_root.get_path_to(source_skeleton)

	for animation_name in source_player.get_animation_list():
		var short_name := _short_animation_name(animation_name)
		if short_name.to_lower() in ["rest", "reset"]:
			continue
		var source_animation := source_player.get_animation(animation_name)
		if source_animation == null or source_animation.get_track_count() == 0:
			continue
		_shared_worker_animations[short_name] = source_animation.duplicate(true)

	worker_instance.free()
	if _shared_worker_animations.size() != EXPECTED_ANIMATION_COUNT:
		push_error(
			"[WorkerAnimationRetargeter] Expected %d shared Worker animations, found %d."
			% [EXPECTED_ANIMATION_COUNT, _shared_worker_animations.size()]
		)
		return false
	return true


func apply_to_character(character_root: Node3D) -> bool:
	if _shared_worker_animations.size() != EXPECTED_ANIMATION_COUNT or _shared_worker_skeleton_path.is_empty():
		return false

	var target_skeleton := _find_skeleton(character_root)
	if target_skeleton == null or target_skeleton.get_bone_count() != EXPECTED_BONE_COUNT:
		return false

	var target_player := _find_animation_player(character_root)
	if target_player == null:
		target_player = AnimationPlayer.new()
		target_player.name = "SharedWorkerAnimationPlayer"
		character_root.add_child(target_player)
	target_player.root_node = NodePath("..")
	var target_animation_root := target_player.get_node_or_null(target_player.root_node)
	if target_animation_root == null:
		return false

	var target_skeleton_path: NodePath = target_animation_root.get_path_to(target_skeleton)
	var source_prefix := str(_shared_worker_skeleton_path)
	var target_prefix := str(target_skeleton_path)
	var library := AnimationLibrary.new()
	var remapped_track_count := 0

	for animation_name in _shared_worker_animations.keys():
		var animation := (_shared_worker_animations[animation_name] as Animation).duplicate(true) as Animation
		if animation == null:
			return false
		for track_index in range(animation.get_track_count()):
			var track_path := str(animation.track_get_path(track_index))
			var bone_separator := track_path.find(":")
			if bone_separator >= 0:
				animation.track_set_path(
					track_index,
					NodePath(target_prefix + track_path.substr(bone_separator))
				)
				remapped_track_count += 1
			elif track_path == source_prefix or track_path.begins_with(source_prefix + "/"):
				animation.track_set_path(
					track_index,
					NodePath(target_prefix + track_path.substr(source_prefix.length()))
				)
				remapped_track_count += 1
		if library.add_animation(StringName(animation_name), animation) != OK:
			return false

	if remapped_track_count <= 0:
		push_error("[WorkerAnimationRetargeter] Worker animation tracks did not match the source Skeleton3D path.")
		return false
	if target_player.has_animation_library(""):
		target_player.remove_animation_library("")
	if target_player.add_animation_library("", library) != OK:
		return false

	target_player.set_meta("shared_worker_animation_count", library.get_animation_list().size())
	target_player.set_meta("shared_worker_animation_track_remap_count", remapped_track_count)
	target_player.set_meta("shared_worker_animation_source", "Worker.glb")
	character_root.set_meta("shared_worker_animations", true)
	character_root.set_meta("shared_worker_animation_count", library.get_animation_list().size())
	return true


func get_shared_animation_count() -> int:
	return _shared_worker_animations.size()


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


func _short_animation_name(animation_name: StringName) -> String:
	var value := str(animation_name)
	var separator_index := value.rfind("/")
	return value.substr(separator_index + 1) if separator_index >= 0 else value
