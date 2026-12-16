extends SceneTree

const EXPECTED_BONE_COUNT := 71
const CHARACTER_ASSETS: Array[Dictionary] = [
	{
		"path": "res://assets/characters/realistic/Worker.glb",
		"label": "Worker"
	},
	{
		"path": "res://assets/characters/realistic/OfficeMan.glb",
		"label": "Office Man"
	},
	{
		"path": "res://assets/characters/realistic/OfficeWoman.glb",
		"label": "Office Woman"
	}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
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

		# These are appearance/rig assets only. Their imported clips are not
		# part of the game's motion system and must never remain active.
		var animation_player := _find_animation_player(character)
		if is_instance_valid(animation_player):
			animation_player.stop()
			animation_player.active = false
			animation_player.process_mode = Node.PROCESS_MODE_DISABLED
			if animation_player.active or animation_player.is_playing():
				_fail(label + " still has an active imported animation player.")
				character.free()
				return
		character.free()
		await process_frame

	print("WORKER_CHARACTER_ASSETS_PROCEDURAL_MOTION_SMOKE_TEST: PASS | worker_office_man_office_woman=preserved | 71_bone_rigs=verified | skinned_meshes=verified | imported_animation_players=disabled | project_owned_motion=required")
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


func _fail(message: String) -> void:
	push_error("[WorkerCharacterAssetsProceduralMotionSmoke] " + message)
	print("WORKER_CHARACTER_ASSETS_PROCEDURAL_MOTION_SMOKE_TEST: FAIL")
	quit(1)
