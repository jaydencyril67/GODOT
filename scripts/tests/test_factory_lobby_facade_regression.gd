extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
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
		"floor_count": 10,
		"rooms_per_floor": 4,
		"building_width_metres": 18,
		"building_depth_metres": 16,
		"stairs_enabled": true,
		"staircase_count": 1,
		"elevators_enabled": true,
		"elevator_count": 2,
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

	# Every room, including the main lobby, must own an independent facade
	# window. The lobby entrance remains an access door, not a window substitute.
	var lobby_identity: Dictionary = factory.call("_get_room_identity_profile", 0, 1.6, 0.0)
	var lobby_room_id := str(lobby_identity.get("room_id", ""))
	var room_exterior_openings: Dictionary = building.get_meta("room_exterior_opening_counts", {})
	var rooms_without_windows: Array[String] = []
	var every_room_has_an_exterior_opening := room_doors.size() == 40 and room_exterior_openings.size() == 40
	for room_record in room_doors:
		var room_id := str(room_record.get("room_id", ""))
		if room_id.is_empty() or int(room_exterior_openings.get(room_id, 0)) < 1:
			every_room_has_an_exterior_opening = false
		if room_id.is_empty() or int(window_owners.get(room_id, 0)) < 1:
			rooms_without_windows.append(room_id)
	var every_room_has_a_window := rooms_without_windows.is_empty()
	var lobby_entrance_exists := building.find_child("EntranceDoorSystem", true, false) != null
	var lobby_has_a_window := not lobby_room_id.is_empty() and int(window_owners.get(lobby_room_id, 0)) >= 1

	var lobby_layout: Array = factory.call("_get_room_layout_for_floor", 0, true)
	var lobby_centres: Array = factory.call("_get_room_window_centers_for_floor", 0, true)
	var lobby_candidate_report: Array[Dictionary] = []
	var factory_building_size: Vector2 = factory.get("building_size")
	for candidate_value in lobby_centres:
		var candidate_center := float(candidate_value)
		lobby_candidate_report.append({
			"center": candidate_center,
			"opening_width": factory.call("_get_window_opening_width", 0, 0, candidate_center, "front"),
			"owned": factory.call("_is_window_opening_room_owned", 0, 0, "front", candidate_center),
			"owner": factory.call("_get_window_adjacent_room_id", 0, 0, factory_building_size.y * 0.5, candidate_center)
		})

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
		or not every_room_has_an_exterior_opening
		or not every_room_has_a_window
		or not lobby_has_a_window
		or not bool(building.get_meta("window_room_minimum_windows_per_room", 0) >= 1)
		or not lobby_entrance_exists
		or not width_adjustment_reported
	):
		_fail(
			"The 18 x 16 m request must auto-fit to 20 x 16 m, retain four rooms per floor, and give every room including the main lobby its own correctly owned facade window. Result: "
			+ str({
				"configuration": result.get("configuration", {}),
				"automatic_adjustments": result.get("automatic_adjustments", []),
				"footprint": footprint,
				"door_records": room_doors.size(),
				"window_records": window_records.size(),
				"window_owner_count": building.get_meta("window_room_owner_count", -1),
				"coverage_complete": building.get_meta("window_room_coverage_complete", false),
				"window_owners": window_owners.size(),
				"lobby_room_id": lobby_room_id,
				"lobby_has_a_window": lobby_has_a_window,
				"lobby_layout": lobby_layout,
				"lobby_window_centres": lobby_centres,
				"lobby_candidate_report": lobby_candidate_report,
				"front_entry_width": factory.call("_get_front_entry_door_width"),
				"planned_window_count": factory.call("_get_planned_window_opening_count"),
				"window_room_minimum_windows": building.get_meta("window_room_minimum_windows_per_room", -1),
				"window_room_missing_windows": building.get_meta("window_room_missing_windows", []),
				"rooms_without_windows": rooms_without_windows,
				"exterior_opening_owner_count": room_exterior_openings.size(),
				"lobby_entrance_exists": lobby_entrance_exists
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
