extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")

const EXPECTED_LONG_PIER_X: Array[float] = [-23.0, -18.45, -7.933333, 8.3, 15.866667, 23.0]
const LONG_PIER_WIDTH := 0.64
const LONG_PIER_HEIGHT := 35.8
const LONG_PIER_CENTER_Y := 17.86
const LONG_PIER_FACADE_Z: Array[float] = [-16.26, 16.26]
const LONG_PIER_DEPTH := 0.58
const WINDOW_WIDTH := 3.2
const GROUND_ENTRY_CLEAR_WIDTH := 7.2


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

	var actual_pier_positions: Array = building.get_meta("long_facade_pier_x_positions", [])
	var window_centers: Array = building.get_meta("long_facade_window_centers_x", [])
	var ground_window_centers: Array = building.get_meta("ground_front_window_centers_x", [])
	var actual_pier_width := float(building.get_meta("long_facade_pier_width_metres", 0.0))
	var actual_window_width := float(building.get_meta("window_opening_width_metres", 0.0))
	var entrance_width := float(building.get_meta("front_entry_door_clear_width", 0.0))
	print("FACADE_ALIGNMENT_PROFILE piers=%s standard_windows=%s ground_windows=%s" % [
		str(actual_pier_positions), str(window_centers), str(ground_window_centers)
	])
	if actual_pier_positions.size() != EXPECTED_LONG_PIER_X.size() or window_centers.is_empty() or ground_window_centers.is_empty():
		_fail("The facade alignment profile is incomplete. Piers=%d, standard windows=%d, ground windows=%d." % [
			actual_pier_positions.size(), window_centers.size(), ground_window_centers.size()
		])
		return
	if not is_equal_approx(actual_pier_width, LONG_PIER_WIDTH) or not is_equal_approx(actual_window_width, WINDOW_WIDTH):
		_fail("The facade pier and window opening widths do not match the approved profile.")
		return
	if int(building.get_meta("vertical_pier_count", -1)) != 24:
		_fail("All 24 structural piers must remain in the four-elevation facade.")
		return

	var required_window_clearance := (actual_pier_width + actual_window_width) * 0.5
	var required_entry_clearance := (actual_pier_width + entrance_width) * 0.5
	for pier_index in range(EXPECTED_LONG_PIER_X.size()):
		var pier_x := float(actual_pier_positions[pier_index])
		if not is_equal_approx(pier_x, EXPECTED_LONG_PIER_X[pier_index]):
			_fail("The long-elevation piers are not positioned in the approved concrete wall bays.")
			return
		if absf(pier_x) <= required_entry_clearance:
			_fail("A full-height pier intrudes into the ground-floor entrance opening.")
			return
		for window_x in window_centers:
			if absf(pier_x - float(window_x)) <= required_window_clearance:
				_fail("A long-elevation pier overlaps a standard-floor window opening.")
				return
		for window_x in ground_window_centers:
			if absf(pier_x - float(window_x)) <= required_window_clearance:
				_fail("A long-elevation pier overlaps a ground-floor lobby window opening.")
				return

	var arrays: Array = visual.mesh.surface_get_arrays(2)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		_fail("The combined graphite facade surface has no geometry.")
		return
	var vertex_lookup: Dictionary = {}
	for vertex in vertices:
		vertex_lookup[_quantize_vertex(vertex)] = true

	# Check the actual generated mesh corners for all twelve long-elevation piers,
	# rather than relying only on the placement metadata.
	for facade_z in LONG_PIER_FACADE_Z:
		for pier_x in EXPECTED_LONG_PIER_X:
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
