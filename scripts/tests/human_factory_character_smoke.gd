extends SceneTree

const HUMAN_SCENE := "res://scenes/human_base_character.tscn"
const FACTORY_SCENE := "res://scenes/human_factory.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(HUMAN_SCENE) as PackedScene
	if packed == null:
		_fail("The reusable base-human scene could not be loaded.")
		return
	var human := packed.instantiate() as Node3D
	if human == null:
		_fail("The base-human scene did not instantiate as Node3D.")
		return
	root.add_child(human)
	await process_frame

	var meshes := _collect_meshes(human)
	if meshes.size() < 6:
		_fail("The base human did not build its expected batched body material surfaces.")
		return
	var triangle_count := 0
	for instance in meshes:
		if instance.mesh == null:
			continue
		for surface_index in range(instance.mesh.get_surface_count()):
			var arrays: Array = instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
				triangle_count += floori(float((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()) / 3.0)
	if triangle_count < 1000 or triangle_count > 26000:
		_fail("The generated human triangle budget is outside the expected mobile-friendly range: %d" % triangle_count)
		return

	var factory_packed := load(FACTORY_SCENE) as PackedScene
	if factory_packed == null:
		_fail("The Human Factory scene could not be loaded.")
		return
	var factory := factory_packed.instantiate() as Node3D
	if factory == null:
		_fail("The Human Factory did not instantiate.")
		return
	root.add_child(factory)
	await process_frame
	var preview := factory.get_node_or_null("HumanCharacterPreview")
	if preview == null or not preview.is_in_group("human_factory_preview"):
		_fail("The Human Factory does not contain the reusable base-human preview.")
		return

	print("HUMAN_FACTORY_CHARACTER_SMOKE_TEST: PASS | surfaces=%d | triangles=%d" % [meshes.size(), triangle_count])
	quit(0)


func _collect_meshes(node: Node) -> Array:
	var found: Array = []
	if node is MeshInstance3D:
		found.append(node)
	for child in node.get_children():
		found.append_array(_collect_meshes(child))
	return found


func _fail(message: String) -> void:
	push_error("HUMAN_FACTORY_CHARACTER_SMOKE_TEST: FAIL | " + message)
	quit(1)
