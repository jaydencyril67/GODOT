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
	if int(factory.get_meta("building_floor_count", -1)) != 10:
		_fail("The default Test Factory must remain a ten-floor building before configuration.")
		return

	var invalid_engine := BuildingEngineScript.new()
	var invalid_low: Dictionary = invalid_engine.apply_configuration(factory, {"floor_count": 0})
	var invalid_high: Dictionary = invalid_engine.apply_configuration(factory, {"floor_count": 101})
	if bool(invalid_low.get("ok", true)) or bool(invalid_high.get("ok", true)):
		_fail("The Building Engine must reject floor counts outside the 1–100 range.")
		return
	if int(factory.get_meta("building_floor_count", -1)) != 10:
		_fail("Invalid Building Engine inputs must not modify the Test Factory.")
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
	var create_button := worksite.find_child("CreateBuildingButton", true, false) as Button
	var back_button := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	if floor_button == null or create_button == null or back_button == null:
		_fail("The Worksite must expose the floor selector, Create Building and Back controls.")
		return
	if floor_button.text != "10 FLOORS":
		_fail("The floor selector must start from the existing ten-floor Test Factory setting.")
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
	var option_button := modal.find_child("BuildingFloorCountOptionButton", true, false) as OptionButton
	if option_button == null or option_button.item_count != 100:
		_fail("The alert modal must provide all 100 floor-count choices.")
		return
	if option_button.get_item_id(0) != 1 or option_button.get_item_id(99) != 100:
		_fail("Floor choices must cover the inclusive range 1 through 100.")
		return

	option_button.select(16)
	option_button.item_selected.emit(16)
	await process_frame
	modal.call("_confirm")
	await process_frame
	if floor_button.text != "17 FLOORS" or int(worksite.get_meta("selected_floor_count", -1)) != 17:
		_fail("Applying the modal selection must update the Worksite's chosen floor count.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying a floor choice should prepare the configuration without prematurely creating the building.")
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
	var room_identity: Dictionary = factory.call("_get_room_identity_profile", 16, -1.6, -19.8)
	if str(room_identity.get("floor_name", "")) != "Level 17 — Additional Floor":
		_fail("Additional floors must receive valid room identity data without exceeding the original ten floor profiles.")
		return
	var repeated_ground_profile: Dictionary = factory.call("_get_room_identity_profile", 10, 1.6, 19.8)
	if str(repeated_ground_profile.get("room_purpose", "")) != "Additional Department Office 12":
		_fail("The repeated room profile must safely provide a twelfth room label on higher floors.")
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
