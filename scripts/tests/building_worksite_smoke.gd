extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")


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

	var original_building := factory.find_child("TestBuilding01", true, false)
	var original_elevator := factory.find_child("TestFactoryElevatorSystem", true, false)
	var navigation_button := factory.find_child("TestFactoryBuildingWorksiteButton", true, false) as Button
	if navigation_button == null or not bool(navigation_button.get_meta("opens_building_worksite", false)):
		_fail("The Test Factory is missing its Building Worksite navigation button.")
		return
	if original_building == null or original_elevator == null:
		_fail("The existing Test Factory building and elevator must be present before opening the worksite.")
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
	var workspace := worksite.find_child("BuildingWorksiteWorkspace", true, false) as Control
	if workspace == null or workspace.get_child_count() != 0:
		_fail("The first Building Worksite step must remain empty, with no configuration controls added yet.")
		return
	if not bool(worksite.get_meta("building_worksite_empty_state", false)) or bool(worksite.get_meta("configuration_controls_added", true)):
		_fail("The Building Worksite empty-state metadata is inconsistent.")
		return
	var back_button := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	if back_button == null:
		_fail("The Building Worksite is missing its Research-style Back navigation.")
		return

	back_button.pressed.emit()
	await process_frame
	if factory.find_child("BuildingWorksite", true, false) != null or bool(factory.get_meta("building_worksite_open", true)):
		_fail("Returning from the Building Worksite did not close the overlay cleanly.")
		return
	if not is_instance_valid(original_building) or not is_instance_valid(original_elevator):
		_fail("The original Test Factory building or elevator was lost while opening the worksite.")
		return
	if factory.find_child("TestBuilding01", true, false) != original_building or factory.find_child("TestFactoryElevatorSystem", true, false) != original_elevator:
		_fail("Returning from the Building Worksite did not preserve the existing Test Factory scene instances.")
		return

	print("BUILDING_WORKSITE_SMOKE_TEST: PASS")
	factory.queue_free()
	quit()


func _fail(message: String) -> void:
	push_error("BUILDING_WORKSITE_SMOKE_TEST: FAIL: " + message)
	quit(1)
