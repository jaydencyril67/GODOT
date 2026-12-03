extends SceneTree

const FactoryScene = preload("res://scenes/building_factory.tscn")


func _initialize() -> void:
	call_deferred("_run_building_factory_test")


func _run_building_factory_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("Building Factory scene failed to instantiate.")
		return
	root.add_child(factory)
	await process_frame

	var expected_map_dimensions := Vector2(94.0, 69.0)
	var expected_building_dimensions := Vector2(48.0, 32.0)
	var map_dimensions: Vector2 = factory.get_meta("map_dimensions_metres")
	var worksite_floor := factory.find_child("FactoryWorksiteFloor", true, false) as MeshInstance3D
	var grid := factory.find_child("FactoryMeasurementGrid", true, false) as MultiMeshInstance3D
	var player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	var player_camera := factory.find_child("CharacterViewCamera", true, false) as Camera3D
	var god_camera := factory.find_child("GodViewCamera", true, false) as Camera3D
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	var view_toggle := factory.find_child("ViewModeToggleButton", true, false) as Button
	var back_button := factory.find_child("FactoryBackButton", true, false) as Button
	var building := factory.find_child("SecurityBuilding01", true, false) as Node3D

	if not map_dimensions.is_equal_approx(expected_map_dimensions):
		_fail("The factory map must be 94 × 69 metres, half the dimensions of a campus plot.")
		return
	if worksite_floor == null or worksite_floor.mesh == null or not worksite_floor.mesh is PlaneMesh:
		_fail("The factory needs one simple construction-ground floor.")
		return
	var floor_mesh := worksite_floor.mesh as PlaneMesh
	if not floor_mesh.size.is_equal_approx(expected_map_dimensions):
		_fail("The worksite floor dimensions do not match the factory map.")
		return
	if grid == null or grid.multimesh == null or grid.multimesh.instance_count <= 0 or int(factory.get_meta("grid_render_batches")) != 1:
		_fail("The measuring grid must use one batched MultiMesh.")
		return
	if player == null or player.find_child("Humanoid_Collision", true, false) == null:
		_fail("The campus-style first-person character controller is missing its collision body.")
		return
	if player_camera == null or god_camera == null or joystick == null or view_toggle == null or back_button == null:
		_fail("The factory is missing a camera, joystick or navigation control.")
		return
	if not player_camera.current or god_camera.current:
		_fail("The factory must open in first-person character view.")
		return
	if bool(factory.get_meta("account_required")) or bool(factory.get_meta("login_required")):
		_fail("The Building Factory must remain accessible without an account or login.")
		return

	if building == null:
		_fail("Security Building 01 is missing from the Building Factory.")
		return
	var building_dimensions: Vector2 = building.get_meta("footprint_metres")
	if not building_dimensions.is_equal_approx(expected_building_dimensions):
		_fail("Security Building 01 must use the approved 48 × 32 metre footprint.")
		return
	if not is_equal_approx(float(building.get_meta("wall_height_metres")), 6.0):
		_fail("The first-stage hall wall height must remain six metres.")
		return
	for wall_name in ["NorthWall", "WestWall", "EastWall", "SouthWallWest", "SouthWallEast", "MainDoorLintel"]:
		var wall := building.find_child(wall_name, true, false) as StaticBody3D
		if wall == null or wall.find_child(wall_name + "Collision", true, false) == null:
			_fail("A required wall section or its collision is missing: " + wall_name)
			return
	for door_name in ["MainDoorLeafWest", "MainDoorLeafEast"]:
		var door := building.find_child(door_name, true, false) as StaticBody3D
		if door == null or door.find_child(door_name + "Collision", true, false) == null:
			_fail("A main double-door leaf or its collision is missing: " + door_name)
			return
	if int(factory.get_meta("building_count")) != 1 or int(factory.get_meta("initial_building_count")) != 1:
		_fail("The factory must report one constructed building.")
		return
	if int(building.get_meta("window_count")) != 0 or int(building.get_meta("interior_partition_count")) != 0:
		_fail("The first-stage hall must not contain windows or interior partitions.")
		return
	if bool(building.get_meta("has_foundation")) or bool(building.get_meta("has_roof")) or bool(building.get_meta("has_ceiling")) or bool(building.get_meta("has_floor_slab")):
		_fail("Stage one must contain walls and the main door only, without foundation, roof, ceiling or slab.")
		return
	if not bool(building.get_meta("main_door_leaves_open")) or not is_equal_approx(float(building.get_meta("main_door_opening_width_metres")), 4.0):
		_fail("The main entrance must be a four-metre open double doorway.")
		return

	factory.call("set_view_mode", "god")
	await process_frame
	if str(factory.call("get_view_mode")) != "god" or not god_camera.current or player_camera.current or not view_toggle.text.contains("CHARACTER"):
		_fail("God View must activate the true overhead orthographic camera and expose a return control.")
		return
	if god_camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_fail("God View must use an orthographic top-down camera.")
		return
	factory.call("_zoom_god_view_in")
	if god_camera.size >= 78.0:
		_fail("God View zoom-in did not move the overhead camera closer.")
		return
	factory.call("set_view_mode", "character")
	await process_frame
	if str(factory.call("get_view_mode")) != "character" or not player_camera.current or god_camera.current:
		_fail("The worksite must return cleanly to first-person character view.")
		return

	factory.free()
	print("BUILDING_FACTORY_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("BUILDING_FACTORY_SMOKE_TEST: FAIL — " + message)
	quit(1)
