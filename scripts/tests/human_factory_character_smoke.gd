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
	var preview := factory.get_node_or_null("Character_Rotation_Pivot/HumanCharacterPreview")
	if preview == null or not preview.is_in_group("human_factory_preview"):
		_fail("The Human Factory does not contain the reusable base-human preview.")
		return

	var pivot := factory.get_node_or_null("Character_Rotation_Pivot") as Node3D
	var camera := factory.get_node_or_null("HumanFactory_Camera") as Camera3D
	if pivot == null or camera == null:
		_fail("The Human Factory is missing its preview pivot or camera.")
		return
	var initial_rotation := pivot.rotation.y
	factory.call("rotate_preview", 0.4)
	if is_equal_approx(initial_rotation, pivot.rotation.y):
		_fail("Manual preview rotation did not change the character orientation.")
		return

	var initial_zoom := camera.position.distance_to(Vector3(0.0, 1.05, 0.0))
	factory.call("set_zoom_distance", 4.2)
	var changed_zoom := camera.position.distance_to(Vector3(0.0, 1.05, 0.0))
	if changed_zoom >= initial_zoom:
		_fail("Manual preview zoom did not bring the camera closer.")
		return
	for control_name in ["RotateLeftButton", "RotateRightButton", "ZoomOutButton", "ZoomInButton", "ResetViewButton", "AutoRotateButton"]:
		if factory.find_child(control_name, true, false) == null:
			_fail("The Human Factory is missing the %s view control." % control_name)
			return

	print("HUMAN_FACTORY_CHARACTER_SMOKE_TEST: PASS | surfaces=%d | triangles=%d | orbit=verified | zoom=verified" % [meshes.size(), triangle_count])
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
