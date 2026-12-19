extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const EXPECTED_GRASS_CLUMPS := 4096
const EXPECTED_MIN_CHUNKS := 40
const EXPECTED_SPAWN_PATCH_CLUMPS := 240
const EXPECTED_SPAWN_CLUMPS := ["GrassClumpLeft", "GrassClumpRight"]


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World scene could not be loaded.")
		return
	var world := packed.instantiate()
	if world == null:
		_fail("World scene could not be instantiated.")
		return
	root.add_child(world)
	await process_frame
	await process_frame

	if world.get_node_or_null("SingleTree") != null:
		_fail("The old tree is still present.")
		return

	for clump_name in EXPECTED_SPAWN_CLUMPS:
		var spawn_clump := world.get_node_or_null(NodePath(clump_name)) as Node3D
		if spawn_clump == null:
			_fail("Missing original spawn clump: " + clump_name)
			return

	var source := load("res://scenes/grass_clump.tscn") as PackedScene
	if source == null:
		_fail("Reusable authored grass_clump.tscn could not be loaded.")
		return
	var clump := source.instantiate()
	if clump.get_child_count() != 1:
		_fail("Reusable grass clump must use one combined mesh for efficient rendering.")
		return
	var mesh_instance := clump.get_child(0) as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() < 1:
		_fail("Reusable grass clump has no importable combined blade mesh.")
		return
	if not mesh_instance.material_override is ShaderMaterial:
		_fail("Reusable grass clump lost its multigradient green material.")
		return
	if mesh_instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Grass clump source must not cast shadows.")

	var field := world.get_node_or_null("GrassField") as Node3D
	if field == null:
		_fail("World-wide authored GrassField scene is missing.")
		return
	var total := 0
	var chunks := 0
	var spawn_patch := field.get_node_or_null("GrassSpawnPatch") as MultiMeshInstance3D
	if spawn_patch == null or spawn_patch.multimesh == null:
		_fail("A visible grass patch directly in front of the spawn is missing.")
		return
	if spawn_patch.multimesh.instance_count != EXPECTED_SPAWN_PATCH_CLUMPS:
		_fail("Expected %d visible spawn patch clumps; found %d." % [EXPECTED_SPAWN_PATCH_CLUMPS, spawn_patch.multimesh.instance_count])
		return
	if spawn_patch.position.distance_to(Vector3(0, 0, -16)) > 0.01:
		_fail("Spawn grass patch is not placed directly in front of the player.")
		return
	if spawn_patch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Spawn grass patch must not cast shadows.")
		return
	if spawn_patch.custom_aabb.size.x < 25.0 or spawn_patch.custom_aabb.size.z < 25.0:
		_fail("Spawn grass patch culling bounds are too small.")
		return
	for child in field.get_children():
		if not child is MultiMeshInstance3D:
			_fail("Grass field contains a non-MultiMesh chunk.")
			return
		var chunk := child as MultiMeshInstance3D
		if chunk == spawn_patch:
			continue
		if chunk.multimesh == null or chunk.multimesh.mesh == null:
			_fail("Grass chunk has no authored MultiMesh mesh.")
			return
		if chunk.multimesh.transform_array.size() != chunk.multimesh.instance_count * 4:
			_fail("Grass chunk transform data does not contain four Vector3 values per instance.")
			return
		if chunk.multimesh.mesh.get_surface_count() < 1:
			_fail("Grass chunk mesh has no renderable surface.")
			return
		if chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Grass chunks must not cast shadows.")
			return
		if chunk.visibility_range_end <= 0.0:
			_fail("Grass chunk must have a finite visibility range.")
			return
		if chunk.custom_aabb.size.x < 100.0 or chunk.custom_aabb.size.z < 100.0:
			_fail("Grass chunk is missing a culling bound large enough for its distributed instances.")
			return
		if chunk.position.length() < 1.0:
			_fail("Grass chunk is missing its own culling centre.")
			return
		total += chunk.multimesh.instance_count
		chunks += 1
	if total != EXPECTED_GRASS_CLUMPS:
		_fail("Expected %d grass clumps; found %d." % [EXPECTED_GRASS_CLUMPS, total])
		return
	if chunks < EXPECTED_MIN_CHUNKS:
		_fail("Grass field is not sufficiently chunked.")
		return
	print("WORLD_GRASS_SPAWN_SMOKE_TEST: PASS (%d world clumps + %d spawn clumps in %d MultiMesh chunks)" % [total, EXPECTED_SPAWN_PATCH_CLUMPS, chunks + 1])
	quit(0)


func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_FIELD_SMOKE_TEST: FAIL - " + reason)
	quit(1)
