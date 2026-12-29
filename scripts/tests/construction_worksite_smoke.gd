extends SceneTree

const SCENE_PATH := "res://scenes/construction_worksite.tscn"
const WORLD_PATH := "res://scenes/World.tscn"
const ROOM_LAYOUT_CALCULATOR := preload("res://scripts/world/building_room_layout.gd")

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	if not await _run_building_door_geometry_test():
		return
	if not await _run_room_window_geometry_test():
		return
	var packed_scene := load(SCENE_PATH) as PackedScene


	if packed_scene == null:
		_fail("Construction Worksite scene could not be loaded.")
		return
	var worksite_layer := packed_scene.instantiate() as CanvasLayer
	if worksite_layer == null:
		_fail("Construction Worksite scene root is not its authored CanvasLayer.")
		return
	var page := worksite_layer.get_node_or_null("ConstructionWorksite") as Control
	if page == null:
		_fail("Construction Worksite authored Control page is missing.")
		return

	root.size = Vector2i(1280, 720)
	root.add_child(worksite_layer)
	await process_frame
	await process_frame

	var header := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/Header") as Label
	var back_button := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button
	var grid := page.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid") as GridContainer
	if header == null or header.text != "CONSTRUCTION WORKSITE" or back_button == null:
		_fail("The page header or Back to World button is missing.")
		return
	var primary_button := page.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid/PlotCard/CardContent/OpenWorksiteButton") as Button
	if primary_button == null or back_button.get_theme_stylebox("normal") != primary_button.get_theme_stylebox("normal") or back_button.get_theme_stylebox("hover") != primary_button.get_theme_stylebox("hover") or back_button.get_theme_stylebox("pressed") != primary_button.get_theme_stylebox("pressed"):
		_fail("Back to World must use the same normal, hover and pressed button design as the worksite actions.")
		return
	if grid == null or grid.columns != 2 or grid.get_child_count() != 4:
		_fail("The worksite page must mirror Create Product Studio with four authored cards in a two-column grid.")
		return
	var expected := [
		{"node": "PlotCard", "title": "PLOT", "signal": "PLOT", "active": true},
		{"node": "BuildingCard", "title": "BUILDING", "signal": "BUILDING", "active": true},
		{"node": "ExploreCard", "title": "EXPLORE", "signal": "", "active": false},
		{"node": "MarketCard", "title": "MARKET", "signal": "", "active": false}
	]
	for entry in expected:
		var card := grid.get_node_or_null(entry.node) as PanelContainer
		if card == null:
			_fail("A named construction card is missing: " + entry.node)
			return
		var content := card.get_node_or_null("CardContent") as VBoxContainer
		var title := content.get_node_or_null("CardTitle") as Label if content != null else null
		var action := content.get_node_or_null("OpenWorksiteButton") as Button if content != null else null
		if title == null or title.text != entry.title or action == null:
			_fail("Each card must have its title, description layout and Open Worksite button.")
			return
		if card.size.x < 300.0 or card.size.y < 130.0:
			_fail("All four cards must retain a usable, evenly expanding landscape layout.")
			return
		if card.get_theme_stylebox("panel") == null:
			_fail("Each card must retain its individual authored card color.")
			return

	var received: Array[String] = []
	page.connect("worksite_requested", func(name: String) -> void:
		received.append(name)
	)
	for entry in expected:
		var button := grid.get_node(entry.node + "/CardContent/OpenWorksiteButton") as Button
		if entry.active:
			if button.disabled:
				_fail(entry.title + " must remain active.")
				return
			button.pressed.emit()
		else:
			if not button.disabled:
				_fail(entry.title + " must remain dormant.")
				return
	if received != ["PLOT", "BUILDING"]:
		_fail("Plot and Building must emit their active worksite navigation requests.")
		return

	var scene_source := FileAccess.get_file_as_string(SCENE_PATH)
	var controller_source := FileAccess.get_file_as_string("res://scripts/construction_worksite.gd")
	if not scene_source.contains('[node name="ConstructionWorksiteOverlay" type="CanvasLayer"]') or not scene_source.contains('[node name="ConstructionWorksite" type="Control" parent="."]'):
		_fail("Construction Worksite must be a fully authored CanvasLayer scene with its page Control in the TSCN.")
		return
	if controller_source.contains(".new()") or controller_source.contains("add_child(") or controller_source.contains("instantiate("):
		_fail("Construction Worksite controller must not generate UI nodes at runtime.")
		return
	if scene_source.count('[node name=') < 35:
		_fail("Construction Worksite cards, labels and buttons must remain authored in its TSCN.")
		return

	var background := page.get_node_or_null("DarkBackground") as ColorRect
	if background == null or not (background.color.r < 0.2 and background.color.g < 0.2 and background.color.b < 0.2):
		_fail("The page background must remain dark grey.")
		return
	if page.get_node_or_null("ContentMargin/PageLayout/WorksiteScroll") != null:
		_fail("The four-card grid must remain the authored two-column Create Product Studio layout, without a horizontal scroller.")
		return

	var back_requested := [false]
	page.back_requested.connect(func() -> void:
		back_requested[0] = true
	)
	back_button.pressed.emit()
	if not back_requested[0]:
		_fail("Back to World must emit its navigation signal.")
		return

	var world_scene := load(WORLD_PATH) as PackedScene
	if world_scene == null:
		_fail("World scene could not be loaded.")
		return
	var world := world_scene.instantiate()
	root.add_child(world)
	# WorldPhone builds its authored-in-code screen in bounded asynchronous batches.
	# Wait for the actual Project app control rather than sampling it one frame too early.
	for frame_index in range(120):
		if world.find_child("ProjectAppIcon", true, false) != null:
			break
		await process_frame
	var controls := world.get_node_or_null("WorldControlsLayer/WorldControls") as Control
	var duplicate_button := world.find_child("OpenConstructionWorksite", true, false)
	var phone_controller := world.get_node_or_null("WorldPhone")
	var project_icon := world.find_child("ProjectAppIcon", true, false) as Button
	if controls == null or duplicate_button != null or phone_controller == null or project_icon == null or not phone_controller.has_signal("project_launch_requested") or not world.has_signal("construction_worksite_requested"):
		_fail("World must remove the duplicate top-level worksite button and retain the phone Project app.")
		return
	var project_requested := [false]
	phone_controller.project_launch_requested.connect(func() -> void:
		project_requested[0] = true
	)
	project_icon.pressed.emit()
	if not project_requested[0]:
		_fail("The phone Project app must request the Create page, not launch a worksite directly.")
		return
		return
	# The Project icon appears before the phone UI builder finishes its later batches.
	# Keep the world alive until the asynchronous builder has completed so the test
	# does not free its script owner while a process_frame await is still pending.
	var phone_ui_ready := false
	for frame_index in range(120):
		if phone_controller.get_meta("phone_ui_build_complete", false):
			phone_ui_ready = true
			break
		await process_frame
	if not phone_ui_ready:
		_fail("World phone UI did not finish its batched construction before teardown.")
		return

	var building_scene := load("res://scenes/building_worksite.tscn") as PackedScene
	if building_scene == null:
		_fail("The authored Building Worksite scene could not be loaded.")
		return
	var building_layer := building_scene.instantiate() as CanvasLayer
	var building_page := building_layer.get_node_or_null("BuildingWorksite") as Control if building_layer != null else null
	if building_page == null:
		_fail("Building Worksite must be an authored CanvasLayer with its page Control.")
		return
	root.add_child(building_layer)
	await process_frame
	await process_frame
	var building_header := building_page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/Header") as Label
	var building_back := building_page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToConstruction") as Button
	var preview_region := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingPreviewRegion")
	var controls_region := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion")
	var footer_region := building_page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter") as HBoxContainer
	var building_previous := building_page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton") as Button
	var building_next := building_page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter/NextSectionButton") as Button
	var section_heading := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionHeaderRow/BuildingSectionHeading") as Label
	var shape_selector := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector")
	var shape_label := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/BuildingShapeHeading") as Label
	var shape_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/PreviousBuildingShapeButton") as Button
	var shape_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/NextBuildingShapeButton") as Button
	var floor_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent") as Control
	var floor_slider := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/FloorCountSlider") as BuildingFloorCustomSlider
	var floor_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountValue") as Label
	var floor_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/PreviousFloorButton") as Button
	var floor_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/NextFloorButton") as Button
	var body_type_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent") as Control
	var body_type_label := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/BodyTypeHeading") as Label
	var body_type_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/PreviousBodyTypeButton") as Button
	var body_type_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/NextBodyTypeButton") as Button
	var width_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent") as Control
	var width_slider := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent/BuildingWidthLayout/BuildingWidthSelector/BuildingWidthSlider") as BuildingFloorCustomSlider
	var width_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent/BuildingWidthLayout/BuildingWidthValue") as Label
	var width_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent/BuildingWidthLayout/BuildingWidthSelector/PreviousBuildingWidthButton") as Button
	var width_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent/BuildingWidthLayout/BuildingWidthSelector/NextBuildingWidthButton") as Button
	var depth_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent") as Control
	var depth_slider := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent/BuildingDepthLayout/BuildingDepthSelector/BuildingDepthSlider") as BuildingFloorCustomSlider
	var depth_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent/BuildingDepthLayout/BuildingDepthValue") as Label
	var depth_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent/BuildingDepthLayout/BuildingDepthSelector/PreviousBuildingDepthButton") as Button
	var depth_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent/BuildingDepthLayout/BuildingDepthSelector/NextBuildingDepthButton") as Button
	var navigation_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent") as Control
	var rooms_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent") as Control
	var rooms_slider := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/RoomsPerFloorSlider") as BuildingFloorCustomSlider
	var rooms_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorValue") as Label
	var rooms_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/PreviousRoomsPerFloorButton") as Button
	var rooms_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/NextRoomsPerFloorButton") as Button
	var floor_design_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent") as Control
	var floor_design_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent/FloorDesignSelector/FloorDesignHeading") as Label
	var floor_design_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent/FloorDesignSelector/PreviousFloorDesignButton") as Button
	var floor_design_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent/FloorDesignSelector/NextFloorDesignButton") as Button
	var floor_design_selector := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent/FloorDesignSelector") as HBoxContainer
	var doors_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent") as Control
	var balcony_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent") as Control
	var building_color_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent") as Control
	var internal_layout_host := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/InternalLayoutContent") as Control
	var layout_type_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/InternalLayoutContent/InternalLayoutOptions/LayoutTypeSelector/LayoutTypeSwitchRow/LayoutTypeValue") as Label
	var layout_type_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/InternalLayoutContent/InternalLayoutOptions/LayoutTypeSelector/LayoutTypeSwitchRow/PreviousInternalLayoutButton") as Button
	var layout_type_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/InternalLayoutContent/InternalLayoutOptions/LayoutTypeSelector/LayoutTypeSwitchRow/NextInternalLayoutButton") as Button
	var corridor_layout_selector := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/InternalLayoutContent/InternalLayoutOptions/CorridorLayoutSelector") as Control
	var layout_type_switch_row := layout_type_value.get_parent() as Control if layout_type_value != null else null
	var building_color_mode_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorSelector/BuildingColorModeValue") as Label
	var building_color_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorSelector/PreviousBuildingColorModeButton") as Button
	var building_color_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorSelector/NextBuildingColorModeButton") as Button
	var building_color_picker_row := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorScroll/BuildingColorPickers") as HBoxContainer
	var primary_color_panel := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorScroll/BuildingColorPickers/PrimaryColorPanel") as VBoxContainer
	var primary_color_picker := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorScroll/BuildingColorPickers/PrimaryColorPanel/PrimaryColorPicker") as BuildingWorksiteColorBoxPicker
	var gradient_color_panel := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorScroll/BuildingColorPickers/GradientColorPanel") as VBoxContainer
	var gradient_color_picker := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout/BuildingColorScroll/BuildingColorPickers/GradientColorPanel/GradientColorPicker") as BuildingWorksiteColorBoxPicker
	var balcony_selector := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent/BalconyLayout/BalconyFloorSelector") as HBoxContainer
	var balcony_floor_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent/BalconyLayout/BalconyFloorSelector/BalconyFloorValue") as Label
	var balcony_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent/BalconyLayout/BalconyFloorSelector/PreviousBalconyFloorButton") as Button
	var balcony_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent/BalconyLayout/BalconyFloorSelector/NextBalconyFloorButton") as Button
	var balcony_select := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent/BalconyLayout/SelectBalconyButton") as Button
	var door_design_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorDesignSelector/DoorDesignSwitchRow/DoorDesignValue") as Label
	var door_design_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorDesignSelector/DoorDesignSwitchRow/PreviousDoorDesignButton") as Button
	var door_design_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorDesignSelector/DoorDesignSwitchRow/NextDoorDesignButton") as Button
	var door_type_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorTypeSelector/DoorTypeSwitchRow/DoorTypeValue") as Label
	var door_type_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorTypeSelector/DoorTypeSwitchRow/PreviousDoorTypeButton") as Button
	var door_type_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorTypeSelector/DoorTypeSwitchRow/NextDoorTypeButton") as Button
	var stairs_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/StairsValue") as Label
	var stairs_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/PreviousStairsButton") as Button
	var stairs_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/NextStairsButton") as Button
	var elevator_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/ElevatorValue") as Label
	var elevator_previous := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/PreviousElevatorButton") as Button
	var elevator_next := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/NextElevatorButton") as Button
	if building_header == null or building_header.text != "BUILDING WORKSITE" or building_back == null or preview_region == null or controls_region == null or footer_region == null or building_previous == null or building_next == null:
		_fail("Building Worksite must retain the Plot Worksite shell structure and header/back navigation.")
		return
	if preview_region.get_child_count() != 0 or controls_region.get_child_count() != 14 or footer_region.get_child_count() != 3 or building_page.find_children("*", "Button", true, false).size() != 33:
		_fail("Building Worksite must keep the preview empty, retain all thirteen sections and shell navigation, and omit the two removed corridor-shape buttons.")
		return
	for building_button in building_page.find_children("*", "Button", true, false):
		if building_button.mouse_filter != Control.MOUSE_FILTER_STOP:
			_fail("Every Building Worksite button must own a touch hit area.")
			return
	if floor_slider.mouse_filter != Control.MOUSE_FILTER_STOP or width_slider == null or width_slider.mouse_filter != Control.MOUSE_FILTER_STOP or depth_slider == null or depth_slider.mouse_filter != Control.MOUSE_FILTER_STOP or rooms_slider == null or rooms_slider.mouse_filter != Control.MOUSE_FILTER_STOP:
		_fail("Both custom Building Worksite sliders must receive direct touch and drag input.")
		return
	if controls_region.mouse_filter != Control.MOUSE_FILTER_PASS:
		_fail("Building Worksite control containers must pass input through to their buttons.")
		return
	if section_heading == null or section_heading.text != "BUILDING SHAPE" or shape_selector == null or shape_label == null or shape_label.text != "SQUARED" or shape_previous == null or shape_next == null:
		_fail("Building Shape section must expose Squared/Circular choices without a dummy Select button.")
		return

	if shape_previous.get_script() == null or shape_next.get_script() == null or shape_previous.get("points_right") != false or shape_next.get("points_right") != true:
		_fail("Building Shape choices must use the shared left/right glass arrow controls.")
		return
	if not building_previous.get_script() is Script or not building_next.get_script() is Script or building_previous.get("points_right") != false or building_next.get("points_right") != true:
		_fail("Building Worksite footer buttons must use the shared circular glass-arrow design with correct left/right directions.")
		return
	var default_room_capacity := ROOM_LAYOUT_CALCULATOR.calculate_max_rooms(6.0, 6.0, "CORRIDOR", "SQUARED")
	var expected_even_room_capacity: int = default_room_capacity - posmod(default_room_capacity, 2)
	var expected_initial_rooms: int = 0 if expected_even_room_capacity < 2 else 2
	var expected_rooms_slider_min: float = 0.0 if expected_even_room_capacity < 2 else 2.0
	var navigation_color_checks := {
		"navigation_host_missing": navigation_host == null,
		"navigation_host_visible": navigation_host != null and navigation_host.visible,
		"rooms_host_missing": rooms_host == null,
		"rooms_host_visible": rooms_host != null and rooms_host.visible,
		"rooms_slider_missing": rooms_slider == null,
		"rooms_value_missing_or_wrong": rooms_value == null or rooms_value.text != str(expected_initial_rooms),
		"rooms_previous_missing": rooms_previous == null,
		"rooms_next_missing": rooms_next == null,
		"floor_design_host_missing": floor_design_host == null,
		"floor_design_host_visible": floor_design_host != null and floor_design_host.visible,
		"floor_design_value_missing_or_wrong": floor_design_value == null or floor_design_value.text != "Floor 1",
		"floor_design_previous_missing": floor_design_previous == null,
		"floor_design_next_missing": floor_design_next == null,
		"floor_design_selector_missing_or_wrong_size": floor_design_selector == null or floor_design_selector.get_child_count() != 3,
		"doors_host_missing_or_visible": doors_host == null or doors_host.visible,
		"door_design_value_missing_or_wrong": door_design_value == null or door_design_value.text != "WOOD",
		"door_design_previous_missing": door_design_previous == null,
		"door_design_next_missing": door_design_next == null,
		"door_type_value_missing_or_wrong": door_type_value == null or door_type_value.text != "SWING",
		"door_type_previous_missing": door_type_previous == null,
		"door_type_next_missing": door_type_next == null,
		"balcony_host_missing_or_visible": balcony_host == null or balcony_host.visible,
		"balcony_selector_missing_or_wrong_size": balcony_selector == null or balcony_selector.get_child_count() != 3,
		"balcony_floor_value_missing_or_wrong": balcony_floor_value == null or balcony_floor_value.text != "Floor 1",
		"balcony_previous_missing": balcony_previous == null,
		"balcony_next_missing": balcony_next == null,
		"balcony_select_missing_or_wrong_state": balcony_select == null or balcony_select.text != "SELECT" or balcony_select.button_pressed,
		"building_color_host_missing_or_visible": building_color_host == null or building_color_host.visible,
		"building_color_mode_missing_or_wrong": building_color_mode_value == null or building_color_mode_value.text != "PLAIN",
		"building_color_previous_missing": building_color_previous == null,
		"building_color_next_missing": building_color_next == null,
		"building_color_picker_row_missing": building_color_picker_row == null,
		"primary_color_panel_missing": primary_color_panel == null,
		"primary_color_picker_missing": primary_color_picker == null,
		"gradient_color_panel_missing_or_visible": gradient_color_panel == null or gradient_color_panel.visible,
		"gradient_color_picker_missing": gradient_color_picker == null,
		"stairs_value_missing_or_wrong": stairs_value == null or stairs_value.text != "0",
		"stairs_previous_missing": stairs_previous == null,
		"stairs_next_missing": stairs_next == null,
		"elevator_value_missing_or_wrong": elevator_value == null or elevator_value.text != "0",
		"elevator_previous_missing": elevator_previous == null,
		"elevator_next_missing": elevator_next == null
	}
	var failed_navigation_color_checks: Array[String] = []
	for check_name in navigation_color_checks:
		if bool(navigation_color_checks[check_name]):
			failed_navigation_color_checks.append(check_name)
	if not failed_navigation_color_checks.is_empty():
		_fail("Navigation and Building Color initial-state checks failed: " + ", ".join(PackedStringArray(failed_navigation_color_checks)) + ".")
		return
	if internal_layout_host == null or internal_layout_host.visible or layout_type_value == null or layout_type_value.text != "CORRIDOR" or layout_type_previous == null or layout_type_next == null or corridor_layout_selector != null or layout_type_switch_row == null or str(internal_layout_host.get_meta("layout_options", "")) != "corridor_no_corridor" or str(layout_type_switch_row.get_meta("selection_mode", "")) != "corridor_no_corridor":
		_fail("Internal Layout must expose only the Corridor and No Corridor choices, with no additional layout selector.")
		return
	if floor_slider.min_value != 1.0 or floor_slider.max_value != 30.0 or floor_slider.step != 1.0 or floor_slider.value != 1.0:
		_fail("Custom floor slider must span integer values 1 through 30.")
		return
	if floor_slider.get_script() == null or floor_slider.get_script().resource_path != "res://scripts/world/building_floor_custom_slider.gd" or floor_slider.get_node_or_null("Track") is not Panel or floor_slider.get_node_or_null("Fill") is not Panel or floor_slider.get_node_or_null("Thumb") is not Panel:
		_fail("Floor selector must use its custom authored metal track, fill and thumb instead of a Godot default slider.")
		return
	if width_slider.min_value != 6.0 or width_slider.max_value != 80.0 or width_slider.step != 2.0 or width_slider.value != 6.0 or width_slider.horizontal:
		_fail("Building Width custom slider must use vertical even values from 6 through 80 metres in steps of two.")
		return
	if floor_slider.custom_minimum_size.y != 320.0 or width_slider.custom_minimum_size.y != 320.0 or depth_slider.custom_minimum_size.y != 320.0 or rooms_slider.custom_minimum_size.y != 320.0:
		_fail("All Building Worksite vertical sliders, including Rooms per Floor, must use the same 320 px length.")
		return
	if width_slider.get_script() == null or width_slider.get_script().resource_path != "res://scripts/world/building_floor_custom_slider.gd" or width_slider.get_node_or_null("Track") is not Panel or width_slider.get_node_or_null("Fill") is not Panel or width_slider.get_node_or_null("Thumb") is not Panel:
		_fail("Building Width must use the same custom authored metal slider parts as Number of Floors.")
		return
	if depth_slider.min_value != 6.0 or depth_slider.max_value != 100.0 or depth_slider.step != 2.0 or depth_slider.value != 6.0 or depth_slider.horizontal:
		_fail("Building Depth custom slider must use vertical even values from 6 through 100 metres in steps of two.")
		return
	if depth_slider.get_script() == null or depth_slider.get_script().resource_path != "res://scripts/world/building_floor_custom_slider.gd" or depth_slider.get_node_or_null("Track") is not Panel or depth_slider.get_node_or_null("Fill") is not Panel or depth_slider.get_node_or_null("Thumb") is not Panel:
		_fail("Building Depth must use the same custom authored metal slider parts as Floors and Width.")
		return
	var floor_track := floor_slider.get_node_or_null("Track") as Panel
	var floor_fill := floor_slider.get_node_or_null("Fill") as Panel
	var floor_thumb := floor_slider.get_node_or_null("Thumb") as Panel
	var width_track := width_slider.get_node_or_null("Track") as Panel
	var width_fill := width_slider.get_node_or_null("Fill") as Panel
	var width_thumb := width_slider.get_node_or_null("Thumb") as Panel
	var depth_track := depth_slider.get_node_or_null("Track") as Panel
	var depth_fill := depth_slider.get_node_or_null("Fill") as Panel
	var depth_thumb := depth_slider.get_node_or_null("Thumb") as Panel
	var rooms_track := rooms_slider.get_node_or_null("Track") as Panel
	var rooms_fill := rooms_slider.get_node_or_null("Fill") as Panel
	var rooms_thumb := rooms_slider.get_node_or_null("Thumb") as Panel
	if floor_track.get_theme_stylebox("panel") == null or floor_fill.get_theme_stylebox("panel") == null or floor_thumb.get_theme_stylebox("panel") == null or floor_track.get_theme_stylebox("panel") != width_track.get_theme_stylebox("panel") or floor_fill.get_theme_stylebox("panel") != width_fill.get_theme_stylebox("panel") or floor_thumb.get_theme_stylebox("panel") != width_thumb.get_theme_stylebox("panel") or floor_track.get_theme_stylebox("panel") != depth_track.get_theme_stylebox("panel") or floor_fill.get_theme_stylebox("panel") != depth_fill.get_theme_stylebox("panel") or floor_thumb.get_theme_stylebox("panel") != depth_thumb.get_theme_stylebox("panel") or floor_track.get_theme_stylebox("panel") != rooms_track.get_theme_stylebox("panel") or floor_fill.get_theme_stylebox("panel") != rooms_fill.get_theme_stylebox("panel") or floor_thumb.get_theme_stylebox("panel") != rooms_thumb.get_theme_stylebox("panel"):
		_fail("Every Building Worksite slider must share the same authored button-matched metal and gold styling.")
		return
	if rooms_slider.min_value != expected_rooms_slider_min or rooms_slider.max_value != float(expected_even_room_capacity) or rooms_slider.step != 2.0 or rooms_slider.value != float(expected_initial_rooms) or rooms_slider.horizontal:
		_fail("Rooms per Floor must expose only even selections up to the calculated even capacity for the 6 m x 6 m Straight Corridor footprint, including zero when fewer than two rooms fit.")
		return
	if default_room_capacity <= 0 and (not rooms_previous.disabled or not rooms_next.disabled):
		_fail("Rooms per Floor step controls must be disabled when the selected building footprint cannot fit a valid room.")
		return
	var rooms_capacity_value := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsCapacityValue") as Label
	if rooms_capacity_value == null or not rooms_capacity_value.text.contains("Maximum supported: " + str(default_room_capacity) + " room"):
		_fail("Rooms per Floor must display the capacity calculated for the selected width, depth and layout.")
		return
	var circular_corridor_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(20.0, 15.0, "CORRIDOR", 1, "CIRCULAR")
	var circular_corridor_radii := Vector2(9.76, 7.26)
	if int(circular_corridor_plan.get("room_count", 0)) != 1 or circular_corridor_plan.get("corridors", []).is_empty():
		_fail("Circular buildings must retain a valid room and corridor plan after accounting for the elliptical perimeter.")
		return
	for corridor_piece_value in circular_corridor_plan.get("corridors", []):
		var corridor_piece: Rect2 = corridor_piece_value
		if not ROOM_LAYOUT_CALCULATOR._rect_inside_ellipse(corridor_piece, circular_corridor_radii):
			_fail("Circular corridor floor segments must be clipped inside the elliptical building footprint.")
			return
	if rooms_slider.get_script() == null or rooms_slider.get_script().resource_path != "res://scripts/world/building_floor_custom_slider.gd" or rooms_slider.get_node_or_null("Track") is not Panel or rooms_slider.get_node_or_null("Fill") is not Panel or rooms_slider.get_node_or_null("Thumb") is not Panel:
		_fail("Rooms per Floor must reuse the custom scene-authored metal slider parts.")
		return
	if rooms_previous.get_script() == null or rooms_next.get_script() == null or rooms_previous.get("points_right") != false or rooms_next.get("points_right") != true:
		_fail("Rooms per Floor must use the same glass left/right arrow buttons as the other sliders.")
		return
	var floor_scene_source := FileAccess.get_file_as_string("res://scenes/building_worksite.tscn")
	var floor_slider_source := FileAccess.get_file_as_string("res://scripts/world/building_floor_custom_slider.gd")
	if floor_scene_source.contains('type="VSlider"') or floor_scene_source.contains('type="HSlider"') or floor_slider_source.contains(".new()") or floor_slider_source.contains("add_child(") or floor_slider_source.contains("instantiate("):
		_fail("Custom floor slider visuals must be authored in TSCN with no runtime-generated nodes or default Slider control.")
		return
	if floor_previous.get_script() == null or floor_next.get_script() == null or floor_previous.get("points_right") != false or floor_next.get("points_right") != true:
		_fail("Floor count step buttons must use the shared glass-arrow buttons on the left and right of the slider.")
		return
	if body_type_previous.get_script() == null or body_type_next.get_script() == null or body_type_previous.get("points_right") != false or body_type_next.get("points_right") != true:
		_fail("Body Type choices must use the shared left/right glass arrow controls.")
		return
	if width_previous.get_script() == null or width_next.get_script() == null or width_previous.get("points_right") != false or width_next.get("points_right") != true:
		_fail("Building Width must use the same left/right glass arrow buttons beside its custom slider.")
		return
	if depth_previous.get_script() == null or depth_next.get_script() == null or depth_previous.get("points_right") != false or depth_next.get("points_right") != true:
		_fail("Building Depth must use the same left/right glass arrow buttons beside its custom slider.")
		return
	if primary_color_picker.get_script() == null or primary_color_picker.get_script().resource_path != "res://scripts/world/building_worksite_color_box_picker.gd" or gradient_color_picker.get_script() == null or gradient_color_picker.get_script().resource_path != "res://scripts/world/building_worksite_color_box_picker.gd" or primary_color_panel.get_index() >= gradient_color_panel.get_index():
		_fail("Both Building Color options must use the authored custom HSV colour-box picker, stacked vertically in order.")
		return
	if building_color_previous.get_script() == null or building_color_next.get_script() == null or building_color_previous.get("points_right") != false or building_color_next.get("points_right") != true:
		_fail("Building Color mode must use the shared left/right glass arrow selector.")
		return
	if FileAccess.get_file_as_string("res://scenes/building_worksite.tscn").contains('type="ColorPickerButton"'):
		_fail("Building Color must not fall back to the default popup color picker.")
		return
	var building_color_events: Array[Dictionary] = []
	building_page.building_colors_changed.connect(func(mode: String, primary: Color, secondary: Color) -> void:
		building_color_events.append({"mode": mode, "primary": primary, "secondary": secondary})
	)
	var building_back_requested := [false]
	var building_previous_requested := [false]
	var building_next_requested := [false]
	building_page.back_requested.connect(func() -> void:
		building_back_requested[0] = true
	)
	building_page.previous_section_requested.connect(func() -> void:
		building_previous_requested[0] = true
	)
	building_page.next_section_requested.connect(func() -> void:
		building_next_requested[0] = true
	)
	building_back.pressed.emit()
	building_previous.pressed.emit()
	building_next.pressed.emit()
	if not building_back_requested[0] or not building_previous_requested[0] or not building_next_requested[0]:
		_fail("Building Worksite Back and both bottom navigation buttons must emit their navigation signals.")
		return
	if section_heading.text != "NUMBER OF FLOORS" or not floor_host.visible or building_page.get_node("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost").visible:
		_fail("Bottom-right navigation must reveal Number of Floors and hide Building Shape.")
		return
	floor_next.pressed.emit()
	if floor_slider.value != 2.0 or floor_value.text != "2":
		_fail("Right floor arrow must increment the selected floor count by one.")
		return
	floor_slider.set_value_and_emit(21.0)
	if floor_value.text != "21":
		_fail("Vertical slider must update the displayed floor count.")
		return
	floor_next.pressed.emit()
	if floor_slider.value != 22.0 or floor_value.text != "22":
		_fail("Right floor arrow must increment 21 to 22.")
		return
	floor_previous.pressed.emit()
	if floor_slider.value != 21.0 or floor_value.text != "21":
		_fail("Left floor arrow must decrement 22 to 21.")
		return
	floor_slider.set_value_and_emit(30.0)
	floor_next.pressed.emit()
	if floor_slider.value != 30.0:
		_fail("Floor count must not exceed 30.")
		return
	floor_slider.set_value_and_emit(1.0)
	floor_previous.pressed.emit()
	if floor_slider.value != 1.0:
		_fail("Floor count must not go below 1.")
		return
	if not stairs_previous.disabled or not stairs_next.disabled or not elevator_previous.disabled or not elevator_next.disabled or stairs_value.text != "0" or elevator_value.text != "0":
		_fail("At one floor, Stairs and Elevator must reset to zero and disable every switch button.")
		return
	building_next.pressed.emit()
	if section_heading.text != "BODY TYPE" or not body_type_host.visible or floor_host.visible:
		_fail("Bottom-right navigation must reveal Body Type as section 03 and hide Number of Floors.")
		return
	body_type_next.pressed.emit()
	if body_type_label.text != "SKYSCRAPER":
		_fail("Body Type next arrow must switch Conventional to Skyscraper.")
		return
	body_type_previous.pressed.emit()
	if body_type_label.text != "CONVENTIONAL":
		_fail("Body Type previous arrow must switch Skyscraper to Conventional.")
		return
	building_next.pressed.emit()
	if section_heading.text != "BUILDING WIDTH" or not width_host.visible or body_type_host.visible or width_value.text != "6 m":
		_fail("Bottom-right navigation must reveal Building Width as section 04 after Body Type.")
		return
	width_next.pressed.emit()
	if width_slider.value != 8.0 or width_value.text != "8 m":
		_fail("Right width arrow must increment the selected building width by two metres.")
		return
	width_slider.set_value_and_emit(21.0)
	if width_value.text != "22 m" or width_slider.value != 22.0:
		_fail("Building Width slider must quantize dragged values to the next valid even metre.")
		return
	width_next.pressed.emit()
	if width_slider.value != 24.0 or width_value.text != "24 m":
		_fail("Right width arrow must increment 22 metres to 24 metres.")
		return
	width_previous.pressed.emit()
	if width_slider.value != 22.0 or width_value.text != "22 m":
		_fail("Left width arrow must decrement 24 metres to 22 metres.")
		return
	width_slider.set_value_and_emit(80.0)
	width_next.pressed.emit()
	if width_slider.value != 80.0 or width_value.text != "80 m":
		_fail("Building Width must not exceed 80 metres.")
		return
	width_slider.set_value_and_emit(6.0)
	width_previous.pressed.emit()
	if width_slider.value != 6.0 or width_value.text != "6 m":
		_fail("Building Width must not go below its 6 metre even minimum.")
		return
	building_next.pressed.emit()
	if section_heading.text != "BUILDING DEPTH" or not depth_host.visible or width_host.visible or depth_value.text != "6 m":
		_fail("Bottom-right navigation must reveal Building Depth as section 05 after Building Width.")
		return
	depth_next.pressed.emit()
	if depth_slider.value != 8.0 or depth_value.text != "8 m":
		_fail("Right depth arrow must increment the selected building depth by two metres.")
		return
	depth_slider.set_value_and_emit(21.0)
	if depth_value.text != "22 m" or depth_slider.value != 22.0:
		_fail("Building Depth slider must quantize dragged values to the next valid even metre.")
		return
	depth_next.pressed.emit()
	if depth_slider.value != 24.0 or depth_value.text != "24 m":
		_fail("Right depth arrow must increment 22 metres to 24 metres.")
		return
	depth_previous.pressed.emit()
	if depth_slider.value != 22.0 or depth_value.text != "22 m":
		_fail("Left depth arrow must decrement 24 metres to 22 metres.")
		return
	depth_slider.set_value_and_emit(100.0)
	depth_next.pressed.emit()
	if depth_slider.value != 100.0 or depth_value.text != "100 m":
		_fail("Building Depth must not exceed 100 metres.")
		return
	depth_slider.set_value_and_emit(6.0)
	depth_previous.pressed.emit()
	if depth_slider.value != 6.0 or depth_value.text != "6 m":
		_fail("Building Depth must not go below its 6 metre even minimum.")
		return
	building_next.pressed.emit()
	if section_heading.text != "NAVIGATION" or not navigation_host.visible or depth_host.visible:
		_fail("Bottom-right navigation must reveal Navigation as section 06 after Building Depth.")
		return
	if not stairs_previous.get_script() is Script or not stairs_next.get_script() is Script or stairs_previous.get("points_right") != false or stairs_next.get("points_right") != true or not elevator_previous.get_script() is Script or not elevator_next.get_script() is Script or elevator_previous.get("points_right") != false or elevator_next.get("points_right") != true:
		_fail("Stairs and Elevator must use the shared circular left/right switch buttons.")
		return
	if not stairs_previous.disabled or not stairs_next.disabled or not elevator_previous.disabled or not elevator_next.disabled:
		_fail("Both Navigation selectors must be disabled while the building has one floor.")
		return
	stairs_next.pressed.emit()
	elevator_next.pressed.emit()
	if stairs_value.text != "0" or elevator_value.text != "0":
		_fail("Disabled Navigation buttons must not change either count while the building has one floor.")
		return
	floor_slider.set_value_and_emit(2.0)
	if floor_value.text != "2" or stairs_previous.disabled or stairs_next.disabled or elevator_previous.disabled or elevator_next.disabled:
		_fail("Selecting two floors must enable the Stairs and Elevator switch buttons.")
		return
	stairs_next.pressed.emit()
	stairs_next.pressed.emit()
	elevator_next.pressed.emit()
	if stairs_value.text != "2" or elevator_value.text != "1":
		_fail("Navigation right switches must increment Stairs and Elevator counts independently.")
		return
	stairs_previous.pressed.emit()
	elevator_previous.pressed.emit()
	if stairs_value.text != "1" or elevator_value.text != "0":
		_fail("Navigation left switches must decrement their own count independently.")
		return
	for _index in range(12):
		stairs_next.pressed.emit()
		elevator_next.pressed.emit()
	if stairs_value.text != "10" or elevator_value.text != "10":
		_fail("Stairs and Elevator selections must stop at ten.")
		return
	stairs_next.pressed.emit()
	elevator_next.pressed.emit()
	if stairs_value.text != "10" or elevator_value.text != "10":
		_fail("Navigation selections must not exceed ten.")
		return
	floor_slider.set_value_and_emit(1.0)
	if floor_value.text != "1" or stairs_value.text != "0" or elevator_value.text != "0" or not stairs_previous.disabled or not stairs_next.disabled or not elevator_previous.disabled or not elevator_next.disabled:
		_fail("Returning to one floor must reset both Navigation counts to zero and disable all four switches.")
		return
	floor_slider.set_value_and_emit(3.0)
	if floor_value.text != "3" or stairs_value.text != "0" or elevator_value.text != "0" or stairs_next.disabled or elevator_next.disabled:
		_fail("Returning to two or more floors must re-enable both Navigation selectors at zero.")
		return
	building_next.pressed.emit()
	if section_heading.text != "INTERNAL LAYOUT" or not internal_layout_host.visible or navigation_host.visible:
		_fail("The Internal Layout section must now follow Navigation and precede Rooms per Floor.")
		return
	if layout_type_value.text != "CORRIDOR" or corridor_layout_selector != null or str(building_page.call("get_internal_layout_settings").get("layout_type", "")) != "CORRIDOR":
		_fail("Corridor must be the default internal layout without a separate corridor selector.")
		return
	building_page.call("_set_building_width", 20)
	building_page.call("_set_building_depth", 15)
	var straight_capacity := int(building_page.get("maximum_rooms_per_floor"))
	if int(building_page.get("building_depth_meters")) != 16 or straight_capacity != ROOM_LAYOUT_CALCULATOR.calculate_max_rooms(20.0, 16.0, "CORRIDOR", "SQUARED"):
		_fail("The live room capacity must match the selected Straight Corridor geometry.")
		return
	layout_type_next.pressed.emit()
	var no_corridor_capacity := int(building_page.get("maximum_rooms_per_floor"))
	if layout_type_value.text != "NO CORRIDOR" or no_corridor_capacity != ROOM_LAYOUT_CALCULATOR.calculate_max_rooms(20.0, 16.0, "NO CORRIDOR", "SQUARED"):
		_fail("No Corridor must recalculate rooms using the complete footprint.")
		return
	layout_type_next.pressed.emit()
	if layout_type_value.text != "CORRIDOR" or int(building_page.get("maximum_rooms_per_floor")) != straight_capacity:
		_fail("Internal Layout must cycle between only No Corridor and Straight Corridor.")
		return
	var unsupported_layout_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(20.0, 15.0, "UNSUPPORTED", 3, "SQUARED")
	if str(unsupported_layout_plan.get("layout_type", "")) != "CORRIDOR" or str(unsupported_layout_plan.get("corridor_layout", "")) != "STRAIGHT" or int(unsupported_layout_plan.get("room_count", 0)) != 3:
		_fail("Unsupported layout values must resolve to the single supported Corridor plan.")
		return
	building_next.pressed.emit()
	if section_heading.text != "ROOMS PER FLOOR" or not rooms_host.visible or internal_layout_host.visible:
		_fail("Rooms per Floor must follow Internal Layout as section 08.")
		return
	building_page.call("_set_building_width", 80)
	building_page.call("_set_building_depth", 100)
	var dynamic_room_max := int(building_page.get("maximum_rooms_per_floor"))
	var dynamic_even_room_max: int = dynamic_room_max - posmod(dynamic_room_max, 2)
	if dynamic_even_room_max < 22 or rooms_slider.max_value != float(dynamic_even_room_max) or rooms_slider.step != 2.0:
		_fail("Rooms per Floor slider maximum must expand to the actual capacity of the configured 80 m x 100 m building.")
		return
	rooms_next.pressed.emit()
	if rooms_slider.value != 4.0 or rooms_value.text != "4":
		_fail("Right Rooms per Floor arrow must increment the automatically selected 2-room minimum to 4.")
		return
	rooms_slider.set_value_and_emit(21.0)
	if rooms_slider.value != 22.0 or rooms_value.text != "22":
		_fail("Rooms per Floor slider must quantize dragged values to even room counts.")
		return
	rooms_next.pressed.emit()
	if rooms_slider.value != 24.0 or rooms_value.text != "24":
		_fail("Right Rooms per Floor arrow must increment 22 to 24.")
		return
	rooms_previous.pressed.emit()
	if rooms_slider.value != 22.0 or rooms_value.text != "22":
		_fail("Left Rooms per Floor arrow must decrement 24 to 22.")
		return
	rooms_slider.set_value_and_emit(float(dynamic_even_room_max))
	rooms_next.pressed.emit()
	if rooms_slider.value != float(dynamic_even_room_max) or rooms_value.text != str(dynamic_even_room_max) or not rooms_next.disabled:
		_fail("Rooms per Floor must stop exactly at its calculated maximum.")
		return
	rooms_slider.set_value_and_emit(1.0)
	rooms_previous.pressed.emit()
	if rooms_slider.value != 2.0 or rooms_value.text != "2" or not rooms_previous.disabled:
		_fail("Rooms per Floor must not go below its minimum even selection of two.")
		return
	building_page.call("_set_building_width", 6)
	building_page.call("_set_building_depth", 6)
	if int(building_page.get("maximum_rooms_per_floor")) != default_room_capacity or rooms_value.text != str(expected_initial_rooms) or rooms_slider.value != float(expected_initial_rooms) or rooms_slider.min_value != expected_rooms_slider_min or rooms_slider.max_value != float(expected_even_room_capacity) or rooms_slider.step != 2.0 or not rooms_previous.disabled or not rooms_next.disabled:
		_fail("Changing the footprint back to 6 m x 6 m must shrink the room slider, keep its even step, clamp the selection and disable unavailable room controls.")
		return
	building_page.call("_set_building_width", 6)
	building_page.call("_set_building_depth", 14)
	layout_type_next.pressed.emit()
	var odd_room_capacity := int(building_page.get("maximum_rooms_per_floor"))
	if odd_room_capacity != 3 or rooms_slider.min_value != 2.0 or rooms_slider.max_value != 2.0 or rooms_slider.step != 2.0 or rooms_slider.value != 2.0 or rooms_value.text != "2":
		_fail("Automatic No Corridor capacity changes must clamp an odd capacity of three to an even selectable maximum of two.")
		return
	layout_type_next.pressed.emit()
	building_page.call("_set_building_width", 6)
	building_page.call("_set_building_depth", 6)
	building_next.pressed.emit()
	if section_heading.text != "FLOOR DESIGN" or not floor_design_host.visible or rooms_host.visible or floor_design_value.text != "Floor 1":
		_fail("Bottom-right navigation must reveal Floor Design as section 08 after Rooms per Floor.")
		return
	if floor_design_selector == null or floor_design_selector.get_child_count() != 3 or floor_design_previous == null or floor_design_next == null or floor_design_value == null or floor_design_value.text != "Floor 1":
		_fail("Floor Design must use the same centered three-part switch layout as Building Shape and Body Type.")
		return
	if floor_design_previous.get_script() == null or floor_design_next.get_script() == null or floor_design_previous.get("points_right") != false or floor_design_next.get("points_right") != true:
		_fail("Floor Design must use the shared left/right glass-arrow switch buttons.")
		return
	if balcony_previous.get_script() == null or balcony_next.get_script() == null or balcony_previous.get("points_right") != false or balcony_next.get("points_right") != true or not balcony_select.toggle_mode:
		_fail("Balcony must use the same left/right glass-arrow selector with a toggle-style Select button.")
		return
	if door_design_previous.get_script() == null or door_design_next.get_script() == null or door_design_previous.get("points_right") != false or door_design_next.get("points_right") != true or door_type_previous.get_script() == null or door_type_next.get_script() == null or door_type_previous.get("points_right") != false or door_type_next.get("points_right") != true:
		_fail("Door Design and Type must use the shared left/right glass-arrow switch buttons.")
		return
	if floor_design_host.get_node_or_null("FloorDesignLayout") != null or floor_design_host.get_node_or_null("FloorDesignSelector/FloorDesignGrid") != null:
		_fail("Floor Design must not contain the old thumbnail grid or slider-style layout.")
		return
	var tile_pattern_names := ["Floor 1", "Floor 2", "Floor 3"]
	for tile_index in range(1, tile_pattern_names.size()):
		floor_design_next.pressed.emit()
		if int(building_page.get("floor_design_index")) != tile_index or floor_design_value.text != tile_pattern_names[tile_index]:
			_fail("Floor Design next switch must cycle through all three Floor 1 through Floor 3 selection labels in order.")
			return
	floor_design_next.pressed.emit()
	if int(building_page.get("floor_design_index")) != 0 or floor_design_value.text != "Floor 1":
		_fail("Floor Design next switch must wrap from Floor 3 back to Floor 1.")
		return
	floor_design_previous.pressed.emit()
	if int(building_page.get("floor_design_index")) != 2 or floor_design_value.text != "Floor 3":
		_fail("Floor Design previous switch must wrap from Floor 1 back to Floor 3.")
		return
	floor_design_next.pressed.emit()
	if int(building_page.get("floor_design_index")) != 0 or floor_design_value.text != "Floor 1":
		_fail("Floor Design selector must return to Floor 1 as its default selection.")
		return
	var default_floor_configuration: Dictionary = building_page.call("get_building_configuration")
	if int(default_floor_configuration.get("floor_design_index", -1)) != 0 or str(default_floor_configuration.get("floor_design", "")) != "Floor 1":
		_fail("The Building Worksite approval configuration must carry its selected floor design through to World.")
		return

	building_next.pressed.emit()
	if section_heading.text != "DOORS" or not doors_host.visible or floor_design_host.visible or door_design_value.text != "WOOD" or door_type_value.text != "SWING":
		_fail("Bottom-right navigation must reveal Doors as section 09 with Wood and Swing as the default selections.")
		return
	if int(building_page.get("door_design_index")) != 0 or int(building_page.get("door_type_index")) != 0:
		_fail("Door Design and Type must both initialize at their first options.")
		return
	door_design_next.pressed.emit()
	if int(building_page.get("door_design_index")) != 1 or door_design_value.text != "METAL":
		_fail("Door Design next switch must change Wood to Metal.")
		return
	door_design_next.pressed.emit()
	if int(building_page.get("door_design_index")) != 2 or door_design_value.text != "GLASS":
		_fail("Door Design next switch must change Metal to Glass.")
		return
	door_design_next.pressed.emit()
	if int(building_page.get("door_design_index")) != 0 or door_design_value.text != "WOOD":
		_fail("Door Design next switch must wrap from Glass back to Wood.")
		return
	door_design_previous.pressed.emit()
	if int(building_page.get("door_design_index")) != 2 or door_design_value.text != "GLASS":
		_fail("Door Design previous switch must wrap from Wood back to Glass.")
		return
	door_design_next.pressed.emit()
	door_type_next.pressed.emit()
	if int(building_page.get("door_type_index")) != 1 or door_type_value.text != "SLIDE":
		_fail("Door Type next switch must change Swing to Slide.")
		return
	door_type_next.pressed.emit()
	if int(building_page.get("door_type_index")) != 0 or door_type_value.text != "SWING":
		_fail("Door Type next switch must wrap from Slide back to Swing.")
		return
	door_type_previous.pressed.emit()
	if int(building_page.get("door_type_index")) != 1 or door_type_value.text != "SLIDE":
		_fail("Door Type previous switch must wrap from Swing back to Slide.")
		return
	door_type_next.pressed.emit()
	building_next.pressed.emit()
	if section_heading.text != "BALCONY" or not balcony_host.visible or doors_host.visible or int(building_page.get("current_section_index")) != 10 or balcony_floor_value.text != "Floor 1":
		_fail("Bottom-right navigation must reveal Balcony as section 10 after Doors, starting at Floor 1.")
		return
	if not balcony_previous.disabled or balcony_next.disabled or balcony_select.text != "SELECT" or balcony_select.button_pressed:
		_fail("Balcony must expose only the configured floors and start with no floor selected when three floors are configured.")
		return
	balcony_select.pressed.emit()
	if balcony_select.text != "SELECTED" or building_page.get("balcony_enabled_floors") != [1]:
		_fail("Select must enable balcony on the currently displayed floor and show its selected state.")
		return
	balcony_next.pressed.emit()
	if balcony_floor_value.text != "Floor 2" or balcony_select.text != "SELECT":
		_fail("Balcony next arrow must advance to Floor 2 and show its independent selection state.")
		return
	balcony_select.pressed.emit()
	balcony_next.pressed.emit()
	balcony_select.pressed.emit()
	if balcony_floor_value.text != "Floor 3" or building_page.get("balcony_enabled_floors") != [1, 2, 3]:
		_fail("Balcony must allow independent selection on every configured floor.")
		return
	floor_slider.set_value_and_emit(2.0)
	if balcony_floor_value.text != "Floor 2" or not balcony_next.disabled or balcony_previous.disabled or building_page.get("balcony_enabled_floors") != [1, 2] or balcony_select.text != "SELECTED":
		_fail("Reducing Number of Floors must clamp the Balcony selector and remove selections above the new floor count.")
		return
	balcony_select.pressed.emit()
	if building_page.get("balcony_enabled_floors") != [1] or balcony_select.text != "SELECT":
		_fail("Pressing Selected again must remove balcony from that floor without affecting other floors.")
		return
	floor_slider.set_value_and_emit(4.0)
	balcony_next.pressed.emit()
	if balcony_floor_value.text != "Floor 3" or balcony_next.disabled:
		_fail("Increasing Number of Floors must immediately expose the newly configured Balcony floor options.")
		return
	balcony_select.pressed.emit()
	balcony_next.pressed.emit()
	if balcony_floor_value.text != "Floor 4" or building_page.get("balcony_enabled_floors") != [1, 3] or not balcony_next.disabled:
		_fail("Balcony selector must advance to the newly added final floor without wrapping into nonexistent floors.")
		return
	balcony_select.pressed.emit()
	if building_page.get("balcony_enabled_floors") != [1, 3, 4]:
		_fail("Select must retain multiple chosen Balcony floors in ascending order.")
		return
	floor_slider.set_value_and_emit(1.0)
	if balcony_floor_value.text != "Floor 1" or not balcony_previous.disabled or not balcony_next.disabled or balcony_select.text != "SELECTED" or building_page.get("balcony_enabled_floors") != [1]:
		_fail("Reducing the building to one floor must leave only Floor 1 selected and disable both Balcony arrows.")
		return
	floor_slider.set_value_and_emit(3.0)
	if balcony_floor_value.text != "Floor 1" or balcony_next.disabled or building_page.get("balcony_enabled_floors") != [1]:
		_fail("Re-expanding the building must preserve valid Balcony selections and make new floors available.")
		return
	building_next.pressed.emit()
	if section_heading.text != "BUILDING COLOR" or not building_color_host.visible or balcony_host.visible or int(building_page.get("current_section_index")) != 11 or building_color_mode_value.text != "PLAIN" or not primary_color_panel.visible or gradient_color_panel.visible:
		_fail("Bottom-right navigation must reveal Building Color as section 11, with one visible color box in Plain mode.")
		return
	await process_frame
	if absf(primary_color_panel.size.x - building_color_picker_row.size.x) > 2.0 or primary_color_picker.size.y < 260.0:
		_fail("Plain mode must let Color 1 fill the full right panel width and use the taller color picker height.")
		return
	var primary_color_before: Color = primary_color_picker.selected_color
	primary_color_picker.apply_pointer_position(Vector2(primary_color_picker.size.x - 14.0, 18.0))
	var primary_color_after: Color = primary_color_picker.selected_color
	var stored_primary_color: Color = building_page.get("building_color_primary")
	if primary_color_before.is_equal_approx(primary_color_after) or not stored_primary_color.is_equal_approx(primary_color_after) or building_color_events.is_empty():
		_fail("Touching the custom first color box must update its live selected color and emit the Building Color setting.")
		return
	building_color_next.pressed.emit()
	if building_color_mode_value.text != "GRADIENT" or not gradient_color_panel.visible or not primary_color_panel.visible:
		_fail("Gradient mode must reveal both color boxes side by side while keeping their visibility correct.")
		return
	await process_frame
	if primary_color_panel.get_parent() != building_color_picker_row or gradient_color_panel.get_parent() != building_color_picker_row or gradient_color_panel.get_index() <= primary_color_panel.get_index() or absf(primary_color_panel.size.x - gradient_color_panel.size.x) > 2.0 or primary_color_picker.size.y < 260.0 or gradient_color_picker.size.y < 260.0 or primary_color_picker.get_script().resource_path != "res://scripts/world/building_worksite_color_box_picker.gd" or gradient_color_picker.get_script().resource_path != "res://scripts/world/building_worksite_color_box_picker.gd":
		_fail("Gradient must show two equal-width, taller, side-by-side custom color-box pickers.")
		return
	var gradient_color_before: Color = gradient_color_picker.selected_color
	gradient_color_picker.apply_pointer_position(Vector2(gradient_color_picker.size.x * 0.58, gradient_color_picker.size.y * 0.48))
	var gradient_color_after: Color = gradient_color_picker.selected_color
	var stored_secondary_color: Color = building_page.get("building_color_secondary")
	if gradient_color_before.is_equal_approx(gradient_color_after) or not stored_secondary_color.is_equal_approx(gradient_color_after):
		_fail("The second Gradient color box must update and retain its own independent color.")
		return
	var color_settings: Dictionary = building_page.call("get_building_color_settings")
	if color_settings.get("mode") != "GRADIENT" or not color_settings.get("primary_color").is_equal_approx(primary_color_after) or not color_settings.get("secondary_color").is_equal_approx(gradient_color_after):
		_fail("Building Color settings must expose both selected colors and the active Gradient mode.")
		return
	var gradient_approval_configuration: Dictionary = building_page.call("get_building_configuration")
	var gradient_approval_colors: Dictionary = gradient_approval_configuration.get("building_color", {})
	if gradient_approval_colors.get("mode") != "GRADIENT" or not gradient_approval_colors.get("primary_color").is_equal_approx(primary_color_after) or not gradient_approval_colors.get("secondary_color").is_equal_approx(gradient_color_after):
		_fail("The approved Building Worksite configuration must carry both selected gradient colors and the active mode.")
		return
	building_color_previous.pressed.emit()
	if building_color_mode_value.text != "PLAIN" or gradient_color_panel.visible or not primary_color_panel.visible:
		_fail("Returning to Plain mode must hide Color 2 without discarding either selected color.")
		return
	color_settings = building_page.call("get_building_color_settings")
	if color_settings.get("mode") != "PLAIN" or not color_settings.get("secondary_color").is_equal_approx(gradient_color_after):
		_fail("Switching back to Plain must preserve the previously configured second color.")
		return
	building_next.pressed.emit()
	var approval_host := building_page.get_node("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/ApprovalContent") as Control
	var approval_grid := building_page.get_node("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/ApprovalContent/ApprovalLayout/ApprovalGrid") as GridContainer
	var approve_button := building_page.get_node("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/ApprovalContent/ApprovalLayout/ApproveButton") as Button
	if section_heading.text != "APPROVAL" or int(building_page.get("current_section_index")) != 12 or not approval_host.visible or approval_grid == null or approval_grid.columns != 2 or approve_button == null:
		_fail("Approval must be section 13 with a responsive two-column configuration grid and an Approve button.")
		return
	await process_frame
	if approval_grid.get_node("FloorsValue").text != "Floors: 3" or approval_grid.get_node("WidthValue").text != "Width: 6 m" or approval_grid.get_node("DepthValue").text != "Depth: 6 m" or approval_grid.get_node("TypeValue").text != "Type: CONVENTIONAL":
		_fail("Approval must show the current live floor, type, width and depth settings.")
		return
	var primary_swatch := approval_grid.get_node("PrimaryColorEntry/PrimaryColorSwatch") as ColorRect
	var secondary_entry := approval_grid.get_node("SecondaryColorEntry") as Control
	if primary_swatch == null or not primary_swatch.color.is_equal_approx(building_page.get("building_color_primary")) or secondary_entry.visible:
		_fail("Approval must show the selected primary color as a small swatch and hide Color 2 in Plain mode.")
		return
	if approve_button.get_signal_connection_list("pressed").size() != 1 or not building_page.has_signal("building_approved"):
		_fail("Approve must connect only to the Building Worksite controller and emit its approved dimensions.")
		return
	approve_button.pressed.emit()
	building_previous.pressed.emit()
	if section_heading.text != "BUILDING COLOR" or not building_color_host.visible or approval_host.visible:
		_fail("Bottom-left navigation must return from Approval to Building Color.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "BALCONY" or not balcony_host.visible or building_color_host.visible:
		_fail("Bottom-left navigation must return from Building Color to Balcony.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "DOORS" or not doors_host.visible or balcony_host.visible:
		_fail("Bottom-left navigation must return from Balcony to Doors.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "FLOOR DESIGN" or not floor_design_host.visible or doors_host.visible:
		_fail("Bottom-left navigation must return from Doors to Floor Design.")
		return

	building_previous.pressed.emit()
	if section_heading.text != "ROOMS PER FLOOR" or not rooms_host.visible or floor_design_host.visible:
		_fail("Bottom-left navigation must return from Floor Design to Rooms per Floor.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "INTERNAL LAYOUT" or not internal_layout_host.visible or rooms_host.visible:
		_fail("Bottom-left navigation must return from Rooms per Floor to Internal Layout.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "NAVIGATION" or not navigation_host.visible or internal_layout_host.visible:
		_fail("Bottom-left navigation must return from Internal Layout to Navigation.")
		return

	building_previous.pressed.emit()
	if section_heading.text != "BUILDING DEPTH" or not depth_host.visible or navigation_host.visible:
		_fail("Bottom-left navigation must return from Navigation to Building Depth.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "BUILDING WIDTH" or not width_host.visible or depth_host.visible:
		_fail("Bottom-left navigation must return from Building Depth to Building Width.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "BODY TYPE" or not body_type_host.visible or width_host.visible:
		_fail("Bottom-left navigation must return from Building Width to Body Type.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "NUMBER OF FLOORS" or not floor_host.visible:
		_fail("Bottom-left navigation must return from Body Type to Number of Floors.")
		return
	building_previous.pressed.emit()
	if section_heading.text != "BUILDING SHAPE" or not building_page.get_node("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost").visible:
		_fail("Bottom-left navigation must return to Building Shape.")
		return
	shape_next.pressed.emit()
	if shape_label.text != "CIRCULAR":
		_fail("The next Building Shape arrow must switch from Squared to Circular.")
		return
	shape_previous.pressed.emit()
	if shape_label.text != "SQUARED":
		_fail("The previous Building Shape arrow must switch from Circular to Squared.")
		return
	shape_next.pressed.emit()
	if shape_label.text != "CIRCULAR":
		_fail("The selected Circular shape must remain active for building approval.")
		return
	var approval_action_button := building_page.get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/ApprovalContent/ApprovalLayout/ApproveButton") as Button
	var approved_dimensions: Array[int] = [-1, -1]
	var approved_shape: Array[String] = [""]
	var approved_configurations: Array[Dictionary] = []
	if approval_action_button == null or not building_page.has_signal("building_approved") or not building_page.has_signal("building_configuration_approved"):
		_fail("The Approval button must emit both legacy dimensions and the complete building configuration.")
		return
	building_page.connect("building_approved", func(width_metres: int, depth_metres: int, building_shape: String) -> void:
		approved_dimensions[0] = width_metres
		approved_dimensions[1] = depth_metres
		approved_shape[0] = building_shape
	)
	building_page.connect("building_configuration_approved", func(configuration: Dictionary) -> void:
		approved_configurations.append(configuration.duplicate(true))
	)
	# Use No Corridor for this compact circular test footprint so the floor
	# plan can fit its clear 3.5 m x 3.5 m room minimum.
	layout_type_next.pressed.emit()
	building_page.call("_set_building_width", 9)
	building_page.call("_set_building_depth", 7)
	approval_action_button.pressed.emit()
	if approved_dimensions[0] != 10 or approved_dimensions[1] != 8 or approved_shape[0] != "CIRCULAR":
		_fail("Approval must normalize odd Circular dimensions to the selected even metre steps and send the resulting width and depth.")
		return
	if approved_configurations.size() != 1 or int(approved_configurations[0].get("rooms_per_floor", 0)) != 2 or approved_configurations[0].get("internal_layout", {}).get("layout_type") != "NO CORRIDOR" or float(approved_configurations[0].get("minimum_room_width_metres", 0.0)) != 3.5 or float(approved_configurations[0].get("minimum_room_depth_metres", 0.0)) != 3.5:
		_fail("Approval must transmit the selected room count, layout and 3.5 m minimum room constraints to World.")
		return
	if str(approved_configurations[0].get("door_design", "")) != "WOOD" or str(approved_configurations[0].get("door_type", "")) != "SWING":
		_fail("Approval must transmit the selected Wood finish and Swing mode to the building engine.")
	building_layer.free()

	var building_controller_source := FileAccess.get_file_as_string("res://scripts/world/building_worksite.gd")
	if building_controller_source.contains(".new()") or building_controller_source.contains("add_child(") or building_controller_source.contains("instantiate(") or building_controller_source.contains(".connect(") or building_controller_source.contains("set_meta("):
		_fail("Building Worksite controller must not generate UI, connect scene signals at runtime, or replace TSCN-authored metadata.")
		return
	var building_scene_source := FileAccess.get_file_as_string("res://scenes/building_worksite.tscn")
	var required_building_connections := [
		'_on_back_pressed"',
		'_on_previous_section_pressed"',
		'_on_next_section_pressed"',
		'_on_previous_floor_pressed"',
		'_on_next_floor_pressed"',
		'_on_floor_slider_value_changed"',
		'_on_previous_building_shape_pressed"',
		'_on_next_building_shape_pressed"',
		'_on_previous_body_type_pressed"',
		'_on_next_body_type_pressed"',
		'_on_previous_building_width_pressed"',
		'_on_next_building_width_pressed"',
		'_on_building_width_slider_value_changed"',
		'_on_previous_building_depth_pressed"',
		'_on_next_building_depth_pressed"',
		'_on_building_depth_slider_value_changed"',
		'_on_previous_stairs_pressed"',
		'_on_next_stairs_pressed"',		'_on_previous_elevator_pressed"',
		'_on_next_elevator_pressed"',
		'_on_previous_rooms_per_floor_pressed"',
		'_on_next_rooms_per_floor_pressed"',
		'_on_rooms_per_floor_slider_value_changed"',
		'_on_previous_floor_design_pressed"',
		'_on_next_floor_design_pressed"',
		'_on_previous_balcony_floor_pressed"',
		'_on_next_balcony_floor_pressed"',
		'_on_select_balcony_pressed"',
		'_on_previous_building_color_mode_pressed"',
		'_on_next_building_color_mode_pressed"',
		'_on_previous_internal_layout_pressed"',
		'_on_next_internal_layout_pressed"',
		'_on_primary_building_color_changed"',
		'_on_gradient_building_color_changed"',
		'_on_approve_pressed"'
	]
	for connection_method in required_building_connections:
		if not building_scene_source.contains(connection_method):
			_fail("Every Building Worksite interaction must be connected in the TSCN: " + connection_method)
			return
	if building_scene_source.count('[node name=') < 35 or not building_scene_source.contains('metadata/scene_authored = true'):
		_fail("Building Worksite visual controls and layout must remain authored in its TSCN.")
		return


	var wall_scene := load("res://scenes/world/building_wall_segment_step_1.tscn") as PackedScene
	var shell_scene := load("res://scenes/world/building_shell_stage_1.tscn") as PackedScene
	var shell_controller_source := FileAccess.get_file_as_string("res://scripts/world/building_shell_stage_1.gd")
	var building_engine_source := FileAccess.get_file_as_string("res://scripts/world/building_construction_engine.gd")
	if wall_scene == null or shell_scene == null or not shell_controller_source.contains("configure_dimensions") or not building_engine_source.contains("place_building_on_plot"):
		_fail("Stage one must load its authored wall and shell scenes plus the reusable construction engine.")
		return
	var wall_segment := wall_scene.instantiate() as Node3D
	if wall_segment == null or wall_segment.get_node_or_null("WallGeometry") == null or wall_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") == null:
		_fail("The reusable wall scene must contain solid authored geometry and matching collision.")
		return
	var wall_geometry := wall_segment.get_node("WallGeometry") as MeshInstance3D
	var wall_collision_shape := wall_segment.get_node("WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var wall_box := wall_geometry.mesh as BoxMesh
	var wall_material := wall_box.material as StandardMaterial3D if wall_box != null else null
	var wall_collision_box := wall_collision_shape.shape as BoxShape3D if wall_collision_shape != null else null
	# The requested 1.07% storey-height reduction changes the original
	# 3.6 m wall to 3.56148 m; geometry and collision must stay in sync.
	var expected_wall_dimensions := Vector3(1.0, 3.6 * 0.9893, 0.24)
	if wall_box == null or wall_box.size.distance_to(expected_wall_dimensions) > 0.001 or wall_collision_box == null or wall_collision_box.size.distance_to(expected_wall_dimensions) > 0.001 or absf(float(wall_segment.get_meta("wall_height_metres", -1.0)) - expected_wall_dimensions.y) > 0.001:
		_fail("Stage-one wall must retain its 1.07%-reduced 3.56148 m solid geometry, matching collision and height metadata.")
		return
	if str(wall_segment.get_meta("geometry_role", "")) != "single_solid_textured_concrete_wall_segment" or not bool(wall_segment.get_meta("textures_applied", false)) or str(wall_segment.get_meta("material", "")) != "res://scenes/world/building_wall_concrete_material.tres":
		_fail("Stage-one wall must identify its authored concrete material and textured geometry.")
		return
	if wall_material == null or wall_material.resource_path != "res://scenes/world/building_wall_concrete_material.tres":
		_fail("Stage-one wall mesh must use the dedicated Wall Concrete material resource.")
		return
	var wall_texture_paths := [
		"res://Textures/Wall Concrete/plaster_dec_28_basecolor.jpg",
		"res://Textures/Wall Concrete/plaster_dec_28_normal.jpg",
		"res://Textures/Wall Concrete/plaster_dec_28_roughness.jpg",
		"res://Textures/Wall Concrete/plaster_dec_28_ao.jpg"
	]
	if wall_material.albedo_texture == null or wall_material.albedo_texture.resource_path != wall_texture_paths[0] or not wall_material.normal_enabled or wall_material.normal_texture == null or wall_material.normal_texture.resource_path != wall_texture_paths[1] or wall_material.roughness_texture == null or wall_material.roughness_texture.resource_path != wall_texture_paths[2] or not wall_material.ao_enabled or wall_material.ao_texture == null or wall_material.ao_texture.resource_path != wall_texture_paths[3]:
		_fail("The wall material must use the uploaded Basecolor, Normal, Roughness and AO maps.")
		return
	if not wall_material.uv1_triplanar or not wall_material.uv1_world_triplanar or wall_material.uv1_scale != Vector3(0.5, 0.5, 0.5):
		_fail("The wall concrete texture must use consistent world-space triplanar mapping without stretching across scaled wall lengths.")
		return
	# The additional depth/height maps stay available and import-validated. Godot's
	# built-in height mapping is ignored while this wall uses world-space triplanar mapping.
	var wall_additional_texture_paths := [
		"res://Textures/Wall Concrete/plaster_dec_28_depth.jpg",
		"res://Textures/Wall Concrete/plaster_dec_28_height.jpg"
	]
	for wall_texture_path in wall_texture_paths + wall_additional_texture_paths:
		if not FileAccess.file_exists(wall_texture_path) or load(wall_texture_path) == null:
			_fail("A required uploaded Wall Concrete texture is missing or failed to import: " + wall_texture_path)
			return
	wall_segment.free()

	var active_plot := world.call("get_current_world_plot") as Node3D
	var construction_engine := world.get_node_or_null("BuildingConstructionEngine") as Node3D
	if not is_instance_valid(active_plot) or not is_instance_valid(construction_engine) or not world.has_method("construct_building_on_current_plot") or not world.has_method("construct_building_with_configuration"):
		_fail("World must expose legacy and full-configuration current-plot building placement through its authored engine node.")
		return
	if not bool(world.call("construct_building_on_current_plot", approved_dimensions[0], approved_dimensions[1], approved_shape[0])):
		_fail("Approving width and depth must create a stage-one building on the character's current plot.")
		return
	await physics_frame
	var placed_building: Node3D = null
	for engine_child in construction_engine.get_children():
		if str(engine_child.get_meta("building_plot_id", "")) == str(active_plot.get_meta("plot_id", active_plot.name)):
			placed_building = engine_child as Node3D
			break
	if not is_instance_valid(placed_building) or placed_building.get_parent() != construction_engine:
		_fail("A building must be dynamically anchored in world space, not planted under the scaled plot node.")
		return
	if placed_building.global_position.distance_to(active_plot.global_position) > 0.01 or placed_building.get_child_count() < 6:
		_fail("The stage-two building must be centered on its target plot and retain its authored wall, floor-plan and geometry-template containers.")
		return
	var squared_walls := placed_building.get_node_or_null("SquaredWalls") as Node3D
	var circular_walls := placed_building.get_node_or_null("CircularWallSegments") as Node3D
	if squared_walls == null or circular_walls == null or squared_walls.visible or not circular_walls.visible or circular_walls.get_child_count() != 64 or placed_building.call("get_building_shape") != "CIRCULAR":
		_fail("Circular approval must reveal all 64 scene-authored perimeter segments and hide the squared wall set.")
		return
	var first_circular_segment := circular_walls.get_child(0) as Node3D
	var first_squared_collision := squared_walls.get_node_or_null("NorthWall/WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var circular_collision_states_match_visibility := true
	var active_circular_collision_count := 0
	for circular_segment_value in circular_walls.get_children():
		var circular_segment := circular_segment_value as Node3D
		if circular_segment == null:
			circular_collision_states_match_visibility = false
			continue
		var circular_collision := circular_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if circular_collision == null:
			circular_collision_states_match_visibility = false
			continue
		if circular_collision.disabled != (not circular_segment.visible):
			circular_collision_states_match_visibility = false
		if circular_segment.visible and not circular_collision.disabled:
			active_circular_collision_count += 1
	if first_circular_segment == null or first_circular_segment.scale.x <= 0.1 or absf(first_circular_segment.position.x) < 1.0 or not circular_collision_states_match_visibility or active_circular_collision_count <= 0 or first_squared_collision == null or not first_squared_collision.disabled:
		_fail("Circular walls must follow the configured elliptical perimeter, keep collision on visible segments, disable hidden doorway/window segments and disable hidden square collision.")
		return
	var circular_floor := placed_building.get_node_or_null("GeneratedFloors/FloorPlan_01/FloorSurfaceCircular") as MeshInstance3D
	var circular_room_partitions := placed_building.get_node_or_null("GeneratedFloors/FloorPlan_01/RoomPartitions") as Node3D
	var circular_floor_collision := placed_building.get_node_or_null("GeneratedFloors/FloorPlan_01/FloorCollisionBody/CircularFloorCollision") as CollisionShape3D
	var disabled_square_floor_collision := placed_building.get_node_or_null("GeneratedFloors/FloorPlan_01/FloorCollisionBody/SquareFloorCollision") as CollisionShape3D
	var circular_window_counts: Array = circular_room_partitions.get_meta("room_window_openings_per_room", []) if circular_room_partitions != null else []
	var circular_tile_material := circular_floor.material_override as StandardMaterial3D if circular_floor != null else null
	var tile_1_physical_scale_valid := circular_tile_material != null and is_equal_approx(circular_tile_material.uv1_scale.x * 1.5, circular_floor.scale.x) and is_equal_approx(circular_tile_material.uv1_scale.y * 1.5, circular_floor.scale.z)

	if circular_floor == null or not circular_floor.visible or circular_tile_material == null or circular_tile_material.albedo_texture == null or circular_tile_material.albedo_texture.resource_path != "res://Textures/Tile 1/material_dec_28_basecolor.jpg" or circular_tile_material.normal_texture == null or circular_tile_material.normal_texture.resource_path != "res://Textures/Tile 1/material_dec_28_normal.jpg" or circular_tile_material.roughness_texture == null or circular_tile_material.roughness_texture.resource_path != "res://Textures/Tile 1/material_dec_28_roughness.jpg" or circular_tile_material.ao_texture == null or circular_tile_material.ao_texture.resource_path != "res://Textures/Tile 1/material_dec_28_ao.jpg" or not tile_1_physical_scale_valid or circular_room_partitions == null or circular_floor_collision == null or circular_floor_collision.disabled or disabled_square_floor_collision == null or not disabled_square_floor_collision.disabled or int(placed_building.get_meta("rooms_per_floor", 0)) != 1 or int(placed_building.get_meta("floor_count", 0)) != 1 or not bool(circular_room_partitions.get_meta("room_windows_complete", false)) or circular_window_counts.size() != 1 or int(circular_window_counts[0]) != 0 or int(circular_walls.get_meta("circular_exterior_windows_generated", 0)) != 0:
		_fail("Circular approval must build its visible floor and matching active elliptical collision while keeping its combined entrance/exit room windowless.")
		return
	var placed_dimensions: Vector2 = placed_building.call("get_dimensions")
	if placed_dimensions != Vector2(approved_dimensions[0], approved_dimensions[1]):
		_fail("The building engine must pass the approved width and depth through exactly.")
		return
	if not bool(world.call("construct_building_on_current_plot", approved_dimensions[0], approved_dimensions[1], "SQUARED")):
		_fail("The existing Squared building shape must remain constructible with the same approved measurements.")
		return
	await physics_frame
	var squared_building: Node3D = null
	for engine_child in construction_engine.get_children():
		if str(engine_child.get_meta("building_plot_id", "")) == str(active_plot.get_meta("plot_id", active_plot.name)):
			squared_building = engine_child as Node3D
			break
	if not is_instance_valid(squared_building) or not (squared_building.get_node("SquaredWalls") as Node3D).visible or (squared_building.get_node("CircularWallSegments") as Node3D).visible or squared_building.call("get_building_shape") != "SQUARED":
		_fail("Squared approval must continue to show the original four-sided perimeter and hide the circular segments.")
		return
	var north_square_collision := squared_building.get_node("SquaredWalls/NorthWall/WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var south_square_collision := squared_building.get_node("SquaredWalls/SouthWall/WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var east_square_collision := squared_building.get_node("SquaredWalls/EastWall/WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var west_square_collision := squared_building.get_node("SquaredWalls/WestWall/WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var disabled_circle_collision := squared_building.get_node("CircularWallSegments/CircularWallSegment00/WallCollisionBody/WallCollisionShape") as CollisionShape3D
	var squared_exterior_details := squared_building.get_node("GeneratedExteriorDetails") as Node3D
	var north_collision_disabled := north_square_collision != null and north_square_collision.disabled
	var south_collision_disabled := south_square_collision != null and south_square_collision.disabled
	var east_collision_active := east_square_collision != null and not east_square_collision.disabled
	var west_collision_active := west_square_collision != null and not west_square_collision.disabled
	var east_window_wall_replaced := east_square_collision != null and east_square_collision.disabled
	var west_window_wall_replaced := west_square_collision != null and west_square_collision.disabled
	var circle_collision_disabled := disabled_circle_collision != null and disabled_circle_collision.disabled
	var replacement_piece_count := squared_exterior_details.get_child_count() if squared_exterior_details != null else -1
	var squared_floor_partitions := squared_building.get_node_or_null("GeneratedFloors/FloorPlan_01/RoomPartitions") as Node3D
	var squared_window_counts: Array = squared_floor_partitions.get_meta("room_window_openings_per_room", []) if squared_floor_partitions != null else []
	var squared_portal_room_windowless := squared_floor_partitions != null and bool(squared_floor_partitions.get_meta("room_windows_complete", false)) and squared_window_counts.size() == 1 and int(squared_window_counts[0]) == 0 and int(squared_floor_partitions.get_meta("window_opening_count", -1)) == 0
	var lateral_collision_state_valid := east_square_collision != null and west_square_collision != null and east_collision_active and west_collision_active and squared_portal_room_windowless
	if not north_collision_disabled or not south_collision_disabled or not lateral_collision_state_valid or replacement_piece_count <= 0 or not circle_collision_disabled:
		_fail("Squared No Corridor entrance/exit room must remain windowless with both lateral wall colliders intact, while centered portal cuts generate replacement pieces and circular collision stays disabled.")
		return

	var configured_building := {
		"width_metres": 12.0,
		"depth_metres": 10.0,
		"shape": "SQUARED",
		"floor_count": 2,
		"floor_design_index": 1,
		"rooms_per_floor": 3,
		"internal_layout": {"layout_type": "NO CORRIDOR"},
		"minimum_room_width_metres": 3.5,
		"minimum_room_depth_metres": 3.5,
		"corridor_width_metres": 0.0,
		"building_color": {
			"mode": "GRADIENT",
			"primary_color": Color("#A5AAAE"),
			"secondary_color": Color("#C65B8E")
		}
	}
	if not bool(world.call("construct_building_with_configuration", configured_building)):
		_fail("The full approval configuration must reach the World engine and build the selected room layout.")
		return
	await physics_frame
	var configured_world_building: Node3D = null
	for engine_child in construction_engine.get_children():
		if str(engine_child.get_meta("building_plot_id", "")) == str(active_plot.get_meta("plot_id", active_plot.name)):
			configured_world_building = engine_child as Node3D
			break
	if not is_instance_valid(configured_world_building) or int(configured_world_building.get_meta("floor_count", 0)) != 2 or int(configured_world_building.get_meta("rooms_per_floor", 0)) != 3 or str(configured_world_building.get_meta("building_internal_layout", "")) != "NO CORRIDOR" or int(configured_world_building.get_meta("building_floor_design_index", -1)) != 1 or str(configured_world_building.get_meta("building_floor_design", "")) != "Floor 2" or not is_equal_approx(float(configured_world_building.get_meta("floor_raise_height_metres", 0.0)), 0.12):
		_fail("World must retain the approved floor count, rooms-per-floor and internal-layout values.")
		return
	var building_color_wall_nodes := configured_world_building.find_children("WallGeometry", "MeshInstance3D", true, false)
	var gradient_wall_mesh := building_color_wall_nodes[0] as MeshInstance3D if not building_color_wall_nodes.is_empty() else null
	var gradient_wall_material := gradient_wall_mesh.material_override as ShaderMaterial if gradient_wall_mesh != null else null
	var expected_building_primary := Color("#A5AAAE")
	var expected_building_secondary := Color("#C65B8E")
	if gradient_wall_material == null or str(configured_world_building.get_meta("building_color_mode", "")) != "GRADIENT" or str(configured_world_building.get_meta("building_color_gradient_direction", "")) != "HORIZONTAL_LEFT_TO_RIGHT" or int(configured_world_building.get_meta("building_color_wall_mesh_count", 0)) != building_color_wall_nodes.size() or not gradient_wall_material.get_shader_parameter("primary_color").is_equal_approx(expected_building_primary) or not gradient_wall_material.get_shader_parameter("secondary_color").is_equal_approx(expected_building_secondary):
		_fail("World building walls must receive both selected gradient colors through the shared gradient material.")
		return
	var gradient_axis: Vector3 = gradient_wall_material.get_shader_parameter("gradient_axis")
	var gradient_origin: Vector3 = gradient_wall_material.get_shader_parameter("gradient_origin")
	var gradient_extent := float(gradient_wall_material.get_shader_parameter("gradient_extent"))
	if not gradient_axis.is_equal_approx(configured_world_building.global_basis.x.normalized()) or not gradient_origin.is_equal_approx(configured_world_building.global_position) or not is_equal_approx(gradient_extent, 12.0):
		_fail("Building Gradient must run horizontally from the local left edge to the local right edge across the full building width.")
		return
	for wall_node in building_color_wall_nodes:
		var wall_mesh := wall_node as MeshInstance3D
		if wall_mesh == null or wall_mesh.material_override != gradient_wall_material:
			_fail("Every generated wall segment, including upper-storey and doorway replacement pieces, must share the building gradient.")
			return
	var plain_building_primary := Color("#B08A62")
	if not bool(configured_world_building.call("apply_building_color_settings", "PLAIN", plain_building_primary, expected_building_secondary)):
		_fail("World building must also accept Plain wall-color mode.")
		return
	var plain_wall_material := gradient_wall_mesh.material_override as StandardMaterial3D
	if plain_wall_material == null or not plain_wall_material.albedo_color.is_equal_approx(plain_building_primary) or str(configured_world_building.get_meta("building_color_mode", "")) != "PLAIN":
		_fail("Plain building color must tint the existing PBR wall material while preserving its texture maps.")
		return
	if not bool(configured_world_building.call("apply_building_color_settings", "GRADIENT", expected_building_primary, expected_building_secondary)):
		_fail("World building must be able to restore the horizontal two-color gradient after Plain mode.")
		return
	var restored_gradient_wall_material := gradient_wall_mesh.material_override as ShaderMaterial
	if restored_gradient_wall_material == null or not restored_gradient_wall_material.get_shader_parameter("secondary_color").is_equal_approx(expected_building_secondary):
		_fail("Gradient color 2 must remain independently applied after changing color modes.")
		return
	var first_floor_plan := configured_world_building.get_node_or_null("GeneratedFloors/FloorPlan_01") as Node3D
	var second_floor_plan := configured_world_building.get_node_or_null("GeneratedFloors/FloorPlan_02") as Node3D
	var first_tile_surface := first_floor_plan.get_node_or_null("FloorSurfaceSquare") as MeshInstance3D if first_floor_plan != null else null
	var second_tile_surface := second_floor_plan.get_node_or_null("FloorSurfaceSquare") as MeshInstance3D if second_floor_plan != null else null
	var first_floor_base := first_floor_plan.get_node_or_null("FloorBaseSquare") as MeshInstance3D if first_floor_plan != null else null
	var floor_collision_body := first_floor_plan.get_node_or_null("FloorCollisionBody") as StaticBody3D if first_floor_plan != null else null
	var floor_access_root := configured_world_building.get_node_or_null("GeneratedFloorAccess") as Node3D
	var entrance_access_ramp := floor_access_root.get_node_or_null("EntranceAccessRamp") as Node3D if floor_access_root != null else null
	var exit_access_ramp := floor_access_root.get_node_or_null("ExitAccessRamp") as Node3D if floor_access_root != null else null
	var entrance_ramp_collision := entrance_access_ramp.get_node_or_null("AccessRampCollisionBody/AccessRampCollisionShape") as CollisionShape3D if entrance_access_ramp != null else null
	var exit_ramp_collision := exit_access_ramp.get_node_or_null("AccessRampCollisionBody/AccessRampCollisionShape") as CollisionShape3D if exit_access_ramp != null else null
	var first_floor_partitions := first_floor_plan.get_node_or_null("RoomPartitions") as Node3D if first_floor_plan != null else null
	var second_floor_partitions := second_floor_plan.get_node_or_null("RoomPartitions") as Node3D if second_floor_plan != null else null
	var first_partition := first_floor_partitions.get_child(0) as Node3D if first_floor_partitions != null and first_floor_partitions.get_child_count() > 0 else null
	var first_floor_collision := first_floor_plan.get_node_or_null("FloorCollisionBody/SquareFloorCollision") as CollisionShape3D if first_floor_plan != null else null
	var second_floor_collision := second_floor_plan.get_node_or_null("FloorCollisionBody/SquareFloorCollision") as CollisionShape3D if second_floor_plan != null else null
	var first_floor_window_counts: Array = first_floor_partitions.get_meta("room_window_openings_per_room", []) if first_floor_partitions != null else []
	var second_floor_window_counts: Array = second_floor_partitions.get_meta("room_window_openings_per_room", []) if second_floor_partitions != null else []
	var second_floor_has_floor_local_partition := false
	if second_floor_partitions != null:
		for upper_partition_piece in second_floor_partitions.get_children():
			if upper_partition_piece is Node3D and absf((upper_partition_piece as Node3D).position.y) < 0.01:
				second_floor_has_floor_local_partition = true
				break
	var first_floor_portal_room_indices: Array[int] = []
	if first_floor_partitions != null:
		var entrance_room_index := int(first_floor_partitions.get_meta("entrance_room_index", -1))
		var exit_room_index := int(first_floor_partitions.get_meta("exit_room_index", -1))
		if entrance_room_index >= 0:
			first_floor_portal_room_indices.append(entrance_room_index)
		if exit_room_index >= 0 and not first_floor_portal_room_indices.has(exit_room_index):
			first_floor_portal_room_indices.append(exit_room_index)
	var expected_first_floor_window_count := first_floor_window_counts.size() - first_floor_portal_room_indices.size()
	var expected_second_floor_window_count := second_floor_window_counts.size()
	var windows_valid := first_floor_window_counts.size() == 3 and second_floor_window_counts.size() == 3
	for room_index in range(first_floor_window_counts.size()):
		var should_have_ground_floor_window := not first_floor_portal_room_indices.has(room_index)
		windows_valid = windows_valid and int(first_floor_window_counts[room_index]) == (1 if should_have_ground_floor_window else 0)
	for window_count_value in second_floor_window_counts:
		windows_valid = windows_valid and int(window_count_value) == 1
	var first_tile_material: StandardMaterial3D = first_tile_surface.material_override as StandardMaterial3D if first_tile_surface != null else null
	var second_tile_material: StandardMaterial3D = second_tile_surface.material_override as StandardMaterial3D if second_tile_surface != null else null
	var tile_2_physical_scale_valid := first_tile_material != null and second_tile_material != null and is_equal_approx(first_tile_material.uv1_scale.x * 1.8, first_tile_surface.scale.x) and is_equal_approx(first_tile_material.uv1_scale.y * 1.8, first_tile_surface.scale.z) and is_equal_approx(second_tile_material.uv1_scale.x * 1.8, second_tile_surface.scale.x) and is_equal_approx(second_tile_material.uv1_scale.y * 1.8, second_tile_surface.scale.z)
	var tile_2_material_valid := first_tile_material != null and second_tile_material != null and first_tile_material.albedo_texture != null and first_tile_material.albedo_texture.resource_path == "res://Textures/Tile 2/material_dec_28_basecolor.jpg" and second_tile_material.albedo_texture != null and second_tile_material.albedo_texture.resource_path == "res://Textures/Tile 2/material_dec_28_basecolor.jpg" and first_tile_material.normal_texture != null and first_tile_material.normal_texture.resource_path == "res://Textures/Tile 2/material_dec_28_normal.jpg" and second_tile_material.normal_texture != null and second_tile_material.normal_texture.resource_path == "res://Textures/Tile 2/material_dec_28_normal.jpg" and first_tile_material.roughness_texture != null and first_tile_material.roughness_texture.resource_path == "res://Textures/Tile 2/material_dec_28_roughness.jpg" and second_tile_material.roughness_texture != null and second_tile_material.roughness_texture.resource_path == "res://Textures/Tile 2/material_dec_28_roughness.jpg" and first_tile_material.ao_texture != null and first_tile_material.ao_texture.resource_path == "res://Textures/Tile 2/material_dec_28_ao.jpg" and second_tile_material.ao_texture != null and second_tile_material.ao_texture.resource_path == "res://Textures/Tile 2/material_dec_28_ao.jpg" and tile_2_physical_scale_valid
	var raised_floor_valid := first_floor_base != null and is_equal_approx(first_floor_base.position.y, 0.06) and floor_collision_body != null and is_equal_approx(floor_collision_body.position.y, 0.06) and first_floor_collision != null and first_floor_collision.shape is BoxShape3D and is_equal_approx((first_floor_collision.shape as BoxShape3D).size.y, 0.12)
	var access_ramps_valid := entrance_access_ramp != null and exit_access_ramp != null and entrance_ramp_collision != null and exit_ramp_collision != null and not entrance_ramp_collision.disabled and not exit_ramp_collision.disabled and str(entrance_access_ramp.get_meta("access_side", "")) == "SOUTH" and str(exit_access_ramp.get_meta("access_side", "")) == "NORTH" and is_equal_approx(float(entrance_access_ramp.get_meta("rise_metres", 0.0)), 0.12) and is_equal_approx(entrance_access_ramp.scale.x, 1.7)
	var expected_ramp_angle := asin(0.12 / 1.2)
	var entrance_ramp_angle := absf(entrance_access_ramp.rotation.x) if entrance_access_ramp != null else 0.0
	var exit_ramp_angle := absf(exit_access_ramp.rotation.x) if exit_access_ramp != null else 0.0
	var entrance_ramp_high_y := entrance_access_ramp.position.y + sin(entrance_ramp_angle) * entrance_access_ramp.scale.z * 0.5 + cos(entrance_ramp_angle) * entrance_access_ramp.scale.y * 0.5 if entrance_access_ramp != null else -1.0
	var entrance_ramp_low_y := entrance_access_ramp.position.y - sin(entrance_ramp_angle) * entrance_access_ramp.scale.z * 0.5 + cos(entrance_ramp_angle) * entrance_access_ramp.scale.y * 0.5 if entrance_access_ramp != null else -1.0
	var exit_ramp_high_y := exit_access_ramp.position.y + sin(exit_ramp_angle) * exit_access_ramp.scale.z * 0.5 + cos(exit_ramp_angle) * exit_access_ramp.scale.y * 0.5 if exit_access_ramp != null else -1.0
	var exit_ramp_low_y := exit_access_ramp.position.y - sin(exit_ramp_angle) * exit_access_ramp.scale.z * 0.5 + cos(exit_ramp_angle) * exit_access_ramp.scale.y * 0.5 if exit_access_ramp != null else -1.0
	var access_ramp_transition_valid := is_equal_approx(entrance_ramp_angle, expected_ramp_angle) and is_equal_approx(exit_ramp_angle, expected_ramp_angle) and is_equal_approx(entrance_ramp_high_y, 0.12) and is_equal_approx(exit_ramp_high_y, 0.12) and is_equal_approx(entrance_ramp_low_y, 0.0) and is_equal_approx(exit_ramp_low_y, 0.0)
	if first_floor_plan == null or second_floor_plan == null or first_floor_partitions == null or second_floor_partitions == null or first_floor_partitions.get_child_count() <= 0 or second_floor_partitions.get_child_count() <= 0 or first_partition == null or first_partition.get_node_or_null("WallGeometry") == null or first_partition.get_node_or_null("WallCollisionBody/WallCollisionShape") == null or first_floor_collision == null or first_floor_collision.disabled or second_floor_collision == null or second_floor_collision.disabled or not windows_valid or not second_floor_has_floor_local_partition or int(first_floor_partitions.get_meta("window_opening_count", 0)) != expected_first_floor_window_count or int(second_floor_partitions.get_meta("window_opening_count", 0)) != expected_second_floor_window_count or not tile_2_material_valid or not raised_floor_valid or not access_ramps_valid or not access_ramp_transition_valid:
		_fail("The No Corridor ground-floor entrance/exit rooms must be windowless; all other exterior rooms on both approved floors must retain one actual window opening with solid wall and collision around it.")
		return
	if configured_world_building.get_node("GeneratedExteriorWalls").get_child_count() != 1:
		_fail("A two-storey building must have its upper perimeter walls instantiated from the authored wall scene.")
		return

	var corridor_configuration := {
		"width_metres": 15.0,
		"depth_metres": 15.0,
		"shape": "SQUARED",
		"floor_count": 1,
		"floor_design_index": 2,
		"rooms_per_floor": 3,
		"internal_layout": {"layout_type": "CORRIDOR"},
		"minimum_room_width_metres": 3.5,
		"minimum_room_depth_metres": 3.5,
		"corridor_width_metres": ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH
	}
	if not bool(world.call("construct_building_with_configuration", corridor_configuration)):
		_fail("Straight Corridor approval must build one front-to-back hallway in World.")
		return
	await physics_frame
	var corridor_world_building: Node3D = null
	for engine_child in construction_engine.get_children():
		if str(engine_child.get_meta("building_plot_id", "")) == str(active_plot.get_meta("plot_id", active_plot.name)):
			corridor_world_building = engine_child as Node3D
			break
	var corridor_floor := corridor_world_building.get_node_or_null("GeneratedFloors/FloorPlan_01") as Node3D if corridor_world_building != null else null
	var corridor_surfaces := corridor_floor.get_node_or_null("CorridorSurfaces") as Node3D if corridor_floor != null else null
	var corridor_partitions := corridor_floor.get_node_or_null("RoomPartitions") as Node3D if corridor_floor != null else null
	var straight_corridor := corridor_surfaces.get_child(0) as MeshInstance3D if corridor_surfaces != null and corridor_surfaces.get_child_count() == 1 else null
	var straight_width_valid := straight_corridor != null and is_equal_approx(straight_corridor.scale.x, ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH)
	var straight_corridor_material := straight_corridor.material_override as StandardMaterial3D if straight_corridor != null else null
	var tile_3_physical_scale_valid := straight_corridor != null and straight_corridor_material != null and is_equal_approx(straight_corridor_material.uv1_scale.x * 1.8, straight_corridor.scale.x) and is_equal_approx(straight_corridor_material.uv1_scale.y * 1.4, straight_corridor.scale.z)
	if corridor_world_building == null or int(corridor_world_building.get_meta("building_floor_design_index", -1)) != 2 or str(corridor_world_building.get_meta("building_floor_design", "")) != "Floor 3" or straight_corridor_material == null or straight_corridor_material.albedo_texture == null or straight_corridor_material.albedo_texture.resource_path != "res://Textures/Tile 3/material_dec_28_basecolor.jpg" or straight_corridor_material.normal_texture == null or straight_corridor_material.normal_texture.resource_path != "res://Textures/Tile 3/material_dec_28_normal.jpg" or straight_corridor_material.roughness_texture == null or straight_corridor_material.roughness_texture.resource_path != "res://Textures/Tile 3/material_dec_28_roughness.jpg" or straight_corridor_material.ao_texture == null or straight_corridor_material.ao_texture.resource_path != "res://Textures/Tile 3/material_dec_28_ao.jpg" or not tile_3_physical_scale_valid or str(corridor_world_building.get_meta("internal_layout", "")) != "CORRIDOR" or str(corridor_world_building.get_meta("corridor_layout", "")) != "STRAIGHT" or corridor_surfaces == null or corridor_surfaces.get_child_count() != 1 or corridor_partitions == null or corridor_partitions.get_child_count() <= 0 or not straight_width_valid:
		_fail("Corridor approval must create exactly one straight hallway and real room partitions in the World building.")
		return

	var game_script := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not game_script.contains("construction_worksite_requested") or not game_script.contains("_open_construction_worksite") or not game_script.contains("_open_building_worksite_from_construction") or not game_script.contains("_close_building_worksite_to_construction") or not game_script.contains("_open_plot_worksite_from_construction") or not game_script.contains("building_worksite.tscn") or not game_script.contains("plot_worksite.tscn") or not game_script.contains("_on_building_approved") or not game_script.contains("_on_building_configuration_approved") or not game_script.contains("construct_building_on_current_plot") or not game_script.contains("construct_building_with_configuration"):
		_fail("The main game scene is missing the Construction, Plot or Building Worksite navigation handlers.")
		return
	var approval_handler_start := game_script.find("func _on_building_approved(")
	var approval_handler_end := game_script.find("\n\nfunc _open_plot_worksite_from_construction()", approval_handler_start)
	var approval_handler := game_script.substr(approval_handler_start, approval_handler_end - approval_handler_start)
	if approval_handler_start < 0 or approval_handler_end < 0 or not approval_handler.contains("set_world_controls_visible\", true") or not approval_handler.contains("set_process_input(true)") or not approval_handler.contains("set_physics_process(true)"):
		_fail("Successful Building Worksite approval must restore the World HUD, camera input and player physics processing.")
		return

	world.free()
	worksite_layer.free()
	print("CONSTRUCTION_WORKSITE_SMOKE_TEST: PASS")
	quit(0)

func _run_room_window_geometry_test() -> bool:
	var expected_minimum_room_size := Vector2(3.5, 3.5)
	if ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE != expected_minimum_room_size:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Shared room planner must enforce a 3.50 m by 3.50 m clear minimum.")
		return false
	var validation_engine_script := load("res://scripts/world/building_construction_engine.gd") as Script
	if validation_engine_script == null:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Building engine validator script could not be loaded.")
		return false
	var validation_engine := validation_engine_script.new() as Node3D
	if validation_engine == null or validation_engine.call("get_minimum_room_dimensions") != expected_minimum_room_size or not bool(validation_engine.call("is_valid_room_dimensions", 3.5, 3.5)) or bool(validation_engine.call("is_valid_room_dimensions", 3.49, 3.5)) or bool(validation_engine.call("is_valid_room_dimensions", 3.5, 3.49)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Engine validation must accept 3.50 m rooms and reject either dimension below 3.50 m.")
		if validation_engine != null:
			validation_engine.free()
		return false
	validation_engine.free()
	var shell_scene := load("res://scenes/world/building_shell_stage_1.tscn") as PackedScene
	if shell_scene == null:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Building shell scene could not be loaded.")
		return false
	var shell := shell_scene.instantiate() as Node3D
	if shell == null:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Building shell scene root must be Node3D.")
		return false
	root.add_child(shell)
	await process_frame

	var room_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
		12.0,
		10.0,
		"NO CORRIDOR",
		3,
		"SQUARED"
	)
	if int(room_plan.get("room_count", 0)) != 3 or not _room_plan_respects_minimum(room_plan) or not _no_corridor_centre_spine_is_complete(room_plan) or not bool(shell.call("configure_dimensions", 12.0, 10.0, "SQUARED", room_plan, 2)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Three-room, two-storey squared shell configuration must build.")
		shell.queue_free()
		return false

	var expected_floor_height_metres := 3.6 * 0.9893
	var source_wall := shell.get_node_or_null("SquaredWalls/NorthWall") as Node3D
	var source_wall_geometry := source_wall.get_node_or_null("WallGeometry") as MeshInstance3D if source_wall != null else null
	var source_wall_mesh := source_wall_geometry.mesh as BoxMesh if source_wall_geometry != null else null
	var source_wall_collision := source_wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D if source_wall != null else null
	var source_wall_collision_box := source_wall_collision.shape as BoxShape3D if source_wall_collision != null else null
	var floor_height_geometry_valid := (
		is_equal_approx(float(shell.get_meta("wall_height_metres", 0.0)), expected_floor_height_metres)
		and is_equal_approx(float(shell.get_meta("floor_height_reduction_percent", 0.0)), 1.07)
		and source_wall_mesh != null
		and is_equal_approx(source_wall_mesh.size.y, expected_floor_height_metres)
		and source_wall_geometry != null
		and is_equal_approx(source_wall_geometry.position.y, expected_floor_height_metres * 0.5)
		and source_wall_collision_box != null
		and is_equal_approx(source_wall_collision_box.size.y, expected_floor_height_metres)
		and source_wall_collision != null
		and is_equal_approx(source_wall_collision.position.y, expected_floor_height_metres * 0.5)
	)
	var generated_floors := shell.get_node_or_null("GeneratedFloors") as Node3D
	var exterior_details := shell.get_node_or_null("GeneratedExteriorDetails") as Node3D
	var first_floor := generated_floors.get_node_or_null("FloorPlan_01") as Node3D if generated_floors != null else null
	var second_floor := generated_floors.get_node_or_null("FloorPlan_02") as Node3D if generated_floors != null else null
	var first_partitions := first_floor.get_node_or_null("RoomPartitions") as Node3D if first_floor != null else null
	var second_partitions := second_floor.get_node_or_null("RoomPartitions") as Node3D if second_floor != null else null
	if first_partitions == null or second_partitions == null or exterior_details == null or not floor_height_geometry_valid or not is_equal_approx(second_floor.position.y, expected_floor_height_metres):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Both floors must expose their real room partitions and exterior wall geometry at the reduced 3.56148 m storey height.")
		shell.queue_free()
		return false

	var first_counts: Array = first_partitions.get_meta("room_window_openings_per_room", [])
	var second_counts: Array = second_partitions.get_meta("room_window_openings_per_room", [])
	var room_counts_valid := first_counts.size() == 3 and second_counts.size() == 3
	room_counts_valid = room_counts_valid and bool(first_partitions.get_meta("room_windows_complete", false)) and bool(second_partitions.get_meta("room_windows_complete", false))
	var square_portal_room_indices: Array[int] = [
		int(first_partitions.get_meta("entrance_room_index", -1)),
		int(first_partitions.get_meta("exit_room_index", -1))
	]
	for room_index in range(first_counts.size()):
		var should_have_ground_floor_window := not square_portal_room_indices.has(room_index)
		room_counts_valid = room_counts_valid and int(first_counts[room_index]) == (1 if should_have_ground_floor_window else 0)
	for window_count_value in second_counts:
		room_counts_valid = room_counts_valid and int(window_count_value) == 1
	var first_door_counts: Array = first_partitions.get_meta("room_access_doors_per_room", [])
	var second_door_counts: Array = second_partitions.get_meta("room_access_doors_per_room", [])
	var room_doors_valid := first_door_counts.size() == 3 and second_door_counts.size() == 3
	room_doors_valid = room_doors_valid and _room_access_doors_use_distinct_wall_sections(first_partitions) and _room_access_doors_use_distinct_wall_sections(second_partitions)
	for door_count_value in first_door_counts + second_door_counts:
		room_doors_valid = room_doors_valid and int(door_count_value) >= 2
	room_doors_valid = room_doors_valid and bool(first_partitions.get_meta("room_access_doors_complete", false)) and bool(second_partitions.get_meta("room_access_doors_complete", false))
	var square_room_door_widths: Array = first_partitions.get_meta("door_opening_widths_metres", []) + second_partitions.get_meta("door_opening_widths_metres", [])
	var square_room_door_geometry_valid := not square_room_door_widths.is_empty()
	for room_door_width in square_room_door_widths:
		square_room_door_geometry_valid = square_room_door_geometry_valid and float(room_door_width) >= 0.8
	var generated_window_count := (
		int(exterior_details.get_meta("window_opening_geometry_count", 0))
		+ int(first_partitions.get_meta("window_opening_geometry_count", 0))
		+ int(second_partitions.get_meta("window_opening_geometry_count", 0))
	)
	var squared_window_dimensions: Array = (
		exterior_details.get_meta("window_opening_dimensions_metres", [])
		+ first_partitions.get_meta("window_opening_dimensions_metres", [])
		+ second_partitions.get_meta("window_opening_dimensions_metres", [])
	)
	var square_windows_valid := not squared_window_dimensions.is_empty()
	var full_size_rectangular_window_found := false
	for dimension_value in squared_window_dimensions:
		var dimensions: Vector2 = dimension_value
		square_windows_valid = square_windows_valid and dimensions.x > 0.0 and dimensions.y > 0.0
		if is_equal_approx(dimensions.x, 2.0) and is_equal_approx(dimensions.y, 1.7):
			full_size_rectangular_window_found = true
	var square_door_widths: Array = exterior_details.get_meta("door_opening_widths_metres", [])
	var square_full_width_portal_count := 0
	for door_width_value in square_door_widths:
		if is_equal_approx(float(door_width_value), 1.5):
			square_full_width_portal_count += 1
	var square_portals_valid := square_full_width_portal_count >= 2 and str(shell.get_meta("entrance_side", "")) == "SOUTH" and str(shell.get_meta("exit_side", "")) == "NORTH" and int(shell.get_meta("entrance_exit_openings_count", 0)) == 2
	var square_openings_centered := _opening_centres_are_wall_centred(exterior_details, "door") and _opening_centres_are_wall_centred(exterior_details, "window") and _opening_centres_are_wall_centred(first_partitions, "door") and _opening_centres_are_wall_centred(second_partitions, "door")
	var second_floor_uses_local_wall_height := false
	for upper_partition_piece in second_partitions.get_children():
		if upper_partition_piece is Node3D and absf((upper_partition_piece as Node3D).position.y) < 0.01:
			second_floor_uses_local_wall_height = true
			break
	var expected_square_window_count := int(first_partitions.get_meta("window_opening_count", -1)) + int(second_partitions.get_meta("window_opening_count", -1))
	if not room_counts_valid or not room_doors_valid or not square_room_door_geometry_valid or generated_window_count != expected_square_window_count or int(first_partitions.get_meta("window_opening_geometry_count", 0)) != 0 or int(second_partitions.get_meta("window_opening_geometry_count", 0)) != 0 or not second_floor_uses_local_wall_height:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: No Corridor entrance/exit rooms must be windowless on the ground floor, upper shell rooms keep their windows, and every room retains two doors on distinct wall sections.")
		shell.queue_free()
		return false
	if not is_equal_approx(float(shell.get_meta("door_opening_width_metres", 0.0)), 1.5) or not square_portals_valid or not square_openings_centered:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Squared buildings must have centered 1.50 m entrance and exit openings plus centered room doors and windows.")
		shell.queue_free()
		return false
	if not square_windows_valid or not full_size_rectangular_window_found:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Generated square-building windows must retain rectangular 2.00 m by 1.70 m proportions where the wall span permits.")
		shell.queue_free()
		return false
	var generated_windows := shell.get_node_or_null("GeneratedWindows") as Node3D
	var generated_window_child_count := generated_windows.get_child_count() if generated_windows != null else -1
	var sliding_window_contract_valid := (
		generated_windows != null
		and generated_window_child_count > 0
		and await _sliding_window_interaction_contract_is_valid(generated_windows.get_child(0) as Node3D)
	)
	if generated_windows == null or generated_window_child_count != generated_window_count or not sliding_window_contract_valid:
		_fail(
			"BUILDING_ROOM_WINDOWS_SMOKE_TEST: Exterior window assembly check failed "
			+ "(opening_count=%d, generated_nodes=%d, sliding_contract=%s)."
			% [generated_window_count, generated_window_child_count, str(sliding_window_contract_valid)]
		)
		shell.queue_free()
		return false

	var circular_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
		16.0,
		12.0,
		"NO CORRIDOR",
		3,
		"CIRCULAR"
	)
	if int(circular_plan.get("room_count", 0)) != 3 or not _room_plan_respects_minimum(circular_plan) or not _no_corridor_centre_spine_is_complete(circular_plan) or not bool(shell.call("configure_dimensions", 16.0, 12.0, "CIRCULAR", circular_plan, 2)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Three-room, two-storey circular shell configuration must build.")
		shell.queue_free()
		return false
	var circular_details := shell.get_node_or_null("GeneratedExteriorDetails") as Node3D
	var circular_floor_one := generated_floors.get_node_or_null("FloorPlan_01") as Node3D
	var circular_floor_two := generated_floors.get_node_or_null("FloorPlan_02") as Node3D
	var circular_partitions_one := circular_floor_one.get_node_or_null("RoomPartitions") as Node3D if circular_floor_one != null else null
	var circular_partitions_two := circular_floor_two.get_node_or_null("RoomPartitions") as Node3D if circular_floor_two != null else null
	var circular_room_counts: Array = circular_partitions_one.get_meta("room_window_openings_per_room", []) if circular_partitions_one != null else []
	var circular_room_counts_two: Array = circular_partitions_two.get_meta("room_window_openings_per_room", []) if circular_partitions_two != null else []
	var circular_window_counts_valid := circular_room_counts.size() == 3 and circular_room_counts_two.size() == 3
	circular_window_counts_valid = circular_window_counts_valid and bool(circular_partitions_one.get_meta("room_windows_complete", false)) and bool(circular_partitions_two.get_meta("room_windows_complete", false))
	var circular_portal_room_indices: Array[int] = [
		int(circular_partitions_one.get_meta("entrance_room_index", -1)),
		int(circular_partitions_one.get_meta("exit_room_index", -1))
	]
	for room_index in range(circular_room_counts.size()):
		var circular_should_have_ground_floor_window := not circular_portal_room_indices.has(room_index)
		circular_window_counts_valid = circular_window_counts_valid and int(circular_room_counts[room_index]) == (1 if circular_should_have_ground_floor_window else 0)
	for circular_window_count in circular_room_counts_two:
		circular_window_counts_valid = circular_window_counts_valid and int(circular_window_count) == 1
	var circular_door_counts: Array = circular_partitions_one.get_meta("room_access_doors_per_room", []) if circular_partitions_one != null else []
	var circular_door_counts_two: Array = circular_partitions_two.get_meta("room_access_doors_per_room", []) if circular_partitions_two != null else []
	var circular_room_doors_valid := circular_door_counts.size() == 3 and circular_door_counts_two.size() == 3
	circular_room_doors_valid = circular_room_doors_valid and _room_access_doors_use_distinct_wall_sections(circular_partitions_one) and _room_access_doors_use_distinct_wall_sections(circular_partitions_two)
	for circular_door_count in circular_door_counts + circular_door_counts_two:
		circular_room_doors_valid = circular_room_doors_valid and int(circular_door_count) >= 2
	circular_room_doors_valid = circular_room_doors_valid and bool(circular_partitions_one.get_meta("room_access_doors_complete", false)) and bool(circular_partitions_two.get_meta("room_access_doors_complete", false))
	var circular_room_door_widths: Array = circular_partitions_one.get_meta("door_opening_widths_metres", []) + circular_partitions_two.get_meta("door_opening_widths_metres", [])
	var circular_room_door_geometry_valid := not circular_room_door_widths.is_empty()
	for circular_room_door_width in circular_room_door_widths:
		circular_room_door_geometry_valid = circular_room_door_geometry_valid and float(circular_room_door_width) >= 0.8
	var circular_generated_windows := int(circular_details.get_meta("window_opening_geometry_count", 0)) if circular_details != null else 0
	var circular_window_dimensions: Array = circular_details.get_meta("window_opening_dimensions_metres", []) if circular_details != null else []
	var circular_windows_valid := not circular_window_dimensions.is_empty()
	var circular_full_size_rectangular_window_found := false
	for circular_dimension_value in circular_window_dimensions:
		var circular_dimensions: Vector2 = circular_dimension_value
		circular_windows_valid = circular_windows_valid and circular_dimensions.x > 0.0 and circular_dimensions.y > 0.0
		if is_equal_approx(circular_dimensions.x, 2.0) and is_equal_approx(circular_dimensions.y, 1.7):
			circular_full_size_rectangular_window_found = true
	var circular_door_widths: Array = circular_details.get_meta("door_opening_widths_metres", []) if circular_details != null else []
	var circular_full_width_portal_count := 0
	for circular_door_width_value in circular_door_widths:
		if is_equal_approx(float(circular_door_width_value), 1.5):
			circular_full_width_portal_count += 1
	var circular_portals_valid := circular_full_width_portal_count >= 2 and str(shell.get_meta("entrance_side", "")) == "SOUTH" and str(shell.get_meta("exit_side", "")) == "NORTH" and int(shell.get_meta("entrance_exit_openings_count", 0)) == 2
	var circular_openings_centered := _opening_centres_are_wall_centred(circular_details, "door") and _opening_centres_are_wall_centred(circular_details, "window") and _opening_centres_are_wall_centred(circular_partitions_one, "door")
	var expected_circular_window_count := int(circular_partitions_one.get_meta("window_opening_count", -1)) + int(circular_partitions_two.get_meta("window_opening_count", -1))
	if not circular_window_counts_valid or not circular_room_doors_valid or not circular_room_door_geometry_valid or circular_generated_windows != expected_circular_window_count or int(circular_partitions_one.get_meta("window_opening_geometry_count", 0)) != 0 or int(circular_partitions_two.get_meta("window_opening_geometry_count", 0)) != 0:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Circular No Corridor entrance/exit rooms must be windowless on the ground floor, upper shell rooms keep their windows, and all rooms retain doors on separate wall sections.")
		shell.queue_free()
		return false
	if not circular_windows_valid or not circular_full_size_rectangular_window_found:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Circular-building windows must retain rectangular 2.00 m by 1.70 m proportions where the wall span permits.")
		shell.queue_free()
		return false
	var circular_windows_root := shell.get_node_or_null("GeneratedWindows") as Node3D
	if circular_windows_root == null or circular_windows_root.get_child_count() != circular_generated_windows or circular_windows_root.get_child_count() <= 0 or not await _sliding_window_interaction_contract_is_valid(circular_windows_root.get_child(0) as Node3D):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Circular exterior openings must use the same authored sliding glass-window assembly and side-aware interaction.")
		shell.queue_free()
		return false
	if not circular_portals_valid or not circular_openings_centered:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Circular buildings must have centered 1.50 m entrance and exit openings plus centered room doors and windows.")
		shell.queue_free()
		return false

	var circular_partition_edges_one := int(circular_partitions_one.get_meta("circular_partition_edge_count", 0)) if circular_partitions_one != null else 0
	var circular_partition_edges_two := int(circular_partitions_two.get_meta("circular_partition_edge_count", 0)) if circular_partitions_two != null else 0
	var circular_boundary_connections_one := int(circular_partitions_one.get_meta("circular_partition_boundary_connection_count", 0)) if circular_partitions_one != null else 0
	var circular_boundary_connections_two := int(circular_partitions_two.get_meta("circular_partition_boundary_connection_count", 0)) if circular_partitions_two != null else 0
	if circular_partition_edges_one < 2 or circular_partition_edges_two < 2 or circular_boundary_connections_one < 2 or circular_boundary_connections_two < 2:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Circular room partitions must stay straight and connect directly to the curved shell on every exposed end. Edges: %d/%d; shell connections: %d/%d." % [circular_partition_edges_one, circular_partition_edges_two, circular_boundary_connections_one, circular_boundary_connections_two])
		shell.queue_free()
		return false


	if not await _run_internal_room_window_exclusion_test(shell):
		shell.queue_free()
		return false

	if not await _run_exterior_shell_integrity_matrix_test(shell):
		shell.queue_free()
		return false

	var single_room_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
		5.0,
		5.0,
		"NO CORRIDOR",
		1,
		"SQUARED"
	)
	if int(single_room_plan.get("room_count", 0)) != 1 or not bool(shell.call("configure_dimensions", 5.0, 5.0, "SQUARED", single_room_plan, 1)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: A one-room minimum-footprint building must retain its exterior access door.")
		shell.queue_free()
		return false
	var single_floor := generated_floors.get_node_or_null("FloorPlan_01") as Node3D
	var single_partitions := single_floor.get_node_or_null("RoomPartitions") as Node3D if single_floor != null else null
	var single_room_doors: Array = single_partitions.get_meta("room_access_doors_per_room", []) if single_partitions != null else []
	if single_room_doors.size() != 1 or int(single_room_doors[0]) < 2 or not bool(single_partitions.get_meta("room_access_doors_complete", false)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: The single room must retain its two real outer entrance/exit doorways.")
		shell.queue_free()
		return false

	var corridor_layout_cases: Array[String] = ["CORRIDOR"]
	var corridor_shape_cases: Array[String] = ["SQUARED", "CIRCULAR"]
	for test_shape in corridor_shape_cases:
		for test_layout_type in corridor_layout_cases:
			var test_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
				20.0,
				20.0,
				test_layout_type,
				4,
				test_shape
			)
			if int(test_plan.get("room_count", 0)) != 4 or str(test_plan.get("corridor_layout", "")) != "STRAIGHT" or not bool(shell.call("configure_dimensions", 20.0, 20.0, test_shape, test_plan, 1)):
				_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: %s %s must generate a four-room plan using the corridor." % [test_shape, test_layout_type])
				shell.queue_free()
				return false
			var test_floor := generated_floors.get_node_or_null("FloorPlan_01") as Node3D
			var test_partitions := test_floor.get_node_or_null("RoomPartitions") as Node3D if test_floor != null else null
			var test_corridors := test_floor.get_node_or_null("CorridorSurfaces") as Node3D if test_floor != null else null
			var test_corridor_valid := test_corridors != null and test_corridors.get_child_count() > 0
			if test_shape == "SQUARED":
				var test_straight_corridor := test_corridors.get_child(0) as MeshInstance3D if test_corridors != null and test_corridors.get_child_count() == 1 else null
				test_corridor_valid = test_corridor_valid and test_straight_corridor != null and is_equal_approx(test_straight_corridor.scale.x, ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH)
			elif test_corridors != null:
				for corridor_piece_value in test_corridors.get_children():
					var corridor_piece := corridor_piece_value as MeshInstance3D
					test_corridor_valid = test_corridor_valid and corridor_piece != null and is_equal_approx(corridor_piece.scale.x, ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH)
			var test_door_counts: Array = test_partitions.get_meta("room_access_doors_per_room", []) if test_partitions != null else []
			var test_doors_valid := test_door_counts.size() == 4 and bool(test_partitions.get_meta("room_access_doors_complete", false))
			test_doors_valid = test_doors_valid and _room_access_doors_use_distinct_wall_sections(test_partitions)
			for test_door_count in test_door_counts:
				test_doors_valid = test_doors_valid and int(test_door_count) >= 2
			var test_door_widths: Array = test_partitions.get_meta("door_opening_widths_metres", []) if test_partitions != null else []
			var test_door_geometry_valid := not test_door_widths.is_empty()
			for test_door_width in test_door_widths:
				test_door_geometry_valid = test_door_geometry_valid and float(test_door_width) >= 0.8
			var test_window_counts: Array = test_partitions.get_meta("room_window_openings_per_room", []) if test_partitions != null else []
			var test_exterior_requirements: Array = test_partitions.get_meta("room_exterior_window_required_per_room", []) if test_partitions != null else []
			var test_portal_room_indices: Array[int] = [
				int(test_partitions.get_meta("entrance_room_index", -1)) if test_partitions != null else -1,
				int(test_partitions.get_meta("exit_room_index", -1)) if test_partitions != null else -1
			]
			var test_windows_valid := (
				test_window_counts.size() == 4
				and test_exterior_requirements.size() == 4
				and test_portal_room_indices[0] >= 0
				and test_portal_room_indices[1] >= 0
				and test_portal_room_indices[0] != test_portal_room_indices[1]
				and bool(test_partitions.get_meta("room_windows_complete", false))
			)
			var expected_test_window_count := 0
			for room_index in range(test_window_counts.size()):
				var should_have_test_window := bool(test_exterior_requirements[room_index]) and not test_portal_room_indices.has(room_index)
				if should_have_test_window:
					expected_test_window_count += 1
				test_windows_valid = test_windows_valid and int(test_window_counts[room_index]) == (1 if should_have_test_window else 0)
			test_windows_valid = test_windows_valid and int(test_partitions.get_meta("window_opening_count", -1)) == expected_test_window_count
			var test_exterior_details := shell.get_node_or_null("GeneratedExteriorDetails") as Node3D
			test_windows_valid = test_windows_valid and test_exterior_details != null and int(test_exterior_details.get_meta("window_opening_geometry_count", -1)) == expected_test_window_count
			if test_shape == "CIRCULAR":
				var test_circular_walls := shell.get_node_or_null("CircularWallSegments") as Node3D
				var test_generated_room_indices: Array = test_circular_walls.get_meta("circular_exterior_window_room_indices", []) if test_circular_walls != null else []
				test_windows_valid = test_windows_valid and test_circular_walls != null and int(test_circular_walls.get_meta("circular_portal_window_count", -1)) == 0 and int(test_circular_walls.get_meta("circular_exterior_windows_generated", -1)) == expected_test_window_count
				for portal_room_index in test_portal_room_indices:
					test_windows_valid = test_windows_valid and not test_generated_room_indices.has(portal_room_index)
			if not test_corridor_valid or not test_doors_valid or not test_door_geometry_valid or not test_windows_valid:
				_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: %s %s must keep corridor access, at least two real doors per room, and windows in every eligible room except the two entrance/exit rooms. Door counts: %s; window counts: %s." % [test_shape, test_layout_type, str(test_door_counts), str(test_window_counts)])
				shell.queue_free()
				return false

	shell.queue_free()
	print("BUILDING_ROOM_WINDOWS_SMOKE_TEST: PASS - square and circular Corridor and No Corridor rooms retain access doors; only ground-floor entrance/exit rooms are windowless.")
	return true

func _no_corridor_centre_spine_is_complete(room_plan: Dictionary) -> bool:
	var corridors: Array = room_plan.get("corridors", [])
	if str(room_plan.get("layout_type", "")) != "NO CORRIDOR" or not corridors.is_empty():
		return false
	var rooms: Array = room_plan.get("rooms", [])
	var grid_rows: Array = room_plan.get("room_grid_rows", [])
	if rooms.is_empty() or grid_rows.is_empty():
		return false
	var expected_rows := int(grid_rows[0])
	var centre_row_keys: Dictionary = {}
	for room_value in rooms:
		var room: Rect2 = room_value
		if room.position.x <= 0.001 and room.end.x >= -0.001:
			centre_row_keys[snappedf(room.position.y, 0.01)] = true
	return expected_rows > 0 and centre_row_keys.size() == expected_rows


func _room_access_doors_use_distinct_wall_sections(partitions: Node3D) -> bool:
	if partitions == null:
		return false
	var door_counts: Array = partitions.get_meta("room_access_doors_per_room", [])
	var wall_sections: Array = partitions.get_meta("room_access_door_wall_sections", [])
	if door_counts.size() == 0 or wall_sections.size() != door_counts.size():
		return false
	for room_index in range(door_counts.size()):
		if int(door_counts[room_index]) < 2:
			return false
		var unique_sections: Dictionary = {}
		for section_id_value in wall_sections[room_index]:
			var section_id := str(section_id_value)
			var is_planar_wall := ["WALL_NORTH", "WALL_SOUTH", "WALL_EAST", "WALL_WEST"].has(section_id)
			var is_curved_wall := section_id.begins_with("CURVED_EXTERIOR_")
			if not is_planar_wall and not is_curved_wall:
				return false
			unique_sections[section_id] = true
		if unique_sections.size() < 2 or unique_sections.size() != wall_sections[room_index].size():
			return false
	return true


func _opening_centres_are_wall_centred(container: Node3D, opening_kind: String) -> bool:
	if container == null:
		return false
	var centres: Array = container.get_meta(opening_kind + "_opening_center_offsets_metres", [])
	var spans: Array = container.get_meta(opening_kind + "_opening_wall_spans_metres", [])
	if centres.size() != spans.size():
		return false
	for index in range(centres.size()):
		if not is_equal_approx(float(centres[index]), float(spans[index]) * 0.5):
			return false
	return true


func _run_exterior_shell_integrity_matrix_test(shell: Node3D) -> bool:
	# Exercise both footprints in both axis orientations, with three storeys.
	# The thin/elongated circular cases used to hide too-short window spans
	# before any replacement wall could be generated.
	var cases: Array[Dictionary] = [
		{"width": 80.0, "depth": 5.0, "shape": "SQUARED"},
		{"width": 5.0, "depth": 80.0, "shape": "SQUARED"},
		{"width": 80.0, "depth": 5.0, "shape": "CIRCULAR"},
		{"width": 5.0, "depth": 80.0, "shape": "CIRCULAR"},
		{"width": 24.0, "depth": 8.0, "shape": "SQUARED"},
		{"width": 8.0, "depth": 24.0, "shape": "SQUARED"},
		{"width": 24.0, "depth": 8.0, "shape": "CIRCULAR"},
		{"width": 8.0, "depth": 24.0, "shape": "CIRCULAR"},
		{"width": 30.0, "depth": 30.0, "shape": "CIRCULAR"}
	]
	for test_case in cases:
		var width := float(test_case.get("width", 0.0))
		var depth := float(test_case.get("depth", 0.0))
		var shape := str(test_case.get("shape", "SQUARED"))
		var plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
			width,
			depth,
			"NO CORRIDOR",
			-1,
			shape
		)
		if int(plan.get("room_count", 0)) <= 0 or not _room_plan_respects_minimum(plan):
			_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: Could not produce a valid %s room plan for %.1f m x %.1f m." % [shape, width, depth])
			return false
		if not bool(shell.call("configure_dimensions", width, depth, shape, plan, 3)):
			_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: %s shell failed to configure at %.1f m x %.1f m." % [shape, width, depth])
			return false

		var generated_exterior := shell.get_node_or_null("GeneratedExteriorWalls") as Node3D
		if generated_exterior == null or generated_exterior.get_child_count() != 2:
			_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: %s shell at %.1f m x %.1f m must create both upper-storey shells." % [shape, width, depth])
			return false

		if shape == "SQUARED":
			var base_walls := shell.get_node_or_null("SquaredWalls") as Node3D
			if not _squared_shell_storey_has_no_unreplaced_gaps(base_walls):
				_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: Squared ground-floor perimeter has an unreplaced wall gap at %.1f m x %.1f m." % [width, depth])
				return false
			for storey in generated_exterior.get_children():
				if not _squared_shell_storey_has_no_unreplaced_gaps(storey as Node3D):
					_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: Squared upper-storey perimeter has an unreplaced wall gap at %.1f m x %.1f m." % [width, depth])
					return false
		else:
			var base_walls := shell.get_node_or_null("CircularWallSegments") as Node3D
			if not _circular_shell_storey_has_no_unreplaced_gaps(base_walls):
				_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: Circular ground-floor perimeter has an unreplaced wall gap at %.1f m x %.1f m." % [width, depth])
				return false
			for storey in generated_exterior.get_children():
				if not _circular_shell_storey_has_no_unreplaced_gaps(storey as Node3D):
					_fail("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: Circular upper-storey perimeter has an unreplaced wall gap at %.1f m x %.1f m." % [width, depth])
					return false
		await process_frame

	print("BUILDING_PERIMETER_INTEGRITY_SMOKE_TEST: PASS - square and circular shells remain complete across wide, deep, shallow and balanced three-storey configurations.")
	return true


func _squared_shell_storey_has_no_unreplaced_gaps(walls: Node3D) -> bool:
	if walls == null or walls.get_child_count() != 4:
		return false
	for wall_value in walls.get_children():
		var wall := wall_value as Node3D
		if wall == null:
			return false
		if not wall.visible and int(wall.get_meta("opening_replacement_piece_count", 0)) <= 0:
			return false
	return true


func _circular_shell_storey_has_no_unreplaced_gaps(walls: Node3D) -> bool:
	if walls == null or walls.get_child_count() != 64:
		return false
	var replaced_window_segments: Array = walls.get_meta("circular_window_segment_indices", [])
	var replaced_door_segments: Array = walls.get_meta("circular_exterior_door_segment_indices", [])
	var generated_window_count := int(walls.get_meta("circular_exterior_windows_generated", 0))
	var generated_segment_window_count := int(
		walls.get_meta("circular_exterior_segment_windows_generated", generated_window_count)
	)
	if generated_segment_window_count > 0 and replaced_window_segments.size() < generated_segment_window_count:
		return false
	var generated_door_count := int(walls.get_meta("circular_exterior_doors_generated", 0))
	var generated_door_room_indices: Array = walls.get_meta("circular_exterior_door_room_indices", [])
	if generated_door_count != generated_door_room_indices.size():
		return false
	if generated_door_count > 0 and replaced_door_segments.is_empty():
		return false
	var entrance_replacement_piece_count := int(walls.get_meta("circular_entrance_replacement_piece_count", 0))
	var exit_replacement_piece_count := int(walls.get_meta("circular_exit_replacement_piece_count", 0))
	for segment_index in range(64):
		var segment := walls.get_child(segment_index) as Node3D
		if segment == null:
			return false
		var is_entrance_segment := segment_index >= 11 and segment_index <= 20
		var is_exit_segment := segment_index >= 43 and segment_index <= 52
		var replaced_for_window := replaced_window_segments.has(segment_index)
		var replaced_for_door := replaced_door_segments.has(segment_index)
		if (replaced_for_window or replaced_for_door) and segment.visible:
			return false
		if is_entrance_segment:
			if entrance_replacement_piece_count > 0 and segment.visible:
				return false
			if entrance_replacement_piece_count <= 0 and not segment.visible:
				return false
			continue
		if is_exit_segment:
			if exit_replacement_piece_count > 0 and segment.visible:
				return false
			if exit_replacement_piece_count <= 0 and not segment.visible:
				return false
			continue
		if not segment.visible and not replaced_for_window and not replaced_for_door:
			return false
	return true



func _sliding_window_interaction_contract_is_valid(window: Node3D) -> bool:
	if window == null:
		return false
	for method_name in ["configure_dimensions", "get_interaction_action", "toggle_window", "is_window_open", "get_active_sliding_panel_side"]:
		if not window.has_method(method_name):
			return false
	# All authored aluminium members must use the shared Metal PBR material,
	# and both sliding panes must use the shared Glass PBR material.
	const FRAME_MATERIAL_PATH := "res://scenes/world/world_metal_fence_material.tres"
	const GLASS_MATERIAL_PATH := "res://scenes/world/world_glass_fence_material.tres"
	const FRAME_TEXTURE_PATHS := [
		"res://Textures/Metal/1Albedo.jpg",
		"res://Textures/Metal/1Metalic.jpg",
		"res://Textures/Metal/1Normal.jpg",
		"res://Textures/Metal/1Ao.jpg"
	]
	const GLASS_TEXTURE_PATHS := [
		"res://Textures/Glass/1Albedo.jpg",
		"res://Textures/Glass/1Normal.jpg",
		"res://Textures/Glass/1Roughness.jpg",
		"res://Textures/Glass/1Ao.jpg"
	]
	var frame_resource := load(FRAME_MATERIAL_PATH) as StandardMaterial3D
	var glass_resource := load(GLASS_MATERIAL_PATH) as StandardMaterial3D
	if frame_resource == null or glass_resource == null:
		return false
	var frame_textures := [
		frame_resource.albedo_texture,
		frame_resource.metallic_texture,
		frame_resource.normal_texture,
		frame_resource.ao_texture
	]
	var glass_textures := [
		glass_resource.albedo_texture,
		glass_resource.normal_texture,
		glass_resource.roughness_texture,
		glass_resource.ao_texture
	]
	for texture_index in range(FRAME_TEXTURE_PATHS.size()):
		var frame_texture := frame_textures[texture_index] as Texture2D
		if frame_texture == null or frame_texture.resource_path != FRAME_TEXTURE_PATHS[texture_index]:
			return false
	for texture_index in range(GLASS_TEXTURE_PATHS.size()):
		var glass_texture := glass_textures[texture_index] as Texture2D
		if glass_texture == null or glass_texture.resource_path != GLASS_TEXTURE_PATHS[texture_index]:
			return false
	var frame_mesh_paths := [
		"OuterTopRail", "OuterBottomRail", "OuterLeftJamb", "OuterRightJamb", "WindowSill",
		"LeftPanel/PanelTopRail", "LeftPanel/PanelBottomRail", "LeftPanel/PanelLeftStile",
		"LeftPanel/PanelRightStile", "LeftPanel/OuterPullHandle", "LeftPanel/InnerPullHandle",
		"RightPanel/PanelTopRail", "RightPanel/PanelBottomRail", "RightPanel/PanelLeftStile",
		"RightPanel/PanelRightStile", "RightPanel/OuterPullHandle", "RightPanel/InnerPullHandle"
	]
	for mesh_path in frame_mesh_paths:
		var frame_mesh_instance := window.get_node_or_null(mesh_path) as MeshInstance3D
		if frame_mesh_instance == null or frame_mesh_instance.get_active_material(0) == null:
			return false
		if frame_mesh_instance.get_active_material(0).resource_path != FRAME_MATERIAL_PATH:
			return false
	for glass_path in ["LeftPanel/Glass", "RightPanel/Glass"]:
		var glass_mesh_instance := window.get_node_or_null(glass_path) as MeshInstance3D
		if glass_mesh_instance == null or glass_mesh_instance.get_active_material(0) == null:
			return false
		if glass_mesh_instance.get_active_material(0).resource_path != GLASS_MATERIAL_PATH:
			return false
	if str(window.get_meta("frame_material", "")) != FRAME_MATERIAL_PATH or str(window.get_meta("glass_material", "")) != GLASS_MATERIAL_PATH:
		return false
	var left_panel := window.get_node_or_null("LeftPanel") as AnimatableBody3D
	var right_panel := window.get_node_or_null("RightPanel") as AnimatableBody3D
	var outside_target := window.get_node_or_null("OutsideInteractionTarget") as Area3D
	var inside_target := window.get_node_or_null("InsideInteractionTarget") as Area3D
	if left_panel == null or right_panel == null or outside_target == null or inside_target == null:
		return false
	if not left_panel.sync_to_physics or not right_panel.sync_to_physics:
		return false
	if outside_target.collision_layer != 8 or inside_target.collision_layer != 8:
		return false
	if str(outside_target.get_meta("interaction_type", "")) != "building_glass_window" or str(inside_target.get_meta("interaction_type", "")) != "building_glass_window":
		return false
	var dimensions: Vector2 = window.get_meta("window_opening_dimensions_metres", Vector2.ZERO)
	if dimensions.x <= 0.0 or dimensions.y <= 0.0 or dimensions.y > 1.7 + 0.001:
		return false
	if str(window.call("get_interaction_action")) != "Open":
		return false
	var left_home_x := left_panel.position.x
	var right_home_x := right_panel.position.x
	var left_player_position := window.to_global(Vector3(-0.8, 0.0, 1.2))
	if not bool(window.call("toggle_window", left_player_position, false)):
		return false
	var left_open_tween := window.get("_window_tween") as Tween
	if left_open_tween != null and left_open_tween.is_running():
		await left_open_tween.finished
	await physics_frame
	if not bool(window.call("is_window_open")) or str(window.call("get_active_sliding_panel_side")) != "LEFT":
		return false
	if left_panel.position.x <= left_home_x or not is_equal_approx(right_panel.position.x, right_home_x):
		return false
	if str(window.call("get_interaction_action")) != "Close":
		return false
	if not bool(window.call("toggle_window", left_player_position, false)):
		return false
	var left_close_tween := window.get("_window_tween") as Tween
	if left_close_tween != null and left_close_tween.is_running():
		await left_close_tween.finished
	await physics_frame
	if bool(window.call("is_window_open")) or not is_equal_approx(left_panel.position.x, left_home_x):
		return false
	var right_player_position := window.to_global(Vector3(0.8, 0.0, -1.2))
	if not bool(window.call("toggle_window", right_player_position, false)):
		return false
	var right_open_tween := window.get("_window_tween") as Tween
	if right_open_tween != null and right_open_tween.is_running():
		await right_open_tween.finished
	await physics_frame
	if str(window.call("get_active_sliding_panel_side")) != "RIGHT":
		return false
	if right_panel.position.x >= right_home_x or not is_equal_approx(left_panel.position.x, left_home_x):
		return false
	if not bool(window.call("toggle_window", right_player_position, false)):
		return false
	var right_close_tween := window.get("_window_tween") as Tween
	if right_close_tween != null and right_close_tween.is_running():
		await right_close_tween.finished
	await physics_frame
	return not bool(window.call("is_window_open")) and is_equal_approx(right_panel.position.x, right_home_x)

func _run_internal_room_window_exclusion_test(shell: Node3D) -> bool:
	var square_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
		20.0,
		20.0,
		"NO CORRIDOR",
		9,
		"SQUARED"
	)
	if int(square_plan.get("room_count", 0)) != 9 or not bool(shell.call("configure_dimensions", 20.0, 20.0, "SQUARED", square_plan, 1)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: A 3-by-3 square layout must build for internal-room window exclusion.")
		return false

	var generated_floors := shell.get_node_or_null("GeneratedFloors") as Node3D
	var square_floor := generated_floors.get_node_or_null("FloorPlan_01") as Node3D if generated_floors != null else null
	var square_partitions := square_floor.get_node_or_null("RoomPartitions") as Node3D if square_floor != null else null
	var square_details := shell.get_node_or_null("GeneratedExteriorDetails") as Node3D
	if square_partitions == null or square_details == null:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Square internal-room test must expose room partitions and exterior window geometry.")
		return false

	var square_window_counts: Array = square_partitions.get_meta("room_window_openings_per_room", [])
	var square_exterior_requirements: Array = square_partitions.get_meta("room_exterior_window_required_per_room", [])
	var square_door_counts: Array = square_partitions.get_meta("room_access_doors_per_room", [])
	var square_door_wall_sections: Array = square_partitions.get_meta("room_access_door_wall_sections", [])
	var square_rooms_valid := square_window_counts.size() == 9 and square_exterior_requirements.size() == 9 and square_door_counts.size() == 9 and square_door_wall_sections.size() == 9
	var square_portal_room_indices: Array[int] = [
		int(square_partitions.get_meta("entrance_room_index", -1)),
		int(square_partitions.get_meta("exit_room_index", -1))
	]
	var square_internal_room_count := 0
	for room_index in range(9):
		var should_have_exterior_window := room_index != 4 and not square_portal_room_indices.has(room_index)
		square_rooms_valid = square_rooms_valid and bool(square_exterior_requirements[room_index]) == should_have_exterior_window
		square_rooms_valid = square_rooms_valid and int(square_window_counts[room_index]) == (1 if should_have_exterior_window else 0)
		square_rooms_valid = square_rooms_valid and int(square_door_counts[room_index]) >= 2
		var square_wall_sections: Array = square_door_wall_sections[room_index]
		var square_unique_wall_sections: Dictionary = {}
		for wall_section in square_wall_sections:
			square_unique_wall_sections[str(wall_section)] = true
		square_rooms_valid = square_rooms_valid and square_wall_sections.size() >= 2 and square_unique_wall_sections.size() == square_wall_sections.size()
		if not should_have_exterior_window:
			square_internal_room_count += 1
	square_rooms_valid = square_rooms_valid and square_internal_room_count == 3
	square_rooms_valid = square_rooms_valid and bool(square_partitions.get_meta("room_windows_complete", false))
	square_rooms_valid = square_rooms_valid and bool(square_partitions.get_meta("room_access_doors_complete", false))
	square_rooms_valid = square_rooms_valid and int(square_partitions.get_meta("window_opening_count", -1)) == 6
	square_rooms_valid = square_rooms_valid and int(square_partitions.get_meta("window_opening_geometry_count", -1)) == 0
	square_rooms_valid = square_rooms_valid and int(square_details.get_meta("window_opening_geometry_count", -1)) == 6
	if not square_rooms_valid:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: A 3-by-3 squared plan must give one exterior window to each of its eight shell rooms, zero windows to its centre room, and at least two doors to all nine rooms.")
		return false

	var circular_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(
		30.0,
		30.0,
		"NO CORRIDOR",
		9,
		"CIRCULAR"
	)
	if int(circular_plan.get("room_count", 0)) != 9 or not bool(shell.call("configure_dimensions", 30.0, 30.0, "CIRCULAR", circular_plan, 1)):
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: A 3-by-3 circular layout must build for internal-room window exclusion.")
		return false

	generated_floors = shell.get_node_or_null("GeneratedFloors") as Node3D
	var circular_floor := generated_floors.get_node_or_null("FloorPlan_01") as Node3D if generated_floors != null else null
	var circular_partitions := circular_floor.get_node_or_null("RoomPartitions") as Node3D if circular_floor != null else null
	var circular_details := shell.get_node_or_null("GeneratedExteriorDetails") as Node3D
	var circular_shell_walls := shell.get_node_or_null("CircularWallSegments") as Node3D
	if circular_partitions == null or circular_details == null or circular_shell_walls == null:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: Circular internal-room test must expose room partitions, exterior windows and perimeter segments.")
		return false

	var circular_window_counts: Array = circular_partitions.get_meta("room_window_openings_per_room", [])
	var circular_exterior_requirements: Array = circular_partitions.get_meta("room_exterior_window_required_per_room", [])
	var circular_door_counts: Array = circular_partitions.get_meta("room_access_doors_per_room", [])
	var circular_door_wall_sections: Array = circular_partitions.get_meta("room_access_door_wall_sections", [])
	var circular_rooms_valid := circular_window_counts.size() == 9 and circular_exterior_requirements.size() == 9 and circular_door_counts.size() == 9 and circular_door_wall_sections.size() == 9
	var circular_portal_room_indices: Array[int] = [
		int(circular_partitions.get_meta("entrance_room_index", -1)),
		int(circular_partitions.get_meta("exit_room_index", -1))
	]
	var circular_internal_room_count := 0
	var circular_exterior_room_count := 0
	for room_index in range(9):
		var has_exterior_window := bool(circular_exterior_requirements[room_index])
		var should_have_exterior_window := has_exterior_window and not circular_portal_room_indices.has(room_index)
		circular_rooms_valid = circular_rooms_valid and int(circular_window_counts[room_index]) == (1 if should_have_exterior_window else 0)
		circular_rooms_valid = circular_rooms_valid and int(circular_door_counts[room_index]) >= 2
		var circular_wall_sections: Array = circular_door_wall_sections[room_index]
		var circular_unique_wall_sections: Dictionary = {}
		for wall_section in circular_wall_sections:
			circular_unique_wall_sections[str(wall_section)] = true
		circular_rooms_valid = circular_rooms_valid and circular_wall_sections.size() >= 2 and circular_unique_wall_sections.size() == circular_wall_sections.size()
		if should_have_exterior_window:
			circular_exterior_room_count += 1
		else:
			circular_internal_room_count += 1
	circular_rooms_valid = circular_rooms_valid and circular_internal_room_count == 3 and circular_exterior_room_count == 6
	circular_rooms_valid = circular_rooms_valid and bool(circular_partitions.get_meta("room_windows_complete", false))
	circular_rooms_valid = circular_rooms_valid and bool(circular_partitions.get_meta("room_access_doors_complete", false))
	circular_rooms_valid = circular_rooms_valid and int(circular_partitions.get_meta("window_opening_count", -1)) == 6
	circular_rooms_valid = circular_rooms_valid and int(circular_partitions.get_meta("window_opening_geometry_count", -1)) == 0
	var generated_circular_room_indices: Array = circular_shell_walls.get_meta("circular_exterior_window_room_indices", [])
	circular_rooms_valid = circular_rooms_valid and generated_circular_room_indices.size() == 6
	circular_rooms_valid = circular_rooms_valid and int(circular_shell_walls.get_meta("circular_exterior_windows_generated", -1)) == 6
	circular_rooms_valid = circular_rooms_valid and int(circular_details.get_meta("window_opening_geometry_count", -1)) == 6
	if not circular_rooms_valid:
		_fail("BUILDING_ROOM_WINDOWS_SMOKE_TEST: A 3-by-3 circular plan must give one exterior window to each of its eight shell rooms, zero windows to its centre room, and at least two doors to all nine rooms.")
		return false

	print("BUILDING_ROOM_WINDOWS_SMOKE_TEST: PASS - No Corridor ground-floor entrance/exit rooms have no windows, other shell rooms keep one window, and all rooms have two access doors on distinct wall sections in squared and circular layouts.")
	return true


func _room_plan_respects_minimum(room_plan: Dictionary) -> bool:
	var minimum_size: Vector2 = ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE
	var room_rectangles: Array = room_plan.get("rooms", [])
	if room_rectangles.is_empty():
		return false
	for room_value in room_rectangles:
		var room_rect: Rect2 = room_value
		if room_rect.size.x < minimum_size.x or room_rect.size.y < minimum_size.y:
			return false
	return true



func _run_building_door_geometry_test() -> bool:
	var shell_scene := load("res://scenes/world/building_shell_stage_1.tscn") as PackedScene
	if shell_scene == null:
		_fail("BUILDING_DOORS_SMOKE_TEST: Authored building shell could not be loaded.")
		return false
	var room_plan: Dictionary = ROOM_LAYOUT_CALCULATOR.build_plan(12.0, 10.0, "NO CORRIDOR", 3, "SQUARED")
	var shell := shell_scene.instantiate() as Node3D
	if shell == null:
		_fail("BUILDING_DOORS_SMOKE_TEST: Building shell root must be Node3D.")
		return false
	root.add_child(shell)
	await process_frame

	for design in ["WOOD", "METAL", "GLASS"]:
		for door_type in ["SWING", "SLIDE"]:
			if not bool(shell.call("configure_dimensions", 12.0, 10.0, "SQUARED", room_plan, 2, 0, design, door_type)):
				_fail("BUILDING_DOORS_SMOKE_TEST: Shell rejected %s / %s." % [design, door_type])
				return false
			await process_frame
			var doors := shell.get_node_or_null("GeneratedDoors") as Node3D
			if doors == null or doors.get_child_count() < 4:
				_fail("BUILDING_DOORS_SMOKE_TEST: Generated room/exterior openings need door assemblies.")
				return false

			for node in doors.get_children():
				var door := node as Node3D
				if door == null or str(door.get_meta("door_design", "")) != design or str(door.get_meta("door_type", "")) != door_type:
					_fail("BUILDING_DOORS_SMOKE_TEST: Every opening must receive the selected finish and motion type.")
					return false
				for _rig_ready_step in range(4):
					if bool(door.call("is_door_rig_ready")):
						break
					await physics_frame
				if not bool(door.call("is_door_rig_ready")):
					_fail("BUILDING_DOORS_SMOKE_TEST: Imported double-leaf rig must finish its first-physics-frame alignment before interaction.")
					return false
				var opening_floor_y := float(door.get_meta("door_floor_elevation_metres", -999.0))
				if absf(door.position.y - opening_floor_y) > 0.01:
					_fail("BUILDING_DOORS_SMOKE_TEST: Door assembly must align its imported frame bottom to the doorway floor.")
					return false

				var model := door.get_node_or_null("DoorModel") as Node3D
				var left := door.get_node_or_null("LeftLeaf") as AnimatableBody3D
				var right := door.get_node_or_null("RightLeaf") as AnimatableBody3D
				var outside := door.get_node_or_null("OutsideInteractionTarget") as Area3D
				var inside := door.get_node_or_null("InsideInteractionTarget") as Area3D
				if model == null or left == null or right == null or not left.sync_to_physics or not right.sync_to_physics:
					_fail("BUILDING_DOORS_SMOKE_TEST: The single complete GLB and two physics-synchronised leaf owners are required.")
					return false
				if model.get_parent() != door:
					_fail("BUILDING_DOORS_SMOKE_TEST: The complete double-leaf GLB must be instanced exactly once.")
					return false
				if str(model.get_meta("source_asset", "")) != "res://Accessories/Doorss.glb" or str(door.get_meta("door_geometry_source", "")) != "res://Accessories/Doorss.glb":
					_fail("BUILDING_DOORS_SMOKE_TEST: Building doors must load the current Accessories/Doorss.glb asset.")
					return false
				if outside == null or inside == null or int(outside.collision_layer) != 8 or int(inside.collision_layer) != 8 or str(outside.get_meta("interaction_type", "")) != "building_door" or str(inside.get_meta("interaction_type", "")) != "building_door":
					_fail("BUILDING_DOORS_SMOKE_TEST: Doors need inside and outside interaction targets.")
					return false

				var left_hinge := left.get_node_or_null("LeftDoor_HingePivot") as Node3D
				var right_hinge := right.get_node_or_null("RightDoor_HingePivot") as Node3D
				if left_hinge == null or right_hinge == null or left_hinge.get_parent() != left or right_hinge.get_parent() != right:
					_fail("BUILDING_DOORS_SMOKE_TEST: Each physics owner must animate the matching imported GLB hinge pivot.")
					return false
				var left_front := left_hinge.get_node_or_null("LeftDoor_Wood_Geometry") as MeshInstance3D
				var left_back := left_hinge.get_node_or_null("Rear_LeftDoor_Wood_Geometry") as MeshInstance3D
				var right_front := right_hinge.get_node_or_null("RightDoor_Wood_Geometry") as MeshInstance3D
				var right_back := right_hinge.get_node_or_null("Rear_RightDoor_Wood_Geometry") as MeshInstance3D
				var right_lock_back := right_hinge.get_node_or_null("Rear_Lock_And_Keyhole_Geometry") as MeshInstance3D
				var surround := model.find_child("Surround_Frame_Geometry", true, false) as MeshInstance3D
				var frame_hardware := model.find_child("Frame_Hardware_Geometry", true, false) as MeshInstance3D
				var rear_frame_hardware := model.find_child("Rear_Frame_Hardware_Geometry", true, false) as MeshInstance3D
				if left_front == null or left_back == null or right_front == null or right_back == null or right_lock_back == null:
					_fail("BUILDING_DOORS_SMOKE_TEST: Both front and rear faces, including the rear lock, must follow their matching leaf.")
					return false
				if surround == null or frame_hardware == null or rear_frame_hardware == null or not model.is_ancestor_of(surround) or not model.is_ancestor_of(frame_hardware) or not model.is_ancestor_of(rear_frame_hardware) or left.is_ancestor_of(surround) or right.is_ancestor_of(surround) or left.is_ancestor_of(frame_hardware) or right.is_ancestor_of(frame_hardware) or left.is_ancestor_of(rear_frame_hardware) or right.is_ancestor_of(rear_frame_hardware):
					_fail("BUILDING_DOORS_SMOKE_TEST: The complete surround and front/rear frame hardware must remain stationary in the imported assembly.")
					return false

				var door_mesh_nodes := door.find_children("*", "MeshInstance3D", true, false)
				if door_mesh_nodes.size() < 21:
					_fail("BUILDING_DOORS_SMOKE_TEST: The detailed imported assembly must retain all of its source mesh components.")
					return false
				var expected_finish_texture := "res://Textures/Wood/1Albedo4.jpg"
				if design == "METAL":
					expected_finish_texture = "res://Textures/Metal/1Albedo.jpg"
				elif design == "GLASS":
					expected_finish_texture = "res://Textures/Glass/1Albedo.jpg"
				for mesh_node in door_mesh_nodes:
					var finish_mesh := mesh_node as MeshInstance3D
					var finish_material := finish_mesh.material_override as StandardMaterial3D if finish_mesh != null else null
					if finish_material == null or finish_material.albedo_texture == null or finish_material.albedo_texture.resource_path != expected_finish_texture:
						_fail("BUILDING_DOORS_SMOKE_TEST: %s door must texture every imported frame and leaf component using its configured finish (%s)." % [design, str(mesh_node.name)])
						return false
					if design == "GLASS" and finish_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
						_fail("BUILDING_DOORS_SMOKE_TEST: Glass doors must retain the translucent Glass PBR material.")
						return false

				var leaf_mesh := left_front.mesh as ArrayMesh
				if leaf_mesh == null or leaf_mesh.get_surface_count() == 0:
					_fail("BUILDING_DOORS_SMOKE_TEST: Imported front leaf must retain its mesh geometry.")
					return false
				var mesh_arrays: Array = leaf_mesh.surface_get_arrays(0)
				var uv_data: PackedVector2Array = mesh_arrays[Mesh.ARRAY_TEX_UV]
				if uv_data.is_empty():
					_fail("BUILDING_DOORS_SMOKE_TEST: The new GLB's authored UV0 coordinates must be preserved for PBR texturing.")
					return false

				var left_collision := left.get_node_or_null("LeafCollision") as CollisionShape3D
				var right_collision := right.get_node_or_null("LeafCollision") as CollisionShape3D
				var left_collision_box := left_collision.shape as BoxShape3D if left_collision != null else null
				var right_collision_box := right_collision.shape as BoxShape3D if right_collision != null else null
				if left_collision_box == null or right_collision_box == null or left_collision_box.size != Vector3(1.075, 2.78, 0.586) or right_collision_box.size != Vector3(1.075, 2.78, 0.586):
					_fail("BUILDING_DOORS_SMOKE_TEST: Each imported leaf needs a full-height collider matching the sculpted door geometry.")
					return false
				if left_hinge.position.length() > 0.02 or right_hinge.position.length() > 0.02:
					_fail("BUILDING_DOORS_SMOKE_TEST: Imported hinge pivots must sit at their physics body's rotation origin.")
					return false

				if str(door.call("get_interaction_action")) != "Open":
					_fail("BUILDING_DOORS_SMOKE_TEST: Closed doors must advertise Open.")
					return false
				var left_position := left.position
				var right_position := right.position
				var left_rotation := left.quaternion
				var right_rotation := right.quaternion
				var left_front_axis := left_front.global_transform.basis.x.normalized()
				var left_back_axis := left_back.global_transform.basis.x.normalized()
				var right_front_axis := right_front.global_transform.basis.x.normalized()
				var right_back_axis := right_back.global_transform.basis.x.normalized()
				var left_front_origin := left_front.global_transform.origin
				var left_back_origin := left_back.global_transform.origin
				var right_front_origin := right_front.global_transform.origin
				var right_back_origin := right_back.global_transform.origin
				var surround_frame_transform := surround.global_transform
				var frame_hardware_transform := frame_hardware.global_transform
				var rear_frame_hardware_transform := rear_frame_hardware.global_transform
				door.call("set_door_open", true, true, 1)
				for _open_step in range(120):
					if not bool(door.call("is_door_animating")):
						break
					await physics_frame
				if bool(door.call("is_door_animating")):
					_fail("BUILDING_DOORS_SMOKE_TEST: Opening animation must complete for both door leaves.")
					return false
				if surround.global_transform.origin.distance_to(surround_frame_transform.origin) > 0.001 or frame_hardware.global_transform.origin.distance_to(frame_hardware_transform.origin) > 0.001 or rear_frame_hardware.global_transform.origin.distance_to(rear_frame_hardware_transform.origin) > 0.001:
					_fail("BUILDING_DOORS_SMOKE_TEST: Imported front and rear frame geometry must remain stationary while the leaves open.")
					return false
				if door_type == "SWING":
					if left_rotation.angle_to(left.quaternion) < 0.5 or right_rotation.angle_to(right.quaternion) < 0.5:
						_fail("BUILDING_DOORS_SMOKE_TEST: Both authentic hinge pivots must swing on the physics tick.")
						return false
					if left_front_axis.dot(left_front.global_transform.basis.x.normalized()) > 0.9 or left_back_axis.dot(left_back.global_transform.basis.x.normalized()) > 0.9 or right_front_axis.dot(right_front.global_transform.basis.x.normalized()) > 0.9 or right_back_axis.dot(right_back.global_transform.basis.x.normalized()) > 0.9:
						_fail("BUILDING_DOORS_SMOKE_TEST: Both faces of both leaves must rotate together with their imported hinges.")
						return false
				else:
					if left.position.x >= left_position.x - 0.75 or right.position.x <= right_position.x + 0.75:
						_fail("BUILDING_DOORS_SMOKE_TEST: Slide mode must move both leaves through their full opening travel.")
						return false
						return false
					if left_front.global_transform.origin.distance_to(left_front_origin) < 0.25 or left_back.global_transform.origin.distance_to(left_back_origin) < 0.25 or right_front.global_transform.origin.distance_to(right_front_origin) < 0.25 or right_back.global_transform.origin.distance_to(right_back_origin) < 0.25:
						_fail("BUILDING_DOORS_SMOKE_TEST: Front and rear geometry must follow each sliding leaf.")
						return false

				door.call("set_door_open", false, true)
				for _close_step in range(120):
					if not bool(door.call("is_door_animating")):
						break
					await physics_frame
				if bool(door.call("is_door_animating")):
					_fail("BUILDING_DOORS_SMOKE_TEST: Closing animation must complete for both door leaves.")
					return false
				if left.position.distance_to(left_position) > 0.01 or right.position.distance_to(right_position) > 0.01 or left.quaternion.angle_to(left_rotation) > 0.02 or right.quaternion.angle_to(right_rotation) > 0.02:
					_fail("BUILDING_DOORS_SMOKE_TEST: Closing pose mismatch. left_before=%s left_after=%s right_before=%s right_after=%s left_rotation_delta=%s right_rotation_delta=%s animation_running=%s." % [str(left_position), str(left.position), str(right_position), str(right.position), str(left.quaternion.angle_to(left_rotation)), str(right.quaternion.angle_to(right_rotation)), str(door.call("is_door_animating"))])
					return false
				if not bool(door.call("toggle_door", Vector3(0, 0, 1), false)) or str(door.call("get_interaction_action")) != "Close":
					_fail("BUILDING_DOORS_SMOKE_TEST: Opening must change the contextual action label to Close.")
					return false
				if not bool(door.call("toggle_door", Vector3(0, 0, -1), false)) or str(door.call("get_interaction_action")) != "Open":
					_fail("BUILDING_DOORS_SMOKE_TEST: Closing must restore the contextual action label to Open.")
					return false
				door.call("set_door_enabled", false)
				if str(door.call("get_interaction_action")) != "":
					_fail("BUILDING_DOORS_SMOKE_TEST: Disabled doors must hide their contextual action.")
					return false
				door.call("set_door_enabled", true)

	root.remove_child(shell)
	shell.free()
	await process_frame
	print("BUILDING_DOORS_SMOKE_TEST: PASS (single double-leaf GLB, both faces, three finish textures, swing/slide, physics and interactions)")
	return true
func _fail(message: String) -> void:
	push_error("CONSTRUCTION_WORKSITE_SMOKE_TEST: FAIL - " + message)
	quit(1)