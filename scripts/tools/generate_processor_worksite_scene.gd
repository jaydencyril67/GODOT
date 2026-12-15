extends SceneTree

const SCENE_PATH := "res://scenes/processor_creation_worksite.tscn"


func _initialize() -> void:
	call_deferred("_repack_authored_scene")


func _repack_authored_scene() -> void:
	var source_scene := load(SCENE_PATH) as PackedScene
	if source_scene == null:
		_fail("Could not load the existing authored Processor Worksite scene.")
		return

	var worksite := source_scene.instantiate() as Node3D
	if worksite == null:
		_fail("Could not instantiate the authored Processor Worksite scene.")
		return

	worksite.call("set_defer_initial_setup", true)
	root.add_child(worksite)
	await process_frame

	var interface_layer := worksite.get_node_or_null("ProcessorCreationWorksiteInterface") as CanvasLayer
	var selection_controls := worksite.find_child("ProcessorSelectionControls", true, false) as VBoxContainer
	var gradient_direction_panel := worksite.find_child("ProcessorGradientDirectionControls", true, false) as Control
	if interface_layer == null or selection_controls == null or gradient_direction_panel == null:
		_fail("The fixed Processor Worksite UI did not survive scene reloading.")
		return
	if selection_controls.get_child_count() != 8:
		_fail("Expected eight authored Processor Worksite steps; found %d." % selection_controls.get_child_count())
		return

	interface_layer.visible = false
	gradient_direction_panel.visible = false
	_set_scene_owners(worksite, worksite)

	var packed_scene := PackedScene.new()
	var pack_error := packed_scene.pack(worksite)
	if pack_error != OK:
		_fail("PackedScene.pack failed with error %d." % pack_error)
		return
	var save_error := ResourceSaver.save(packed_scene, SCENE_PATH)
	if save_error != OK:
		_fail("Could not save the cleaned Processor Worksite TSCN. Error %d." % save_error)
		return

	print("PROCESSOR_WORKSITE_TSCN_REPACKED: PASS")
	print("PROCESSOR_WORKSITE_AUTHORED_STEP_COUNT: %d" % selection_controls.get_child_count())
	print("PROCESSOR_WORKSITE_AUTHORED_NODE_COUNT: %d" % _count_nodes(worksite))
	quit(0)


func _set_scene_owners(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		_set_scene_owners(child, scene_root)


func _count_nodes(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _count_nodes(child)
	return total


func _fail(message: String) -> void:
	push_error(message)
	print("PROCESSOR_WORKSITE_TSCN_REPACKED: FAIL — " + message)
	quit(1)
