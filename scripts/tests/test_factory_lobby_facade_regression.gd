extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")


func _initialize() -> void:
	call_deferred("_run_lobby_facade_regression")


func _run_lobby_facade_regression() -> void:
	print("TEST_FACTORY_LOBBY_FACADE_REGRESSION: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	var engine := BuildingEngineScript.new()
	var result: Dictionary = engine.apply_configuration(factory, {
		"building_shape": "Square",
		"floor_count": 10,
		"rooms_per_floor": 4,
		"building_width_metres": 18,
		"building_depth_metres": 16,
		"stairs_enabled": true,
		"staircase_count": 1,
		"elevators_enabled": true,
		"elevator_count": 2,
		"corridor_layout": "Straight",
		"building_body_type": "Conventional Body",
		"balcony_enabled": false
	})
	await process_frame

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	if building == null:
		_fail("The 18 x 16 m four-room configuration did not produce a building: " + str(result))
		return

	var footprint: Vector2 = building.get_meta("footprint_metres", Vector2.ZERO)
	var room_doors: Array = factory.get("room_door_data")
	var window_records: Array = factory.get("window_data")
	var window_owners: Dictionary = {}
	for window_record in window_records:
		var room_id := str(window_record.get("adjacent_room_id", ""))
		if not room_id.is_empty():
			window_owners[room_id] = int(window_owners.get(room_id, 0)) + 1

	var every_room_has_a_window := room_doors.size() == 40 and window_owners.size() == 40
	for room_record in room_doors:
		var room_id := str(room_record.get("room_id", ""))
		if room_id.is_empty() or int(window_owners.get(room_id, 0)) < 1:
			every_room_has_a_window = false
			break

	var width_adjustment_reported := false
	for adjustment in result.get("automatic_adjustments", []):
		if str(adjustment).contains("Building width automatically adjusted"):
			width_adjustment_reported = true
			break

	if (
		not bool(result.get("ok", false))
		or not footprint.is_equal_approx(Vector2(20.0, 16.0))
		or int(factory.get("floor_count")) != 10
		or int(factory.get("rooms_per_floor")) != 4
		or room_doors.size() != 40
		or int(building.get_meta("window_room_owner_count", -1)) != 40
		or not bool(building.get_meta("window_room_coverage_complete", false))
		or not every_room_has_a_window
		or not width_adjustment_reported
	):
		_fail(
			"The 18 x 16 m request must auto-fit to 20 x 16 m, retain four rooms per floor, and generate at least one correctly owned facade window for all 40 rooms. Result: "
			+ str({
				"configuration": result.get("configuration", {}),
				"automatic_adjustments": result.get("automatic_adjustments", []),
				"footprint": footprint,
				"door_records": room_doors.size(),
				"window_records": window_records.size(),
				"window_owner_count": building.get_meta("window_room_owner_count", -1),
				"coverage_complete": building.get_meta("window_room_coverage_complete", false),
				"window_owners": window_owners.size()
			})
		)
		return

	factory.queue_free()
	await process_frame
	print("TEST_FACTORY_LOBBY_FACADE_REGRESSION: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("TEST_FACTORY_LOBBY_FACADE_REGRESSION: FAIL: " + message)
	quit(1)
