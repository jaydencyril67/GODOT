extends SceneTree

const SCENE_PATH := "res://scenes/plot_worksite.tscn"
const CONTROLLER_PATH := "res://scripts/world/plot_worksite.gd"
const ARROW_SCRIPT_PATH := "res://scripts/phone_worksite_glass_arrow_button.gd"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	root.size = Vector2i(1280, 720)
	var packed_scene := load(SCENE_PATH) as PackedScene
	if packed_scene == null:
		_fail("The authored Plot Worksite scene could not be loaded.")
		return

	var overlay := packed_scene.instantiate() as CanvasLayer
	if overlay == null:
		_fail("Plot Worksite must be an authored CanvasLayer overlay.")
		return
	root.add_child(overlay)
	await process_frame
	await process_frame

	var page := overlay.get_node_or_null("PlotWorksite") as Control
	if page == null:
		_fail("The authored Plot Worksite page is missing.")
		return
	var background := page.get_node_or_null("DarkBackground") as ColorRect
	var workspace := page.get_node_or_null("ContentMargin/PageLayout/PlotWorksiteWorkspace") as HBoxContainer
	var preview_region := workspace.get_node_or_null("PlotPreviewRegion") as Control if workspace != null else null
	var controls_region := workspace.get_node_or_null("PlotControlsRegion") as VBoxContainer if workspace != null else null
	var section_heading := controls_region.get_node_or_null("PlotSectionHeaderRow/PlotSectionHeading") as Label if controls_region != null else null
	var section_counter := controls_region.get_node_or_null("PlotSectionHeaderRow/PlotSectionCounter") as Label if controls_region != null else null
	var controls_host := controls_region.get_node_or_null("PlotSectionContentHost") as Control if controls_region != null else null
	var previous_button := page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton") as Button
	var next_button := page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter/NextSectionButton") as Button
	var back_button := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button

	if background == null or workspace == null or preview_region == null or controls_region == null or section_heading == null or section_counter == null or controls_host == null or previous_button == null or next_button == null or back_button == null:
		_fail("The Plot Worksite must contain its dark background, two work areas, section header and all navigation buttons.")
		return
	if not (background.color.r < 0.2 and background.color.g < 0.2 and background.color.b < 0.2):
		_fail("Plot Worksite must retain the Construction Worksite dark charcoal background.")
		return
	if workspace.get_child_count() != 2 or workspace.get_child(0) != preview_region or workspace.get_child(1) != controls_region:
		_fail("The middle workspace must be invisibly split into exactly the left preview and right controls regions.")
		return
	if preview_region.get_child_count() != 0 or controls_host.get_child_count() != 0:
		_fail("Step 1 must leave the preview and section controls hosts empty for later work.")
		return
	if section_heading.text != "FENCE" or section_counter.text != "01  /  03":
		_fail("The Plot Worksite must open on the FENCE section and show the first of three sections.")
		return
	if previous_button.get_script() == null or previous_button.get_script().resource_path != ARROW_SCRIPT_PATH or next_button.get_script() == null or next_button.get_script().resource_path != ARROW_SCRIPT_PATH:
		_fail("Both bottom navigation buttons must reuse the Phone Worksite glass arrow button.")
		return
	if bool(previous_button.get("points_right")) or not bool(next_button.get("points_right")):
		_fail("The left and right navigation buttons must point in their matching directions.")
		return
	if not previous_button.disabled or next_button.disabled:
		_fail("The first section must disable Previous and keep Next enabled.")
		return
	if str(page.get_meta("worksite_layout", "")) != "phone_creation_split_preview_controls" or not bool(page.get_meta("standard_worksite_shell", false)):
		_fail("Plot Worksite must identify its standard split-preview/control shell.")
		return

	var scene_source := FileAccess.get_file_as_string(SCENE_PATH)
	var controller_source := FileAccess.get_file_as_string(CONTROLLER_PATH)
	if not scene_source.begins_with("[gd_scene load_steps=8 format=3]"):
		_fail("The fully authored Plot Worksite TSCN must keep its exact external/subresource load count.")
		return
	if not scene_source.contains('[node name="PlotWorksiteOverlay" type="CanvasLayer"]') or not scene_source.contains('[node name="PlotWorksite" type="Control" parent="."]'):
		_fail("Plot Worksite UI must remain an authored CanvasLayer and page in the TSCN.")
		return
	if scene_source.count("[node name=") < 18:
		_fail("The Plot Worksite layout and all navigation controls must remain authored in the TSCN.")
		return
	if controller_source.contains(".new()") or controller_source.contains("add_child(") or controller_source.contains("instantiate("):
		_fail("The Plot Worksite controller must only bind and navigate authored scene nodes, never generate UI at runtime.")
		return

	var changed_sections: Array[String] = []
	page.section_changed.connect(func(section_name: String, _section_index: int) -> void:
		changed_sections.append(section_name)
	)
	next_button.pressed.emit()
	if section_heading.text != "GATE" or section_counter.text != "02  /  03" or previous_button.disabled or next_button.disabled:
		_fail("Next must navigate from FENCE to GATE and update the right-side section header.")
		return
	next_button.pressed.emit()
	if section_heading.text != "FLOOR" or section_counter.text != "03  /  03" or not next_button.disabled:
		_fail("Next must navigate from GATE to FLOOR and disable at the final section.")
		return
	next_button.pressed.emit()
	if section_heading.text != "FLOOR":
		_fail("Navigation must not move beyond the final section.")
		return
	previous_button.pressed.emit()
	previous_button.pressed.emit()
	previous_button.pressed.emit()
	if section_heading.text != "FENCE" or not previous_button.disabled or next_button.disabled:
		_fail("Previous must return through GATE to FENCE and disable at the first section.")
		return
	if changed_sections != ["GATE", "FLOOR", "GATE", "FENCE"]:
		_fail("Section navigation must emit the matching section-changed events in order.")
		return

	var back_requested := [false]
	page.back_requested.connect(func() -> void:
		back_requested[0] = true
	)
	back_button.pressed.emit()
	if not back_requested[0]:
		_fail("The Back button must emit back_requested for its host to handle.")
		return

	print("PLOT_WORKSITE_LAYOUT_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("PLOT_WORKSITE_LAYOUT_SMOKE_TEST: FAIL - " + message)
	quit(1)
