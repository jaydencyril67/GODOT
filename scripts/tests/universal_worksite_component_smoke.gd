extends SceneTree

const COMPONENT_SCENE: PackedScene = preload("res://scenes/universal_worksite_component.tscn")
const LAB_SCENE: PackedScene = preload("res://scenes/universal_worksite_lab.tscn")


func _initialize() -> void:
	call_deferred("_run_universal_worksite_component_test")


func _run_universal_worksite_component_test() -> void:
	print("UNIVERSAL_WORKSITE_COMPONENT_SMOKE_TEST: START")
	var component := COMPONENT_SCENE.instantiate() as Control
	if component == null:
		_fail("The authored Universal Worksite Component scene could not be instantiated.")
		return
	root.add_child(component)
	await process_frame

	component.call("configure", {
		"title": "SMOKE TEST COMPONENT",
		"subtitle": "Isolated component test",
		"sections": [
			{"id": "overview", "label": "Overview"},
			{"id": "design", "label": "Design"}
		],
		"active_section": "overview",
		"show_inspector": true
	})
	await process_frame
	if int(component.call("get_section_count")) != 2:
		_fail("The component did not build the configured navigation sections.")
		return
	if str(component.call("get_active_section_id")) != "overview":
		_fail("The component did not select its configured initial section.")
		return
	if not bool(component.call("set_active_section", "design")) or str(component.call("get_active_section_id")) != "design":
		_fail("The component could not switch between configured sections.")
		return

	var workspace_content := VBoxContainer.new()
	component.call("set_workspace_content", workspace_content)
	var workspace_host := component.get_node("OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHost") as ScrollContainer
	if workspace_host == null or workspace_content.get_parent() != workspace_host:
		_fail("The component did not mount custom content into its workspace slot.")
		return

	var inspector_content := VBoxContainer.new()
	component.call("set_inspector_content", inspector_content)
	var inspector_host := component.get_node("OuterMargin/RootColumn/BodyRow/InspectorPanel/InspectorColumn/InspectorHost") as ScrollContainer
	if inspector_host == null or inspector_content.get_parent() != inspector_host:
		_fail("The component did not mount custom content into its inspector slot.")
		return

	component.call("set_setup_progress", "SMOKE TEST PROGRESS", 65.0)
	var progress_bar := component.get_node("OuterMargin/RootColumn/FooterPanel/FooterRow/SetupProgress") as ProgressBar
	if progress_bar == null or not progress_bar.visible or not is_equal_approx(progress_bar.value, 65.0):
		_fail("The component did not expose its setup progress state.")
		return
	component.call("set_setup_progress", "", -1.0)
	if progress_bar.visible:
		_fail("The component did not hide its progress display when no setup was active.")
		return

	component.call("set_busy", true, "TEST BUSY")
	var primary_button := component.get_node("OuterMargin/RootColumn/FooterPanel/FooterRow/PrimaryActionButton") as Button
	if primary_button == null or not primary_button.disabled or not bool(component.call("is_busy")):
		_fail("The component did not lock shared actions during a busy state.")
		return
	component.call("set_busy", false)
	if primary_button.disabled or bool(component.call("is_busy")):
		_fail("The component did not return to an interactive state.")
		return

	var action_events := {"primary": 0, "secondary": 0, "back": 0}
	component.connect("primary_action_requested", func() -> void:
		action_events["primary"] += 1
	)
	component.connect("secondary_action_requested", func() -> void:
		action_events["secondary"] += 1
	)
	component.connect("back_requested", func() -> void:
		action_events["back"] += 1
	)
	primary_button.emit_signal("pressed")
	component.get_node("OuterMargin/RootColumn/FooterPanel/FooterRow/SecondaryActionButton").emit_signal("pressed")
	component.get_node("OuterMargin/RootColumn/HeaderPanel/HeaderRow/BackButton").emit_signal("pressed")
	if int(action_events["primary"]) != 1 or int(action_events["secondary"]) != 1 or int(action_events["back"]) != 1:
		_fail("One or more shared action signals did not fire.")
		return

	root.remove_child(component)
	component.queue_free()
	await process_frame

	var lab := LAB_SCENE.instantiate() as Control
	if lab == null:
		_fail("The standalone Universal Worksite Lab scene could not be instantiated.")
		return
	root.add_child(lab)
	await process_frame
	var lab_shell := lab.get_node_or_null("UniversalWorksiteComponent") as Control
	if lab_shell == null or int(lab_shell.call("get_section_count")) < 4:
		_fail("The Lab did not configure the reusable component with its demonstration sections.")
		return
	if lab_shell.get_node("OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHost").get_child_count() < 2:
		_fail("The Lab did not mount its own independent workspace content.")
		return
	if lab_shell.get_node("OuterMargin/RootColumn/BodyRow/InspectorPanel/InspectorColumn/InspectorHost").get_child_count() < 2:
		_fail("The Lab did not mount its own independent inspector content.")
		return
	var lab_back_events := {"count": 0}
	lab.connect("back_requested", func() -> void:
		lab_back_events["count"] += 1
	)
	lab_shell.get_node("OuterMargin/RootColumn/HeaderPanel/HeaderRow/BackButton").emit_signal("pressed")
	if int(lab_back_events["count"]) != 1:
		_fail("The Lab did not forward the component's back request.")
		return

	lab.queue_free()
	await process_frame
	print("UNIVERSAL_WORKSITE_COMPONENT_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("UNIVERSAL_WORKSITE_COMPONENT_SMOKE_TEST: FAIL - " + message)
	quit(1)
