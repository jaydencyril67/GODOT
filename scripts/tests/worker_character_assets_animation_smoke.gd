extends SceneTree

const WorkerAnimationRetargeterScript := preload("res://scripts/world/worker_animation_retargeter.gd")
const EXPECTED_ANIMATION_COUNT := 20
const EXPECTED_BONE_COUNT := 71
const CHARACTER_ASSETS: Array[Dictionary] = [
	{
		"path": "res://assets/characters/realistic/Worker.glb",
		"label": "Worker",
		"requires_retargeting": false
	},
	{
		"path": "res://assets/characters/realistic/OfficeMan.glb",
		"label": "Office Man",
		"requires_retargeting": true
	},
	{
		"path": "res://assets/characters/realistic/OfficeWoman.glb",
		"label": "Office Woman",
		"requires_retargeting": true
	}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var retargeter = WorkerAnimationRetargeterScript.new()
	if not retargeter.prepare_shared_animations() or retargeter.get_shared_animation_count() != EXPECTED_ANIMATION_COUNT:
		_fail("Worker.glb must retain all 20 source animation clips.")
		return

	for asset in CHARACTER_ASSETS:
		var scene_path := str(asset.get("path", ""))
		var label := str(asset.get("label", "character"))
		var character_scene := load(scene_path) as PackedScene
		if character_scene == null:
			_fail("Could not load preserved character asset: " + scene_path)
			return

		var character := character_scene.instantiate() as Node3D
		if character == null:
			_fail(label + " GLB did not instantiate as a Node3D scene.")
			return
		root.add_child(character)
		await process_frame

		var skeleton := _find_skeleton(character)
		if skeleton == null or skeleton.get_bone_count() != EXPECTED_BONE_COUNT:
			_fail(label + " GLB must retain its 71-bone humanoid skeleton.")
			character.free()
			return
		if _find_skinned_mesh(character) == null:
			_fail(label + " GLB must retain its imported skinned character mesh.")
			character.free()
			return

		if bool(asset.get("requires_retargeting", false)) and not retargeter.apply_to_character(character):
			_fail(label + " could not receive the shared Worker animation library.")
			character.free()
			return

		var animation_player := _find_animation_player(character)
		if animation_player == null:
			_fail(label + " has no playable AnimationPlayer.")
			character.free()
			return

		var actual_animation_count := 0
		var walk_animation_name: StringName = &""
		var has_idle_animation := false
		for animation_name in animation_player.get_animation_list():
			var short_name := _short_animation_name(animation_name).to_lower()
			if short_name in ["rest", "reset"]:
				continue
			var animation := animation_player.get_animation(animation_name)
			if animation == null or animation.get_track_count() == 0 or animation.length <= 0.0:
				_fail(label + " contains an empty or invalid animation clip: " + str(animation_name))
				character.free()
				return
			actual_animation_count += 1
			if short_name == "walk":
				walk_animation_name = animation_name
			has_idle_animation = has_idle_animation or short_name == "idle"

		if actual_animation_count != EXPECTED_ANIMATION_COUNT:
			_fail("Expected 20 playable clips for " + label + ", found " + str(actual_animation_count) + ".")
			character.free()
			return
		if walk_animation_name == &"" or not has_idle_animation:
			_fail(label + " is missing a playable walk or idle clip.")
			character.free()
			return
		if bool(asset.get("requires_retargeting", false)):
			if not bool(character.get_meta("shared_worker_animations", false)):
				_fail(label + " was not marked as using the shared Worker animation library.")
				character.free()
				return
			if int(animation_player.get_meta("shared_worker_animation_track_remap_count", 0)) <= 0:
				_fail(label + " did not remap animation tracks to its own skeleton.")
				character.free()
				return

		animation_player.play(walk_animation_name, 0.0, 1.0)
		if not animation_player.is_playing():
			_fail(label + " could not start its walk animation.")
			character.free()
			return
		character.free()
		await process_frame

	print("WORKER_CHARACTER_ASSETS_ANIMATION_SMOKE_TEST: PASS | worker_office_man_office_woman=preserved | 71_bone_rigs=verified | 20_shared_clips=playable | animation_retargeting=verified")
	quit(0)


func _find_skinned_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null and mesh_instance.skin != null:
			return mesh_instance
	for child in node.get_children():
		var found := _find_skinned_mesh(child)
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


func _fail(message: String) -> void:
	push_error("[WorkerCharacterAssetsAnimationSmoke] " + message)
	print("WORKER_CHARACTER_ASSETS_ANIMATION_SMOKE_TEST: FAIL")
	quit(1)
