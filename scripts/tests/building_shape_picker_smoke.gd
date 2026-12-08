extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const BuildingShapeProfiles = preload("res://scripts/world/building_shape_profiles.gd")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")


func _initialize() -> void:
	call_deferred("_run_shape_picker_smoke")


func _run_shape_picker_smoke() -> void:
	print("BUILDING_SHAPE_PICKER_SMOKE_TEST: START")
	if BuildingShapeProfiles.SHAPES != ["Square", "Circle"]:
		_fail("The shared shape catalogue must contain exactly Square and Circle.")
		return

	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	var navigation_button := factory.find_child("TestFactoryBuildingWorksiteButton", true, false) as Button
	if navigation_button == null:
		_fail("The Test Factory is missing its Building Worksite navigation button.")
		return
	navigation_button.pressed.emit()
	await process_frame

	var worksite := factory.find_child("BuildingWorksite", true, false) as CanvasLayer
	if worksite == null:
		_fail("The Building Worksite did not open from the Test Factory.")
		return
	var shape_button := worksite.find_child("BuildingShapeButton", true, false) as Button
	if shape_button == null or shape_button.text != "BUILDING SHAPE\nSQUARE":
		_fail("The Building Worksite must start with Square selected.")
		return

	shape_button.pressed.emit()
	await process_frame
	var shape_grid := root.find_child("BuildingShapeGrid", true, false) as GridContainer
	if shape_grid == null or shape_grid.get_child_count() != 2:
		_fail("The shape picker must render exactly two choices.")
		return

	var square_option: Button
	var circle_option: Button
	for child in shape_grid.get_children():
		var option := child as Button
		if option == null:
			_fail("Every shape choice must use the Worksite's custom button component.")
			return
		match str(option.get_meta("building_shape_value", "")):
			"Square":
				square_option = option
			"Circle":
				circle_option = option
			_:
				_fail("No structural shapes other than Square and Circle are permitted.")
				return
	if square_option == null or circle_option == null:
		_fail("The picker must contain both Square and Circle.")
		return

	circle_option.pressed.emit()
	await process_frame
	_confirm_shape_selection()
	await process_frame
	if str(worksite.get_meta("selected_building_shape", "")) != "Circle" or shape_button.text != "BUILDING SHAPE\nCIRCLE":
		_fail("Selecting Circle must update the Worksite's selected shape and visible tile.")
		return

	shape_button.pressed.emit()
	await process_frame
	var reopened_grid := root.find_child("BuildingShapeGrid", true, false) as GridContainer
	if reopened_grid == null or reopened_grid.get_child_count() != 2:
		_fail("Reopening the shape picker must still show exactly two options.")
		return
	var restored_square_option: Button
	for child in reopened_grid.get_children():
		var option := child as Button
		if option != null and str(option.get_meta("building_shape_value", "")) == "Square":
			restored_square_option = option
			break
	if restored_square_option == null:
		_fail("The Square option must remain available after choosing Circle.")
		return
	restored_square_option.pressed.emit()
	await process_frame
	_confirm_shape_selection()
	await process_frame
	if str(worksite.get_meta("selected_building_shape", "")) != "Square" or shape_button.text != "BUILDING SHAPE\nSQUARE":
		_fail("Selecting Square must restore the original Worksite structure selection.")
		return

	var invalid_engine := BuildingEngineScript.new()
	var invalid_result: Dictionary = invalid_engine.apply_configuration(factory, {"building_shape": "Star"})
	if bool(invalid_result.get("ok", true)):
		_fail("The Building Engine must reject legacy or unsupported structural shapes.")
		return

	factory.queue_free()
	print("BUILDING_SHAPE_PICKER_SMOKE_TEST: PASS")
	quit(0)


func _confirm_shape_selection() -> void:
	var shape_modal := root.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(shape_modal):
		shape_modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if is_instance_valid(shape_modal) and shape_modal.has_method("_confirm"):
		shape_modal.call("_confirm")


func _fail(message: String) -> void:
	printerr("BUILDING_SHAPE_PICKER_SMOKE_TEST: FAIL: " + message)
	quit(1)
