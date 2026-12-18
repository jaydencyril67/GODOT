extends SceneTree

const COMPONENT_SCENE: PackedScene = preload("res://scenes/universal_worksite_component.tscn")
const LAB_SCENE: PackedScene = preload("res://scenes/universal_worksite_lab.tscn")
const SLIDER_SCENE: PackedScene = preload("res://scenes/universal_worksite_slider.tscn")
const BATTERY_WORKSITE_SCENE: PackedScene = preload("res://scenes/battery_creation_worksite.tscn")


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

	var slider_component := SLIDER_SCENE.instantiate() as Control
	if slider_component == null:
		_fail("The reusable slider scene could not be instantiated independently.")
		return
	root.add_child(slider_component)
	await process_frame
	slider_component.call("configure", {
		"label_text": "TEST RANGE",
		"minimum": 0.0,
		"maximum": 100.0,
		"increment": 5.0,
		"value": 50.0,
		"value_prefix": "$",
		"decimal_places": 0,
		"adjustment_step": 5.0
	})
	await process_frame

	var slider_track := slider_component.get_node("SliderLayout/SliderRow/TrackSlider") as HSlider
	var decrease_button := slider_component.get_node("SliderLayout/SliderRow/DecreaseButton") as Button
	var increase_button := slider_component.get_node("SliderLayout/SliderRow/IncreaseButton") as Button
	var slider_value_label := slider_component.get_node("SliderLayout/HeaderRow/ValueLabel") as Label
	if slider_track == null or decrease_button == null or increase_button == null or slider_value_label == null:
		_fail("The reusable slider must expose its range, live value and glass adjustment controls.")
		return
	if not is_equal_approx(slider_track.min_value, 0.0) or not is_equal_approx(slider_track.max_value, 100.0) or not is_equal_approx(slider_track.step, 5.0):
		_fail("The reusable slider did not apply its configurable range and increment.")
		return
	if slider_value_label.text != "$50":
		_fail("The reusable slider's value display did not apply its prefix and initial value.")
		return

	var slider_events := {"count": 0, "value": 0.0}
	slider_component.connect("value_changed", func(next_value: float) -> void:
		slider_events["count"] += 1
		slider_events["value"] = next_value
	)
	slider_track.value = 65.0
	if int(slider_events["count"]) != 1 or not is_equal_approx(float(slider_events["value"]), 65.0) or slider_value_label.text != "$65":
		_fail("Dragging the reusable slider must emit its live value and update the display label.")
		return
	increase_button.emit_signal("pressed")
	if not is_equal_approx(slider_track.value, 70.0):
		_fail("The reusable glass plus button did not adjust by the configured amount.")
		return
	decrease_button.emit_signal("pressed")
	if not is_equal_approx(slider_track.value, 65.0):
		_fail("The reusable glass minus button did not adjust by the configured amount.")
		return
	var decrease_style := decrease_button.get_theme_stylebox("normal") as StyleBoxFlat
	var increase_style := increase_button.get_theme_stylebox("normal") as StyleBoxFlat
	if decrease_style == null or increase_style == null or decrease_style.bg_color.a >= 0.3 or increase_style.border_color.a < 0.5:
		_fail("The slider's own adjustment buttons must use the same transparent glass finish when used independently.")
		return
	if decrease_button.focus_mode != Control.FOCUS_NONE or increase_button.focus_mode != Control.FOCUS_NONE:
		_fail("Reusable slider buttons must not show focus highlights.")
		return
	slider_component.queue_free()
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
	var neutral_button := lab.find_child("NeutralButton", true, false) as Button
	var mint_button := lab.find_child("MintButton", true, false) as Button
	var amber_button := lab.find_child("AmberButton", true, false) as Button
	var tint_slider := lab.find_child("SurfaceTintSlider", true, false) as Control
	if sample_display == null or neutral_button == null or mint_button == null or amber_button == null or tint_slider == null:
		_fail("The Lab's display preview or fixed glass sample buttons are missing.")
		return
	if lab.find_child("ButtonCountInput", true, false) != null or lab.find_child("ButtonCountRow", true, false) != null:
		_fail("The old button amount selector must be removed from the Lab.")

	var button_layout := lab.find_child("CenteredControlButtonLayout", true, false) as VBoxContainer
	if button_layout == null or button_layout.get_child_count() != 1:
		_fail("The Lab's fixed sample buttons must share one centered row.")
		return
	var sample_button_row := button_layout.get_child(0) as HBoxContainer
	if sample_button_row == null or sample_button_row.get_child_count() != 3:
		_fail("The Lab must show three fixed sample buttons without a count selector.")
		return

	var glass_style := mint_button.get_theme_stylebox("normal") as StyleBoxFlat
	if glass_style == null or glass_style.bg_color.a >= 0.3 or glass_style.border_color.a < 0.5:
		_fail("Mounted sample buttons must use a transparent glass fill and a bright visible edge.")
		return
	if not is_equal_approx(float(mint_button.get_theme_font_size("font_size")), 14.0):
		_fail("Mounted sample buttons must use the shared stronger typography.")
		return

	mint_button.emit_signal("pressed")
	if sample_display.color != Color("#8FC6A8"):
		_fail("The right-side glass controls did not update the left-side display.")
		return

	var lab_slider_track := tint_slider.get_node("SliderLayout/SliderRow/TrackSlider") as HSlider
	if lab_slider_track == null or not is_equal_approx(lab_slider_track.value, 100.0):
		_fail("The Lab must mount the reusable slider with its configured initial setting.")
		return
	lab_slider_track.value = 50.0
	var expected_tint := Color("#D7D2C8").lerp(Color("#8FC6A8"), 0.5)
	if not sample_display.color.is_equal_approx(expected_tint):
		_fail("The Lab's reusable slider must update the left-side preview continuously.")
		return
	lab_slider_track.value = 100.0
	if sample_display.color != Color("#8FC6A8"):
		_fail("The Lab's preview should return to the selected surface tone at full intensity.")
		return

	var late_button := Button.new()
	late_button.text = "LATE BUTTON"
	var sample_controls := lab_controls_host.get_child(0) as Control
	sample_controls.add_child(late_button)
	await process_frame
	var late_button_style := late_button.get_theme_stylebox("normal") as StyleBoxFlat
	if late_button_style == null or late_button_style.border_color.a < 0.5:
		_fail("Buttons added after mounting must receive the shared glass style automatically.")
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

	var battery_worksite := BATTERY_WORKSITE_SCENE.instantiate() as Control
	if battery_worksite == null:
		_fail("The Battery Worksite could not be instantiated.")
		return
	root.add_child(battery_worksite)
	await process_frame

	var battery_component := battery_worksite.get_node_or_null("UniversalWorksiteComponent") as Control
	if battery_component == null:
		_fail("The Battery Worksite must mount the reusable Universal Worksite Component.")
		return

	var battery_display_host := battery_component.get_node_or_null("WorksiteRoot/WorksiteMainContent/DisplayRegion/DisplayContentHost") as Control
	var battery_controls_host := battery_component.get_node_or_null("WorksiteRoot/WorksiteMainContent/ControlsRegion/ControlsScroll/ControlsContentHost") as Control
	var battery_preview := battery_worksite.find_child("BatteryModulePreview", true, false) as PanelContainer
	var battery_status := battery_worksite.find_child("BatteryFoundationStatus", true, false) as Label
	if battery_display_host == null or battery_controls_host == null:
		_fail("The Battery Worksite is missing one of the reusable Display/Controls regions.")
		return
	if battery_display_host.get_child_count() != 1 or battery_controls_host.get_child_count() != 1:
		_fail("The Battery Worksite must mount its own preview and controls content.")
		return
	if battery_preview == null or battery_status == null or battery_status.text != "WORKSITE READY":
		_fail("The Battery Worksite preview or foundation status is missing.")
		return

	var battery_progress := battery_component.get_node("WorksiteRoot/WorksiteProgress/ProgressNumber") as Label
	var battery_previous := battery_component.get_node("WorksiteRoot/PreviousStepButton") as Button
	var battery_next := battery_component.get_node("WorksiteRoot/NextStepButton") as Button
	if battery_progress == null or battery_progress.text != "STEP 1 / 1":
		_fail("The Battery Worksite must configure the shared step-progress display.")
		return
	if battery_previous == null or battery_next == null or not battery_previous.disabled or not battery_next.disabled:
		_fail("The Battery Worksite must keep undefined step navigation disabled until its workflow is designed.")
		return

	var battery_back_events := {"count": 0}
	battery_worksite.connect("back_requested", func() -> void:
		battery_back_events["count"] += 1
	)
	battery_component.get_node("WorksiteRoot/WorksiteBackButton").emit_signal("pressed")
	if int(battery_back_events["count"]) != 1:
		_fail("The Battery Worksite did not forward the reusable shell's back request.")
		return

	battery_worksite.queue_free()
	await process_frame

	print("UNIVERSAL_WORKSITE_COMPONENT_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("UNIVERSAL_WORKSITE_COMPONENT_SMOKE_TEST: FAIL - " + message)
	quit(1)
