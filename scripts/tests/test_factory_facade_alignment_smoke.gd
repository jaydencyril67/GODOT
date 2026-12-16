extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
const LONG_PIER_WIDTH := 0.64
const SHORT_PIER_WIDTH := 0.64
const LONG_PIER_DEPTH := 0.58


func _initialize() -> void:
	call_deferred("_run_facade_alignment_test")


func _run_facade_alignment_test() -> void:
	print("TEST_FACTORY_FACADE_ALIGNMENT: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame
	if not _validate_facade_clearance(factory):
		return
	if not _validate_balcony_door_facade_contact(factory):
		return

	print("TEST_FACTORY_FACADE_ALIGNMENT: PASS")
	quit(0)


func _validate_facade_clearance(factory: Node3D) -> bool:
	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	var visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	if building == null or visual == null or visual.mesh == null:
		return _fail("The square building and combined facade mesh must be present.")
	if visual.mesh.get_surface_count() != 3:
		return _fail("The facade mesh must contain the continuous concrete shell, structural details and room-facing shell finish.")

	var footprint: Vector2 = factory.get("building_size")
	var front_piers: Array = building.get_meta("long_facade_pier_x_positions", [])
	var rear_piers: Array = building.get_meta("rear_long_facade_pier_x_positions", [])
	var short_piers: Array = building.get_meta("short_facade_pier_z_positions", [])
	var front_openings: Array = building.get_meta("front_long_facade_opening_records", [])
	var rear_openings: Array = building.get_meta("rear_long_facade_opening_records", [])
	var short_windows: Array = building.get_meta("short_facade_window_centers_z", [])
	var short_window_width := float(building.get_meta("short_facade_window_width_metres", 0.0))
	if front_openings.is_empty() or rear_openings.is_empty() or short_windows.is_empty():
		return _fail("The facade is missing one or more opening profiles.")
	if int(building.get_meta("vertical_pier_count", -1)) != front_piers.size() + rear_piers.size() + short_piers.size() * 2:
		return _fail("The facade pier count does not match its actual safe placements.")

	var front_z := footprint.y * 0.5 + 0.26
	var rear_z := -footprint.y * 0.5 - 0.26
	for pier_value in front_piers:
		if not _pier_clears_openings(footprint, 0, front_z, float(pier_value), LONG_PIER_WIDTH, front_openings):
			return _fail("A front facade pier intersects a window, balcony door or entrance opening.")
	for pier_value in rear_piers:
		if not _pier_clears_openings(footprint, 0, rear_z, float(pier_value), LONG_PIER_WIDTH, rear_openings):
			return _fail("A rear facade pier intersects a window or balcony door opening.")

	var short_openings: Array[Dictionary] = []
	for center_value in short_windows:
		short_openings.append({"center": float(center_value), "width": short_window_width})
	for fixed_x in [footprint.x * 0.5 + 0.26, -footprint.x * 0.5 - 0.26]:
		for pier_value in short_piers:
			if not _pier_clears_openings(footprint, 1, fixed_x, float(pier_value), SHORT_PIER_WIDTH, short_openings):
				return _fail("A short facade pier intersects a window opening.")

	print("FACADE_CLEARANCE_SQUARE front=%d rear=%d short_per_side=%d" % [
		front_piers.size(), rear_piers.size(), short_piers.size()
	])
	return true


func _validate_balcony_door_facade_contact(factory: Node3D) -> bool:
	const EXPECTED_CONVENTIONAL_DOOR_FACE_OFFSET_METRES := 0.156
	const EXPECTED_SKYSCRAPER_DOOR_FACE_OFFSET_METRES := 0.041
	var original_floor_count := int(factory.get("floor_count"))
	factory.set("floor_count", maxi(2, original_floor_count))
	factory.set("balcony_enabled", true)

	for body_type in ["Conventional Body", "Skyscraper Body"]:
		factory.set("building_body_type", body_type)
		var balcony_records: Array = factory.call("_create_balcony_layout")
		if balcony_records.is_empty():
			return _fail("%s did not generate raised-floor balcony door records." % body_type)
		factory.set("balcony_data", balcony_records)

		for balcony_index in range(balcony_records.size()):
			var record: Dictionary = balcony_records[balcony_index]
			var wall_z := float(record.get("fixed_wall_position", 0.0))
			var outward := signf(wall_z)
			var expected_face_offset := (
				EXPECTED_SKYSCRAPER_DOOR_FACE_OFFSET_METRES
				if body_type == "Skyscraper Body"
				else EXPECTED_CONVENTIONAL_DOOR_FACE_OFFSET_METRES
			)
			var expected_door_z := wall_z + outward * expected_face_offset
			var door_transform: Transform3D = factory.call(
				"_get_balcony_door_leaf_transform", balcony_index, 0, 0.0
			)
			var measured_face_offset := absf(door_transform.origin.z - wall_z)
			if is_zero_approx(outward) or absf(door_transform.origin.z - expected_door_z) > 0.0001:
				return _fail(
					"%s balcony door %d is misaligned: wall plane z=%.4f, actual door z=%.4f, expected offset=%.3f m, measured offset=%.3f m." % [
						body_type, balcony_index, wall_z, door_transform.origin.z,
						expected_face_offset, measured_face_offset
					]
				)

	factory.set("floor_count", original_floor_count)
	return true


func _surface_distance(_footprint: Vector2, _axis: int, _fixed_position: float, from_along: float, to_along: float) -> float:
	return absf(to_along - from_along)

func _pier_clears_openings(footprint: Vector2, axis: int, fixed_position: float, pier_center: float, pier_width: float, openings: Array) -> bool:
	var mapped_pier_half_width := maxf(
		_surface_distance(footprint, axis, fixed_position, pier_center, pier_center - pier_width * 0.5),
		_surface_distance(footprint, axis, fixed_position, pier_center, pier_center + pier_width * 0.5)
	)
	for opening_variant in openings:
		if not opening_variant is Dictionary:
			continue
		var opening: Dictionary = opening_variant
		var center := float(opening.get("center", 0.0))
		var half_width := float(opening.get("width", 0.0)) * 0.5
		var mapped_half_width := maxf(
			_surface_distance(footprint, axis, fixed_position, center, center - half_width),
			_surface_distance(footprint, axis, fixed_position, center, center + half_width)
		)
		var centreline_gap := _surface_distance(footprint, axis, fixed_position, pier_center, center)
		if centreline_gap <= mapped_pier_half_width + mapped_half_width + 0.14:
			return false
	return true

func _fail(message: String) -> bool:
	push_error("[TestFactoryFacadeAlignment] " + message)
	print("TEST_FACTORY_FACADE_ALIGNMENT: FAIL")
	quit(1)
	return false
