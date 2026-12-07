extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const EXPECTED_CONVENTIONAL_WINDOW_COUNT := 181


func _initialize() -> void:
	call_deferred("_run_window_orientation_test")


func _run_window_orientation_test() -> void:
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return

	root.add_child(factory)
	await process_frame

	var window_records: Array = factory.get("window_data")
	if window_records.size() != EXPECTED_CONVENTIONAL_WINDOW_COUNT:
		_fail("Expected %d conventional windows, found %d." % [EXPECTED_CONVENTIONAL_WINDOW_COUNT, window_records.size()])
		return

	var elevation_counts: Dictionary = {
		"front": 0,
		"rear": 0,
		"left": 0,
		"right": 0
	}

	for record_value in window_records:
		var record: Dictionary = record_value
		var window_id := str(record.get("window_id", ""))
		var axis := int(record.get("axis", -1))
		var wall_position := float(record.get("fixed_wall_position", 0.0))
		var wall_normal := signf(wall_position)
		if window_id.is_empty() or axis < 0 or axis > 1 or is_zero_approx(wall_normal):
			_fail("A conventional window record is missing its wall orientation data.")
			return

		# The reusable recessed handle is authored on the sash mesh's local +Z
		# face. That face must point into the room on every building elevation.
		var expected_interior_normal := (
			Vector3(0.0, 0.0, -wall_normal)
			if axis == 0
			else Vector3(-wall_normal, 0.0, 0.0)
		)
		var panel_basis: Basis = record.get("base_basis", Basis.IDENTITY)
		if panel_basis.z.normalized().dot(expected_interior_normal) < 0.999:
			_fail("%s points its handle away from the room interior." % window_id)
			return

		var elevation := str(record.get("elevation", ""))
		if not elevation_counts.has(elevation):
			_fail("%s has an unknown elevation: %s." % [window_id, elevation])
			return
		elevation_counts[elevation] = int(elevation_counts[elevation]) + 1

	for elevation_name in ["front", "rear", "left", "right"]:
		if int(elevation_counts[elevation_name]) == 0:
			_fail("The orientation test did not find any windows on the %s elevation." % elevation_name)
			return

	print("CONVENTIONAL_WINDOW_ORIENTATION_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("[ConventionalWindowOrientationSmoke] " + message)
	print("CONVENTIONAL_WINDOW_ORIENTATION_SMOKE_TEST: FAIL")
	quit(1)
