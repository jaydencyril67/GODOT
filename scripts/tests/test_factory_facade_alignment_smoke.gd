extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")

const LONG_PIER_WIDTH := 0.64
const LONG_PIER_HEIGHT := 35.8
const LONG_PIER_CENTER_Y := 17.86
const LONG_PIER_FACADE_Z: Array[float] = [-16.26, 16.26]
const LONG_PIER_DEPTH := 0.58
const WINDOW_WIDTH := 3.2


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

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	var visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	if building == null or visual == null or visual.mesh == null:
		_fail("The Test Factory building and its combined facade mesh must be present.")
		return
	if visual.mesh.get_surface_count() != 3:
		_fail("The facade must retain its existing three-surface combined mesh.")
		return

	var front_piers: Array = building.get_meta("long_facade_pier_x_positions", [])
	var rear_piers: Array = building.get_meta("rear_long_facade_pier_x_positions", [])
	var front_windows: Array = building.get_meta("front_long_facade_window_centers_x", [])
	var rear_windows: Array = building.get_meta("long_facade_window_centers_x", [])
	var ground_front_windows: Array = building.get_meta("ground_front_window_centers_x", [])
	var ground_rear_windows: Array = building.get_meta("ground_rear_window_centers_x", [])
	var pier_width := float(building.get_meta("long_facade_pier_width_metres", 0.0))
	var window_width := float(building.get_meta("window_opening_width_metres", 0.0))
	var entrance_width := float(building.get_meta("front_entry_door_clear_width", 0.0))
	print("FACADE_ALIGNMENT_PROFILE front_piers=%s rear_piers=%s front_windows=%s rear_windows=%s ground_front=%s ground_rear=%s" % [
		str(front_piers), str(rear_piers), str(front_windows), str(rear_windows),
		str(ground_front_windows), str(ground_rear_windows)
	])
	if (
		front_piers.size() != 6 or rear_piers.size() != 6
		or front_windows.is_empty() or rear_windows.is_empty()
		or ground_front_windows.is_empty() or ground_rear_windows.is_empty()
		or pier_width <= 0.0 or window_width <= 0.0
	):
		_fail("Each long elevation must have six piers and complete room-window profiles.")
		return
	if int(building.get_meta("vertical_pier_count", -1)) != 24:
		_fail("All 24 structural piers must remain in the four-elevation facade.")
		return

	var required_window_clearance := (pier_width + window_width) * 0.5
	var required_entry_clearance := (pier_width + entrance_width) * 0.5
	for pier_x_value in front_piers:
		var pier_x := float(pier_x_value)
		if absf(pier_x) <= required_entry_clearance:
			_fail("A front-elevation pier intrudes into the ground-floor entrance opening.")
			return
		for window_x in front_windows + ground_front_windows:
			if absf(pier_x - float(window_x)) <= required_window_clearance:
				_fail("A front-elevation pier overlaps one of its room windows.")
				return
	for pier_x_value in rear_piers:
		var pier_x := float(pier_x_value)
		for window_x in rear_windows + ground_rear_windows:
			if absf(pier_x - float(window_x)) <= required_window_clearance:
				_fail("A rear-elevation pier overlaps one of its room windows.")
				return

	var arrays: Array = visual.mesh.surface_get_arrays(2)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		_fail("The combined graphite facade surface has no geometry.")
		return
	var vertex_lookup: Dictionary = {}
	for vertex in vertices:
		vertex_lookup[_quantize_vertex(vertex)] = true

	# Verify all twelve long-elevation piers in the actual combined mesh.
	for facade_z in LONG_PIER_FACADE_Z:
		var elevation_piers: Array = rear_piers if facade_z < 0.0 else front_piers
		for pier_x_value in elevation_piers:
			var pier_x := float(pier_x_value)
			for x_sign in [-1.0, 1.0]:
				for y_sign in [-1.0, 1.0]:
					for z_sign in [-1.0, 1.0]:
						var expected_corner := Vector3(
							pier_x + x_sign * LONG_PIER_WIDTH * 0.5,
							LONG_PIER_CENTER_Y + y_sign * LONG_PIER_HEIGHT * 0.5,
							facade_z + z_sign * LONG_PIER_DEPTH * 0.5
						)
						if not vertex_lookup.has(_quantize_vertex(expected_corner)):
							_fail("A long-elevation pier is missing an expected full-height mesh corner.")
							return

	print("TEST_FACTORY_FACADE_ALIGNMENT: PASS")
	quit(0)


func _quantize_vertex(vertex: Vector3) -> Vector3i:
	return Vector3i(roundi(vertex.x * 1000.0), roundi(vertex.y * 1000.0), roundi(vertex.z * 1000.0))


func _fail(message: String) -> void:
	push_error("[TestFactoryFacadeAlignment] " + message)
	print("TEST_FACTORY_FACADE_ALIGNMENT: FAIL")
	quit(1)
