extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const CircularBuildingWarpScript = preload("res://scripts/world/circular_building_warp.gd")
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
	if not _validate_facade_clearance(factory, "Square"):
		return

	var circle_rebuilt := bool(factory.call("apply_building_configuration", {"building_shape": "Circle"}))
	if not circle_rebuilt:
		_fail("The Test Factory could not rebuild the same configuration as a circular building.")
		return
	await process_frame
	if not _validate_facade_clearance(factory, "Circle"):
		return

	print("TEST_FACTORY_FACADE_ALIGNMENT: PASS")
	quit(0)


func _validate_facade_clearance(factory: Node3D, expected_shape: String) -> bool:
	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	var visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	if building == null or visual == null or visual.mesh == null:
		return _fail("The %s building and combined facade mesh must be present." % expected_shape)
	if visual.mesh.get_surface_count() != 3:
		return _fail("The %s facade must retain its three-surface combined mesh." % expected_shape)
	if str(building.get_meta("building_shape", "")) != expected_shape:
		return _fail("The rebuilt facade did not report the expected %s shape." % expected_shape)

	var footprint: Vector2 = factory.get("building_size")
	var front_piers: Array = building.get_meta("long_facade_pier_x_positions", [])
	var rear_piers: Array = building.get_meta("rear_long_facade_pier_x_positions", [])
	var short_piers: Array = building.get_meta("short_facade_pier_z_positions", [])
	var front_openings: Array = building.get_meta("front_long_facade_opening_records", [])
	var rear_openings: Array = building.get_meta("rear_long_facade_opening_records", [])
	var short_windows: Array = building.get_meta("short_facade_window_centers_z", [])
	var short_window_width := float(building.get_meta("short_facade_window_width_metres", 0.0))
	if front_openings.is_empty() or rear_openings.is_empty() or short_windows.is_empty():
		return _fail("The %s facade is missing one or more opening profiles." % expected_shape)
	if int(building.get_meta("vertical_pier_count", -1)) != front_piers.size() + rear_piers.size() + short_piers.size() * 2:
		return _fail("The %s facade pier count does not match its actual safe placements." % expected_shape)

	var front_z := footprint.y * 0.5 + 0.26
	var rear_z := -footprint.y * 0.5 - 0.26
	for pier_value in front_piers:
		if not _pier_clears_openings(expected_shape, footprint, 0, front_z, float(pier_value), LONG_PIER_WIDTH, front_openings):
			return _fail("A %s front facade pier intersects a window, balcony door or entrance opening." % expected_shape)
	for pier_value in rear_piers:
		if not _pier_clears_openings(expected_shape, footprint, 0, rear_z, float(pier_value), LONG_PIER_WIDTH, rear_openings):
			return _fail("A %s rear facade pier intersects a window or balcony door opening." % expected_shape)

	var short_openings: Array[Dictionary] = []
	for center_value in short_windows:
		short_openings.append({"center": float(center_value), "width": short_window_width})
	for fixed_x in [footprint.x * 0.5 + 0.26, -footprint.x * 0.5 - 0.26]:
		for pier_value in short_piers:
			if not _pier_clears_openings(expected_shape, footprint, 1, fixed_x, float(pier_value), SHORT_PIER_WIDTH, short_openings):
				return _fail("A %s short facade pier intersects a window opening." % expected_shape)

	print("FACADE_CLEARANCE_%s front=%d rear=%d short_per_side=%d" % [
		expected_shape.to_upper(), front_piers.size(), rear_piers.size(), short_piers.size()
	])
	return true


func _pier_clears_openings(
	shape: String,
	footprint: Vector2,
	axis: int,
	fixed_position: float,
	pier_center: float,
	pier_width: float,
	openings: Array
) -> bool:
	var pier_point := Vector3(pier_center, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, pier_center)
	var pier_left := Vector3(pier_center - pier_width * 0.5, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, pier_center - pier_width * 0.5)
	var pier_right := Vector3(pier_center + pier_width * 0.5, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, pier_center + pier_width * 0.5)
	var mapped_pier_center := _map_point(pier_point, shape, footprint)
	var mapped_pier_half_width := 0.5 * (
		_map_point(pier_left, shape, footprint).distance_to(mapped_pier_center)
		+ _map_point(pier_right, shape, footprint).distance_to(mapped_pier_center)
	)
	for opening_variant in openings:
		if not opening_variant is Dictionary:
			continue
		var opening: Dictionary = opening_variant
		var center := float(opening.get("center", 0.0))
		var width := float(opening.get("width", 0.0))
		var opening_point := Vector3(center, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, center)
		var opening_left := Vector3(center - width * 0.5, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, center - width * 0.5)
		var opening_right := Vector3(center + width * 0.5, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, center + width * 0.5)
		var mapped_center := _map_point(opening_point, shape, footprint)
		var mapped_half_width := 0.5 * (
			_map_point(opening_left, shape, footprint).distance_to(mapped_center)
			+ _map_point(opening_right, shape, footprint).distance_to(mapped_center)
		)
		if mapped_pier_center.distance_to(mapped_center) <= mapped_pier_half_width + mapped_half_width + 0.10:
			return false
	return true


func _map_point(point: Vector3, shape: String, footprint: Vector2) -> Vector3:
	return CircularBuildingWarpScript.map_point(point, footprint) if shape == "Circle" else point


func _fail(message: String) -> bool:
	push_error("[TestFactoryFacadeAlignment] " + message)
	print("TEST_FACTORY_FACADE_ALIGNMENT: FAIL")
	quit(1)
	return false
