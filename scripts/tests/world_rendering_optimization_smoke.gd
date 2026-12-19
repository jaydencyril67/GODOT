extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const EXPECTED_VERTEX_COUNT := (128 + 1) * (104 + 1)
const EXPECTED_INDEX_COUNT := 128 * 104 * 6

var _world_under_test: Node3D


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World scene could not be loaded.")
		return
	_world_under_test = packed.instantiate() as Node3D
	if _world_under_test == null:
		_fail("World scene did not instantiate as Node3D.")
		return
	root.add_child(_world_under_test)
	await process_frame
	await process_frame

	var rocky_ground := _world_under_test.get_node_or_null("RockyGround/GroundFloor") as MeshInstance3D
	var asphalt_ground := _world_under_test.get_node_or_null("RockyGround/AsphaltGround") as MeshInstance3D
	if rocky_ground == null or rocky_ground.mesh == null:
		_fail("Rocky ground mesh did not build at World startup.")
		return
	var rocky_arrays: Array = rocky_ground.mesh.surface_get_arrays(0)
	if rocky_arrays[Mesh.ARRAY_VERTEX].size() != EXPECTED_VERTEX_COUNT:
		_fail("Rocky ground is not using the expected shared grid vertex count.")
		return
	if rocky_arrays[Mesh.ARRAY_INDEX].size() != EXPECTED_INDEX_COUNT:
		_fail("Rocky ground index buffer has an unexpected size.")
		return

	if asphalt_ground == null or asphalt_ground.mesh != null or asphalt_ground.visible:
		_fail("Hidden asphalt ground should remain unbuilt and invisible at startup.")
		return
	_world_under_test.call("_toggle_ground_type")
	if not asphalt_ground.visible or asphalt_ground.mesh == null:
		_fail("Selecting asphalt did not build and reveal its ground mesh.")
		return
	var asphalt_arrays: Array = asphalt_ground.mesh.surface_get_arrays(0)
	if asphalt_arrays[Mesh.ARRAY_VERTEX].size() != EXPECTED_VERTEX_COUNT:
		_fail("Asphalt ground is not using the expected shared grid vertex count.")
		return
	if asphalt_arrays[Mesh.ARRAY_INDEX].size() != EXPECTED_INDEX_COUNT:
		_fail("Asphalt index buffer has an unexpected size.")
		return
	var cached_mesh_id := asphalt_ground.mesh.get_instance_id()

	_world_under_test.call("_toggle_ground_type")
	if not rocky_ground.visible or asphalt_ground.visible:
		_fail("Switching back did not restore the rocky ground.")
		return
	_world_under_test.call("_toggle_ground_type")
	if asphalt_ground.mesh.get_instance_id() != cached_mesh_id:
		_fail("Asphalt ground was regenerated instead of reusing its cached mesh.")
		return

	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (%d vertices and %d indices per ground; asphalt generated on first selection and cached)" % [EXPECTED_VERTEX_COUNT, EXPECTED_INDEX_COUNT])
	call_deferred("_cleanup_and_exit", 0)


func _fail(reason: String) -> void:
	push_error("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: FAIL - " + reason)
	call_deferred("_cleanup_and_exit", 1)


func _cleanup_and_exit(exit_code: int) -> void:
	if is_instance_valid(_world_under_test):
		_world_under_test.queue_free()
		_world_under_test = null
	await process_frame
	await process_frame
	quit(exit_code)
