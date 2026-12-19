extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const GRASS_NODE_NAMES := ["GrassClumpLeft", "GrassClumpRight"]
const EXPECTED_BLADE_COUNT := 24
const EXPECTED_FIELD_CLUMPS := 4096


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
		_fail("The old tree is still present in the World scene.")
		return

	for clump_name in GRASS_NODE_NAMES:
		var clump := world.get_node_or_null(NodePath(clump_name)) as Node3D
		if clump == null:
			_fail("Missing spawn grass clump: " + clump_name)
			return
		if clump.position.z >= 0.0 or clump.position.length() > 3.5:
			_fail("Grass clump is not positioned in front of the spawn point: " + clump_name)
			return
		if clump.get_child_count() != EXPECTED_BLADE_COUNT:
			_fail("%s does not contain 24 authored blades." % clump_name)
			return

	var field := world.get_node_or_null("GrassField") as Node3D
	if field == null:
		_fail("Missing world-wide GrassField.")
		return
	if int(field.get_meta("grass_clump_count", 0)) != EXPECTED_FIELD_CLUMPS:
		_fail("Grass field did not create the expected deterministic clump count.")
		return
	if field.get_child_count() <= 1:
		_fail("Grass field was not divided into render chunks.")
		return
	for chunk in field.get_children():
		if not chunk is MultiMeshInstance3D:
			_fail("Grass field contains a non-MultiMesh render chunk.")
			return
		var chunk_instance := chunk as MultiMeshInstance3D
		if chunk_instance.multimesh == null or chunk_instance.multimesh.instance_count <= 0:
			_fail("Grass render chunk has no instances.")
			return
		if chunk_instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Grass chunks must not cast shadows.")
			return

	print("WORLD_GRASS_FIELD_SMOKE_TEST: PASS")
	quit(0)


func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_FIELD_SMOKE_TEST: FAIL - " + reason)
	quit(1)
