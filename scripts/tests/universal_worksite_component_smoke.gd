extends SceneTree

const COMPONENT_SCENE: PackedScene = preload("res://scenes/universal_worksite_component.tscn")
const LAB_SCENE: PackedScene = preload("res://scenes/universal_worksite_lab.tscn")


func _initialize() -> void:
	call_deferred("_run_universal_worksite_component_test")


func _run_universal_worksite_component_test() -> void:
	print("UNIVERSAL_WORKSITE_COMPONENT_SMOKE_TEST: START")
	var component := COMPONENT_SCENE.instantiate() as Control
	if component == null:
		_fail("The Universal Worksite Component scene could not be instantiated.")
		return
	root.add_child(component)
	await process_frame

	component.call("configure", {
		"display_title": "DISPLAY",
		"controls_title": "CONTROLS",
		"current_step": 2,
		"total_steps": 4
	})
	await process_frame

	var worksite_main := component.get_node_or_null("WorksiteRoot/WorksiteMainContent") as HBoxContainer
	var backdrop := component.get_node_or_null("WorksiteRoot/WorksiteBackdrop") as ColorRect
	var display_host := component.get_node_or_null("WorksiteRoot/WorksiteMainContent/DisplayRegion/DisplayContentHost") as Control
	var controls_host := component.get_node_or_null("WorksiteRoot/WorksiteMainContent/ControlsRegion/ControlsScroll/ControlsContentHost") as CenterContainer
	if worksite_main == null or display_host == null or controls_host == null:
		_fail("The component must expose its left display and centered right controls regions.")
		return
	if worksite_main.get_child_count() != 2:
		_fail("The main worksite row must contain exactly two regions: Display and Controls.")
		return
	if backdrop == null or backdrop.color != Color(0.160784, 0.168627, 0.176471, 1):
		_fail("The component must use the same single grey backdrop as Phone Creation Worksite.")
		return
	if component.get_node_or_null("WorksiteRoot/WorksiteMainContent/SectionsPanel") != null or component.get_node_or_null("WorksiteRoot/WorksiteMainContent/InspectorPanel") != null:
		_fail("The old navigation rail or separate inspector panel is still present.")
		return

	var progress_label := component.get_node("WorksiteRoot/WorksiteProgress/ProgressNumber") as Label
	var progress_bar := component.get_node("WorksiteRoot/WorksiteProgress/WizardProgressBar") as ProgressBar
	if progress_label.text != "STEP 2 / 4" or progress_bar == null or not is_equal_approx(progress_bar.value, 2.0):
		_fail("The Phone Creation-style step progress did not update.")
		return

	var display_content := VBoxContainer.new()
	component.call("set_display_content", display_content)
	if display_content.get_parent() != display_host:
		_fail("The display content was not mounted in the left display region.")
		return

	var controls_content := VBoxContainer.new()
	component.call("set_controls_content", controls_content)
	if controls_content.get_parent() != controls_host:
		_fail("The controls content was not mounted in the centered right controls region.")
		return

	var five_buttons: Array[Button] = []
	for index in range(5):
		five_buttons.append(Button.new())
	component.call("set_control_buttons", five_buttons, 4)
	await process_frame

	var component_button_layout := controls_host.get_child(0) as VBoxContainer
	if component_button_layout == null or component_button_layout.get_child_count() != 2:
		_fail("Five controls must form two centered rows in the reusable component.")
		return
	var component_top_row := component_button_layout.get_child(0) as HBoxContainer
	var component_bottom_row := component_button_layout.get_child(1) as HBoxContainer
	if component_top_row == null or component_bottom_row == null:
		_fail("The reusable button layout did not create horizontal rows.")
		return
	if component_top_row.get_child_count() != 4 or component_bottom_row.get_child_count() != 1:
		_fail("Five controls must wrap as four buttons above one centered button.")
		return
	if component_top_row.alignment != BoxContainer.ALIGNMENT_CENTER or component_bottom_row.alignment != BoxContainer.ALIGNMENT_CENTER:
		_fail("Every button row must use centered alignment.")
		return

	var navigation_events := {"back": 0, "previous": 0, "next": 0}
	component.connect("back_requested", func() -> void:
		navigation_events["back"] += 1
	)
	component.connect("previous_requested", func() -> void:
		navigation_events["previous"] += 1
	)
	component.connect("next_requested", func() -> void:
		navigation_events["next"] += 1
	)
	component.call("set_step_navigation_enabled", true, true)
	component.get_node("WorksiteRoot/WorksiteBackButton").emit_signal("pressed")
	component.get_node("WorksiteRoot/PreviousStepButton").emit_signal("pressed")
	component.get_node("WorksiteRoot/NextStepButton").emit_signal("pressed")
	if navigation_events != {"back": 1, "previous": 1, "next": 1}:
		_fail("The worksite back and step navigation signals did not fire correctly.")
		return

	component.queue_free()
	await process_frame

	var lab := LAB_SCENE.instantiate() as Control
	if lab == null:
		_fail("The standalone Universal Worksite Lab could not be instantiated.")
		return
	root.add_child(lab)
	await process_frame

	var lab_component := lab.get_node_or_null("UniversalWorksiteComponent") as Control
	if lab_component == null:
		_fail("The Lab did not instantiate the reusable two-region component.")
		return

	var lab_display_host := lab_component.get_node("WorksiteRoot/WorksiteMainContent/DisplayRegion/DisplayContentHost")
	var lab_controls_host := lab_component.get_node("WorksiteRoot/WorksiteMainContent/ControlsRegion/ControlsScroll/ControlsContentHost")
	if lab_display_host.get_child_count() != 1 or lab_controls_host.get_child_count() != 1:
		_fail("The Lab must mount one display content scene and one controls content scene.")
		return

	var sample_display := lab.find_child("SampleDisplay", true, false) as ColorRect
	var mint_button := lab.find_child("MintButton", true, false) as Button
	var count_input := lab.find_child("ButtonCountInput", true, false) as SpinBox
	if sample_display == null or mint_button == null or count_input == null:
		_fail("The Lab's preview, color controls, or live button-count input is missing.")
		return
	mint_button.emit_signal("pressed")
	if sample_display.color != Color("#8FC6A8"):
		_fail("The right-side controls did not update the left-side display.")
		return

	count_input.value = 1
	await process_frame
	var button_layout := lab.find_child("CenteredControlButtonLayout", true, false) as VBoxContainer
	if button_layout == null or button_layout.get_child_count() != 1:
		_fail("One selected button must be centered in a single row.")
		return
	var one_button_row := button_layout.get_child(0) as HBoxContainer
	if one_button_row == null or one_button_row.get_child_count() != 1:
		_fail("The one-button preview must contain exactly one button.")
		return

	count_input.value = 4
	await process_frame
	button_layout = lab.find_child("CenteredControlButtonLayout", true, false) as VBoxContainer
	if button_layout == null or button_layout.get_child_count() != 1:
		_fail("Two through four buttons must remain on one centered row.")
		return
	var four_button_row := button_layout.get_child(0) as HBoxContainer
	if four_button_row == null or four_button_row.get_child_count() != 4:
		_fail("Four buttons must fit together on the first centered row.")
		return
		return

	count_input.value = 5
	await process_frame
	button_layout = lab.find_child("CenteredControlButtonLayout", true, false) as VBoxContainer
	if button_layout == null or button_layout.get_child_count() != 2:
		_fail("The fifth button must create a second row.")
		return
	var five_top_row := button_layout.get_child(0) as HBoxContainer
	var five_bottom_row := button_layout.get_child(1) as HBoxContainer
	if five_top_row.get_child_count() != 4 or five_bottom_row.get_child_count() != 1:
		_fail("Five buttons must wrap as four on top and one centered below.")
		return
		return

	count_input.value = 8
	await process_frame
	button_layout = lab.find_child("CenteredControlButtonLayout", true, false) as VBoxContainer
	if button_layout == null or button_layout.get_child_count() != 2:
		_fail("Eight buttons must create two rows.")
		return
	var eight_top_row := button_layout.get_child(0) as HBoxContainer
	var eight_bottom_row := button_layout.get_child(1) as HBoxContainer
	if eight_top_row.get_child_count() != 4 or eight_bottom_row.get_child_count() != 4:
		_fail("Eight buttons must create two centered rows of four.")
		return

	var lab_back_events := {"count": 0}
	lab.connect("back_requested", func() -> void:
		lab_back_events["count"] += 1
	)
	lab_component.get_node("WorksiteRoot/WorksiteBackButton").emit_signal("pressed")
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
