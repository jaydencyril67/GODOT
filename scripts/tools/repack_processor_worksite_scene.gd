extends SceneTree

const SCENE_PATH := "res://scenes/processor_creation_worksite.tscn"


func _initialize() -> void:
	_repack_authored_scene()


func _repack_authored_scene() -> void:
	print("PROCESSOR_WORKSITE_REPACK: loading authored scene")
	var source_scene := load(SCENE_PATH) as PackedScene
	if source_scene == null:
		_fail("Could not load the Processor Worksite scene.")
		return

	var worksite := source_scene.instantiate() as Node3D
	if worksite == null:
		_fail("Could not instantiate the Processor Worksite scene.")
		return
	if worksite.has_method("_build_interface_batched"):
		_fail("Legacy runtime interface builder still exists.")
		return

	worksite.call("set_defer_initial_setup", true)
	print("PROCESSOR_WORKSITE_REPACK: binding authored controls")
	root.add_child(worksite)

	var interface_layer := worksite.get_node_or_null("ProcessorCreationWorksiteInterface") as CanvasLayer
	var selection_controls := worksite.find_child("ProcessorSelectionControls", true, false) as VBoxContainer
	var gradient_panel := worksite.find_child("ProcessorGradientDirectionControls", true, false) as Control
	var cpu_slider := worksite.find_child("ProcessorCpuCoreSlider", true, false) as HSlider
	if interface_layer == null or selection_controls == null or gradient_panel == null or cpu_slider == null:
		_fail("The fixed Processor Worksite UI failed to bind from the authored TSCN.")
		return
	if selection_controls.get_child_count() != 8:
		_fail("Expected eight authored wizard pages; found %d." % selection_controls.get_child_count())
		return
	if worksite.find_children("*", "CanvasLayer", true, false).size() != 1:
		_fail("The Processor Worksite must have exactly one authored CanvasLayer.")
		return

	interface_layer.visible = false
	gradient_panel.visible = false
	_set_scene_owners(worksite, worksite)

	print("PROCESSOR_WORKSITE_REPACK: packing scene tree")
	var packed_scene := PackedScene.new()
	var pack_error := packed_scene.pack(worksite)
	if pack_error != OK:
		_fail("PackedScene.pack failed with error %d." % pack_error)
		return
	print("PROCESSOR_WORKSITE_REPACK: saving clean scene")
	var save_error := ResourceSaver.save(packed_scene, SCENE_PATH)
	if save_error != OK:
		_fail("Could not save the repacked Processor Worksite scene. Error %d." % save_error)
		return

	print("PROCESSOR_WORKSITE_SCENE_REPACK: PASS")
	print("PROCESSOR_WORKSITE_AUTHORED_STEPS: %d" % selection_controls.get_child_count())
	print("PROCESSOR_WORKSITE_AUTHORED_NODES: %d" % _count_nodes(worksite))
	print("PROCESSOR_WORKSITE_SCRIPT_STATE_SNAPSHOT: NONE")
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
	print("PROCESSOR_WORKSITE_SCENE_REPACK: FAIL — " + message)
	quit(1)
