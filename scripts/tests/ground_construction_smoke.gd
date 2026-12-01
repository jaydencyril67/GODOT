extends SceneTree

const GroundSurfaceLibraryScript = preload("res://scripts/world/ground_surface_library.gd")
const GroundConstructionManagerScript = preload("res://scripts/world/ground_construction_manager.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_GROUNDS := [
	{"id":"natural_grass","price":0,"days":0},
	{"id":"concrete_ground","price":10000000,"days":60},
	{"id":"asphalt_ground","price":14500000,"days":65},
	{"id":"interlock_tiles","price":20000000,"days":70}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var designs := GroundSurfaceLibraryScript.get_designs()
	if designs.size() != EXPECTED_GROUNDS.size():
		_fail("The Ground library must expose exactly four configured finishes.")
		return
	for index in range(EXPECTED_GROUNDS.size()):
		var expected: Dictionary = EXPECTED_GROUNDS[index]
		var actual: Dictionary = designs[index]
		if str(actual.get("id", "")) != str(expected["id"]) or int(actual.get("price", -1)) != int(expected["price"]) or int(actual.get("duration_days", -1)) != int(expected["days"]):
			_fail("Ground finish %d has an incorrect id, price or construction duration." % index)
			return
		var ground_id := str(expected["id"])
		var image := GroundSurfaceLibraryScript.create_ground_image(ground_id, 128, 96)
		if image == null or image.get_width() != 128 or image.get_height() != 96:
			_fail("The " + ground_id + " ground image did not generate at the requested mobile texture size.")
			return
		var material := GroundSurfaceLibraryScript.create_material(ground_id)
		if material == null or material.albedo_texture == null:
			_fail("The " + ground_id + " finish has no usable 3D surface material.")
			return

	if not GroundSurfaceLibraryScript.is_valid_ground("natural_grass") or GroundSurfaceLibraryScript.is_valid_ground("unknown_ground"):
		_fail("Ground id validation must accept only the four configured finishes.")
		return

	var profiles := FenceWorkerProfilesScript.get_profiles()
	if profiles.size() < GroundConstructionManagerScript.new().get_expected_worker_count():
		_fail("The shared realistic human profile library must provide all ten Ground inspectors.")
		return
	var crew_controller := GroundConstructionManagerScript.new()
	if crew_controller.get_expected_worker_count() != 10 or crew_controller.get_machine_count() != 2:
		_fail("A paid Ground project must reserve exactly ten inspectors and two machines.")

	var same_route_length := 900.0
	var concrete_speed := GroundConstructionManagerScript.calculate_machine_speed(same_route_length, 60.0)
	var asphalt_speed := GroundConstructionManagerScript.calculate_machine_speed(same_route_length, 65.0)
	var interlock_speed := GroundConstructionManagerScript.calculate_machine_speed(same_route_length, 70.0)
	if concrete_speed <= asphalt_speed or asphalt_speed <= interlock_speed or interlock_speed <= 0.0:
		_fail("Ground machine travel speed must be derived from each project's duration.")
		return
	if not is_equal_approx(concrete_speed, same_route_length / (60.0 * 3.0 * 0.90)):
		_fail("Ground machine speed no longer matches the in-game clock and ground-laying work window.")
		return

	print("GROUND_CONSTRUCTION_SMOKE_TEST: PASS")
	crew_controller.free()
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("GROUND_CONSTRUCTION_SMOKE_TEST: FAIL: " + message)
	quit(1)
