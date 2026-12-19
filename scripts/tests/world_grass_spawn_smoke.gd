extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const EXPECTED_GRASS_CLUMPS := 4096
const EXPECTED_BLADE_MESH_VERTICES := 720
const EXPECTED_MIN_CHUNKS := 40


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
	var source := load("res://scenes/grass_clump.tscn") as PackedScene
	if source == null:
		_fail("Reusable authored grass_clump.tscn could not be loaded.")
		return
	var clump := source.instantiate()
	if clump.get_child_count() != 1:
		_fail("Reusable grass clump must use one combined mesh for efficient rendering.")
		return
	var mesh_instance := clump.get_child(0) as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null:
		_fail("Reusable grass clump has no combined blade mesh.")
		return
	if mesh_instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Grass clump source must not cast shadows.")
		return
	var field := world.get_node_or_null("GrassField") as Node3D
	if field == null:
		_fail("World-wide authored GrassField scene is missing.")
		return
	var total := 0
	var chunks := 0
	for child in field.get_children():
		if not child is MultiMeshInstance3D:
			_fail("Grass field contains a non-MultiMesh chunk.")
			return
		var chunk := child as MultiMeshInstance3D
		if chunk.multimesh == null or chunk.multimesh.mesh == null:
			_fail("Grass chunk has no authored MultiMesh mesh.")
			return
		if chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Grass chunks must not cast shadows.")
			return
		if chunk.visibility_range_end <= 0.0:
			_fail("Grass chunk must have a finite visibility range.")
			return
		total += chunk.multimesh.instance_count
		chunks += 1
	if total != EXPECTED_GRASS_CLUMPS:
		_fail("Expected %d grass clumps; found %d." % [EXPECTED_GRASS_CLUMPS, total])
		return
	if chunks < EXPECTED_MIN_CHUNKS:
		_fail("Grass field is not sufficiently chunked.")
		return
	print("WORLD_GRASS_FIELD_SMOKE_TEST: PASS (%d clumps in %d MultiMesh chunks)" % [total, chunks])
	quit(0)


func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_FIELD_SMOKE_TEST: FAIL - " + reason)
	quit(1)
