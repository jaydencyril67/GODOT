extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")


func _initialize() -> void:
	call_deferred("_run_building_worksite_test")


func _run_building_worksite_test() -> void:
	print("BUILDING_WORKSITE_SMOKE_TEST: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	var original_player := factory.find_child("PlayerCharacter", true, false)
	var original_building := factory.find_child("TestBuilding01", true, false)
	var original_elevator := factory.find_child("TestFactoryElevatorSystem", true, false)
	var navigation_button := factory.find_child("TestFactoryBuildingWorksiteButton", true, false) as Button
	if navigation_button == null or not bool(navigation_button.get_meta("opens_building_worksite", false)):
		_fail("The Test Factory is missing its Building Worksite navigation button.")
		return
	if original_building == null or original_elevator == null or original_player == null:
		_fail("The original Test Factory building, elevator and player must be present.")
		return
	if int(factory.get_meta("building_floor_count", -1)) != 10 or int(factory.get_meta("rooms_per_floor", -1)) != 12:
		_fail("The default Test Factory must begin with ten floors and twelve rooms per floor.")
		return

	var invalid_engine := BuildingEngineScript.new()
	var invalid_low: Dictionary = invalid_engine.apply_configuration(factory, {"floor_count": 0})
	var invalid_high: Dictionary = invalid_engine.apply_configuration(factory, {"floor_count": 31})
	var invalid_rooms_low: Dictionary = invalid_engine.apply_configuration(factory, {"rooms_per_floor": 1})
	var invalid_rooms_high: Dictionary = invalid_engine.apply_configuration(factory, {"rooms_per_floor": 13})
	if bool(invalid_low.get("ok", true)) or bool(invalid_high.get("ok", true)):
		_fail("The Building Engine must reject floor counts outside the 1–30 range.")
		return
	if bool(invalid_rooms_low.get("ok", true)) or bool(invalid_rooms_high.get("ok", true)):
		_fail("The Building Engine must reject room counts outside the 2–12 range.")
		return
	if int(factory.get_meta("building_floor_count", -1)) != 10 or int(factory.get_meta("rooms_per_floor", -1)) != 12:
		_fail("Invalid Building Engine inputs must not modify either Test Factory setting.")
		return

	navigation_button.pressed.emit()
	await process_frame

	var worksite := factory.find_child("BuildingWorksite", true, false) as CanvasLayer
	if worksite == null or not bool(worksite.get_meta("opened_from_test_factory", false)):
		_fail("The Building Worksite did not open as an overlay from the Test Factory.")
		return
	if worksite.layer <= 30:
		_fail("The Building Worksite must render above the existing Test Factory controls.")
		return
	var floor_button := worksite.find_child("BuildingFloorCountButton", true, false) as Button
	var rooms_button := worksite.find_child("BuildingRoomsPerFloorButton", true, false) as Button
	var create_button := worksite.find_child("CreateBuildingButton", true, false) as Button
	var back_button := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	var top_bar := worksite.find_child("BuildingWorksiteTopBar", true, false) as GridContainer
	var floor_row := worksite.find_child("BuildingFloorCountRow", true, false) as HBoxContainer
	var rooms_row := worksite.find_child("BuildingRoomsPerFloorRow", true, false) as HBoxContainer
	if floor_button == null or rooms_button == null or create_button == null or back_button == null or top_bar == null or floor_row == null or rooms_row == null:
		_fail("The Worksite must expose its research-style header and both compact configuration components.")
		return
	if (top_bar.columns != 1 and top_bar.columns != 3) or floor_row.get_child_count() != 2 or rooms_row.get_child_count() != 2:
		_fail("The Worksite header must remain responsive and both settings must use the same compact two-control row.")
		return
	if floor_button.text != "10 FLOORS" or rooms_button.text != "12 ROOMS":
		_fail("The Worksite must display the Test Factory's current floor and room counts on entry.")
		return
	if worksite.find_child("BuildingConfigurationTitle", true, false) != null or worksite.find_child("BuildingFloorCountHint", true, false) != null:
		_fail("The Worksite must not show a duplicate section heading or explanatory paragraph.") 
		return
	if create_button.get_index() <= back_button.get_index() or not bool(create_button.get_meta("creates_test_factory_preview", false)):
		_fail("Create Building must be placed at the right side of the header and target the live preview.")
		return
	if bool(worksite.get_meta("building_worksite_empty_state", true)) or not bool(worksite.get_meta("configuration_controls_added", false)):
		_fail("The Building Worksite must now contain its first Building Engine setting.")
		return

	floor_button.pressed.emit()
	await process_frame
	var modal := factory.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if modal == null:
		modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if modal == null or not modal.visible:
		_fail("Selecting Number of Floors must display the reusable alert modal.")
		return
	var scroll_panel := modal.find_child("BuildingFloorCountScrollPanel", true, false) as ScrollContainer
	var scroll_viewport := modal.find_child("BuildingFloorCountScrollViewport", true, false) as Control
	var option_grid := modal.find_child("BuildingFloorCountGrid", true, false) as GridContainer
	if scroll_panel == null or scroll_viewport == null or option_grid == null or option_grid.get_child_count() != 30:
		_fail("The reusable alert must contain a custom scroll panel with all 30 floor choices.")
		return
	if scroll_panel.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO or scroll_panel.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_fail("The custom floor panel must scroll vertically without horizontal overflow.")
		return
	await process_frame
	var vertical_scrollbar := scroll_panel.get_v_scroll_bar()
	if scroll_panel.size.y >= option_grid.size.y or vertical_scrollbar.max_value <= vertical_scrollbar.page:
		_fail("The floor selector must have a bounded viewport with real vertical overflow and scrolling.")
		return
	if option_grid.columns != 5:
		_fail("The floor choices must use the compact five-column selection grid.")
		return
	var first_option := option_grid.get_child(0) as Button
	var last_option := option_grid.get_child(29) as Button
	if first_option == null or last_option == null or int(first_option.get_meta("floor_value", -1)) != 1 or int(last_option.get_meta("floor_value", -1)) != 30:
		_fail("The custom floor grid must cover the inclusive range 1 through 30.")
		return
	var selected_option := option_grid.get_child(16) as Button
	if selected_option == null or selected_option.text != "17":
		_fail("The seventeenth custom floor option is missing.")
		return
	selected_option.pressed.emit()
	await process_frame
	modal.call("_confirm")
	await process_frame
	if floor_button.text != "17 FLOORS" or int(worksite.get_meta("selected_floor_count", -1)) != 17:
		_fail("Applying a custom scroll-panel choice must update the Worksite's chosen floor count.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying a floor choice should prepare the configuration without prematurely creating the building.")
		return

	rooms_button.pressed.emit()
	await process_frame
	var rooms_panel := modal.find_child("BuildingRoomsPerFloorScrollPanel", true, false) as ScrollContainer
	var rooms_grid := modal.find_child("BuildingRoomsPerFloorGrid", true, false) as GridContainer
	if rooms_panel == null or rooms_grid == null or rooms_grid.get_child_count() != 11:
		_fail("Rooms per Floor must open its own custom scroll panel with eleven supported choices.")
		return
	if rooms_panel.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO or rooms_panel.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED or rooms_grid.columns != 4:
		_fail("Rooms per Floor must use the compact four-column, vertical-only custom scroll layout.")
		return
	var first_room_option := rooms_grid.get_child(0) as Button
	var last_room_option := rooms_grid.get_child(10) as Button
	if first_room_option == null or last_room_option == null or int(first_room_option.get_meta("rooms_value", -1)) != 2 or int(last_room_option.get_meta("rooms_value", -1)) != 12:
		_fail("Rooms per Floor must cover the inclusive range from two to twelve rooms.")
		return
	var selected_room_option := rooms_grid.get_child(6) as Button
	if selected_room_option == null or selected_room_option.text != "8":
		_fail("The eighth room-count option is missing.")
		return
	selected_room_option.pressed.emit()
	await process_frame
	modal.call("_confirm")
	await process_frame
	if rooms_button.text != "8 ROOMS" or int(worksite.get_meta("selected_rooms_per_floor", -1)) != 8:
		_fail("Applying Rooms per Floor must update the selected configuration without rebuilding early.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying a room-count choice must keep the Worksite open until Create Building is pressed.")
		return

	create_button.pressed.emit()
	await process_frame
	await process_frame
	if factory.find_child("BuildingWorksite", true, false) != null or bool(factory.get_meta("building_worksite_open", true)):
		_fail("Create Building must close the Worksite after a successful live preview update.")
		return
	if not is_instance_valid(original_player) or factory.find_child("PlayerCharacter", true, false) != original_player:
		_fail("Changing floors must preserve the existing player and movement controls.")
		return

	var rebuilt_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var rebuilt_elevator := factory.find_child("TestFactoryElevatorSystem", true, false) as Node3D
	if not is_instance_valid(rebuilt_building) or rebuilt_building == original_building:
		_fail("The selected configuration must regenerate the existing Test Factory building.")
		return
	if is_instance_valid(original_building) or is_instance_valid(original_elevator):
		_fail("The replaced building and its old elevator must be removed cleanly.")
		return
	if int(rebuilt_building.get_meta("floor_count", -1)) != 17 or int(factory.get_meta("building_floor_count", -1)) != 17:
		_fail("The rebuilt Test Factory must contain exactly 17 floors.")
		return
	if int(rebuilt_building.get_meta("rooms_per_floor", -1)) != 8 or int(factory.get_meta("rooms_per_floor", -1)) != 8:
		_fail("The rebuilt Test Factory must contain exactly eight rooms per floor.")
		return
	if int(rebuilt_building.get_meta("first_floor_room_count", -1)) != 8 or int(rebuilt_building.get_meta("total_room_shells", -1)) != 136 or int(rebuilt_building.get_meta("room_door_count", -1)) != 136:
		_fail("The Building Engine must rebuild all 136 rooms and room doors across 17 floors.")
		return
	var rebuilt_room_doors := rebuilt_building.find_child("AllRoomDoorsMultiMesh", true, false) as MultiMeshInstance3D
	if rebuilt_room_doors == null or rebuilt_room_doors.multimesh == null or rebuilt_room_doors.multimesh.instance_count != 272:
		_fail("The live room-count update must rebuild 272 door leaves for the 136 generated rooms.")
		return
	var room_catalogue: Array = rebuilt_building.get_meta("room_identity_catalogue", [])
	if room_catalogue.size() != 136 or int(rebuilt_building.get_meta("room_identity_catalogue_count", -1)) != 136:
		_fail("Every generated room must receive a unique functional identity after rebuilding.")
		return
	if not is_equal_approx(float(rebuilt_building.get_meta("total_height_metres", 0.0)), 17.0 * 3.6):
		_fail("Building height must be recalculated from the selected floor count.")
		return
	if rebuilt_elevator == null or int(rebuilt_elevator.get_meta("floor_count", -1)) != 17:
		_fail("Both Test Factory elevators must be rebuilt to serve the selected 17 floors.")
		return
	if int(rebuilt_elevator.get_meta("landing_count", -1)) != 34 or int(rebuilt_elevator.get_meta("floor_selector_button_count", -1)) != 34:
		_fail("The paired elevator landings and destination buttons must follow the new floor count.")
		return

	for required_node in [
		"TestBuildingMesh",
		"TestBuildingInteriorFloors",
		"TestBuildingInteriorWalls",
		"TestBuildingInteriorCeilings",
		"TestBuildingStairRailings",
		"TestBuildingGlazing",
		"AllRoomDoorsMultiMesh",
		"TestBuildingCollision"
	]:
		if rebuilt_building.find_child(required_node, true, false) == null:
			_fail("The existing Test Factory component is missing after the floor-count rebuild: " + required_node)
			return
	if rebuilt_elevator.find_child("ElevatorDestinationPanel3D", true, false) == null:
		_fail("The paired elevator destination panels must remain in the Test Factory.")
		return
	if str(rebuilt_building.get_meta("finish_detail_stage", "")) != "5.6" or not bool(rebuilt_building.get_meta("stage_5_5_preserved", false)):
		_fail("The existing Test Factory finish stages must remain unchanged.")
		return
	var room_identity: Dictionary = factory.call("_get_room_identity_profile", 16, -1.6, -17.85)
	if str(room_identity.get("floor_name", "")) != "Level 17 — Additional Floor" or str(room_identity.get("room_id", "")) != "L17-R01":
		_fail("Additional floors must assign stable, unique room IDs using their configured room positions.")
		return
	var repeated_ground_profile: Dictionary = factory.call("_get_room_identity_profile", 10, 1.6, 17.85)
	if int(repeated_ground_profile.get("room_number", -1)) != 8 or str(repeated_ground_profile.get("room_purpose", "")) != "Access Office":
		_fail("Repeated higher floors must safely use the configured eight-room departmental catalogue.")
		return

	factory.queue_free()
	await process_frame
	await physics_frame
	await process_frame
	print("BUILDING_WORKSITE_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("BUILDING_WORKSITE_SMOKE_TEST: FAIL: " + message)
	quit(1)
