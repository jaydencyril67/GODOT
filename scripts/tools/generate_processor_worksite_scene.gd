extends SceneTree

const SOURCE_SCENE_PATH := "res://scenes/processor_creation_worksite.tscn"
const OUTPUT_SCENE_PATH := "res://scenes/processor_creation_worksite.tscn"


func _initialize() -> void:
	call_deferred("_generate_scene")


func _generate_scene() -> void:
	var source_scene := load(SOURCE_SCENE_PATH) as PackedScene
	if source_scene == null:
		_fail("Could not load the existing Processor Worksite root scene.")
		return

	var worksite := source_scene.instantiate() as Node3D
	if worksite == null:
		_fail("Could not instantiate the Processor Worksite root.")
		return

	worksite.call("set_defer_initial_setup", true)
	root.add_child(worksite)
	await worksite.call("_build_interface_batched")
	_add_authored_gradient_direction_panel(worksite)
	_replace_navigation_connections(worksite)
	_set_scene_owners(worksite, worksite)

	var interface_layer := worksite.get_node_or_null("ProcessorCreationWorksiteInterface") as CanvasLayer
	if interface_layer == null:
		_fail("The existing UI builder did not create its CanvasLayer.")
		return
	interface_layer.visible = false

	var packed_scene := PackedScene.new()
	var pack_error := packed_scene.pack(worksite)
	if pack_error != OK:
		_fail("PackedScene.pack failed with error %d." % pack_error)
		return

	var save_error := ResourceSaver.save(packed_scene, OUTPUT_SCENE_PATH)
	if save_error != OK:
		_fail("Could not save the authored Processor Worksite TSCN. Error %d." % save_error)
		return

	print("PROCESSOR_WORKSITE_TSCN_GENERATED: PASS")
	print("PROCESSOR_WORKSITE_AUTHORED_UI_CHILDREN: %d" % interface_layer.get_child_count())
	print("PROCESSOR_WORKSITE_AUTHORED_NODE_COUNT: %d" % _count_nodes(worksite))
	quit(0)


func _add_authored_gradient_direction_panel(worksite: Node3D) -> void:
	var host := worksite.get("processor_color_step_host") as VBoxContainer
	if host == null:
		_fail("Processor colour step host was not assigned by the UI builder.")
		return

	var panel := VBoxContainer.new()
	panel.name = "ProcessorGradientDirectionControls"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 10)
	panel.visible = false
	host.add_child(panel)

	var header := HBoxContainer.new()
	header.name = "ProcessorGradientDirectionHeader"
	header.add_theme_constant_override("separation", 7)
	panel.add_child(header)

	var back_button := Button.new()
	back_button.name = "ProcessorGradientDirectionBackButton"
	back_button.text = "‹"
	back_button.custom_minimum_size = Vector2(34, 32)
	back_button.focus_mode = Control.FOCUS_NONE
	worksite.call("_style_processor_staff_button", back_button, false)
	back_button.add_theme_font_size_override("font_size", 25)
	back_button.pressed.connect(Callable(worksite, "_return_to_processor_color_controls"))
	header.add_child(back_button)

	var title := worksite.call("_label", "GRADIENT DIRECTION", 16, Color("#D3AA6B")) as Label
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)

	var options := GridContainer.new()
	options.name = "ProcessorGradientDirectionOptions"
	options.columns = 2
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("h_separation", 8)
	options.add_theme_constant_override("v_separation", 8)
	panel.add_child(options)

	for index in range(4):
		var option := Button.new()
		option.name = "ProcessorGradientDirectionOption%d" % index
		option.text = str(worksite.call("_processor_gradient_direction_name", index))
		if index == int(worksite.get("processor_gradient_direction")):
			option.text += "  ✓"
		option.custom_minimum_size = Vector2(0, 54)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.focus_mode = Control.FOCUS_NONE
		worksite.call("_style_processor_staff_button", option, index == int(worksite.get("processor_gradient_direction")))
		option.pressed.connect(Callable(worksite, "_select_processor_gradient_direction").bind(index))
		options.add_child(option)


func _replace_navigation_connections(worksite: Node3D) -> void:
	var back_button := worksite.find_child("WorksiteBackButton", true, false) as Button
	var research_button := worksite.find_child("ProcessorResearchButton", true, false) as Button
	if back_button == null or research_button == null:
		_fail("Processor navigation buttons are missing from the generated interface.")
		return
	for connection in back_button.pressed.get_connections():
		back_button.pressed.disconnect(connection.callable)
	for connection in research_button.pressed.get_connections():
		research_button.pressed.disconnect(connection.callable)
	back_button.pressed.connect(Callable(worksite, "emit_signal").bind("back_requested"))
	research_button.pressed.connect(Callable(worksite, "emit_signal").bind("research_requested"))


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
	print("PROCESSOR_WORKSITE_TSCN_GENERATED: FAIL — " + message)
	quit(1)
