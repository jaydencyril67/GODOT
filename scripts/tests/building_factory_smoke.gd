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
	var door_button := factory.find_child("DoorOpenCloseButton", true, false) as Button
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
	if player_camera == null or god_camera == null or joystick == null or view_toggle == null or back_button == null or door_button == null:
		_fail("The factory is missing a camera, joystick, door interaction or navigation control.")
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
		_fail("Security Building 01 must retain its six-metre exterior walls.")
		return
	if not bool(building.get_meta("has_roof")) or bool(building.get_meta("has_ceiling")):
		_fail("The new roof must be present without adding a separate ceiling.")
		return
	var roof := building.find_child("RoofAssembly", true, false) as Node3D
	var roof_slab := building.find_child("RoofSlab", true, false) as StaticBody3D
	if roof == null or roof_slab == null or roof_slab.find_child("RoofSlabCollision", true, false) == null:
		_fail("The flat roof slab and its collision are missing.")
		return
	if int(building.get_meta("window_count")) != 10:
		_fail("Security Building 01 must contain ten windows.")
		return
	for window_glass in [
		"NorthWallWindow0Glass", "NorthWallWindow1Glass",
		"NorthWallWindow2Glass", "NorthWallWindow3Glass",
		"SouthWallWestWindow0Glass", "SouthWallEastWindow0Glass",
		"WestWallWindow0Glass", "WestWallWindow1Glass",
		"EastWallWindow0Glass", "EastWallWindow1Glass"
	]:
		var glass := building.find_child(window_glass, true, false) as StaticBody3D
		if glass == null or glass.find_child(window_glass + "Collision", true, false) == null:
			_fail("A window pane or its collision is missing: " + window_glass)
			return

	if int(building.get_meta("interior_partition_count")) != 8:
		_fail("The interior should contain all eight planned wall demarcations.")
		return
	for partition_name in [
		"FrontLobbyDividerSection0", "WestCoreDividerSectionA", "EastCoreDividerSectionA",
		"WestWingDividerSection0", "EastWingDividerSection0",
		"RearAccessDividerSection0", "RearWestRoomDivider", "RearEastRoomDivider"
	]:
		if building.find_child(partition_name, true, false) == null:
			_fail("An interior room demarcation is missing: " + partition_name)
			return

	if int(building.get_meta("door_count")) != 12:
		_fail("The hall should contain twelve operable door leaves.")
		return
	var doors: Array = factory.get("operable_doors")
	if doors.size() != 12:
		_fail("The Building Factory did not register all twelve operable door leaves.")
		return
	for door_value in doors:
		var door := door_value as AnimatableBody3D
		if door == null or door.find_child(door.name + "Collision", true, false) == null:
			_fail("An operable door or its collision is missing.")
			return
		if not bool(door.get_meta("is_open")):
			_fail("Doors should start open so the player can inspect the full interior.")
			return
	var main_door := building.find_child("MainDoorLeafWest", true, false) as AnimatableBody3D
	var main_door_pair := building.find_child("MainDoorLeafEast", true, false) as AnimatableBody3D
	player.position = Vector3(0.0, 0.0, 17.5)
	factory.call("_update_door_interaction")
	if not door_button.visible or door_button.text != "CLOSE DOOR":
		_fail("The nearby mobile door control should appear and show the current open state.")
		return
	factory.call("_toggle_nearest_door")
	await create_timer(0.38).timeout
	if bool(main_door.get_meta("is_open")) or bool(main_door_pair.get_meta("is_open")):
		_fail("The double entrance must close both leaves together.")
		return
	if not is_equal_approx(main_door.rotation.y, 0.0) or not is_equal_approx(main_door_pair.rotation.y, 0.0):
		_fail("The double door leaves did not animate to their closed positions.")
		return
	factory.call("_toggle_nearest_door")
	await create_timer(0.38).timeout
	if not bool(main_door.get_meta("is_open")) or not bool(main_door_pair.get_meta("is_open")):
		_fail("The double entrance must reopen both leaves together.")
		return
	if not is_equal_approx(main_door.rotation.y, -PI * 0.5) or not is_equal_approx(main_door_pair.rotation.y, PI * 0.5):
		_fail("The double door leaves did not animate back to their open positions.")
		return
	if bool(building.get_meta("has_foundation")) or bool(building.get_meta("has_floor_slab")):
		_fail("No foundation or raised floor slab should be added in this stage.")
		return
	if int(building.get_meta("prop_count")) != 0 or int(building.get_meta("furniture_count")) != 0 or int(building.get_meta("decoration_count")) != 0:
		_fail("The building must remain free of furniture, equipment and decorative props.")
		return
	if int(factory.get_meta("building_count")) != 1 or int(factory.get_meta("initial_building_count")) != 1:
		_fail("The factory must continue to report one constructed building.")
		return

	player.position = Vector3.ZERO
	factory.call("_update_building_roof_visibility")
	if roof.visible:
		_fail("The roof should temporarily hide while the first-person player is inside, so the interior remains inspectable.")
		return
	player.position = Vector3(0.0, 0.0, 22.0)
	factory.call("_update_building_roof_visibility")
	if not roof.visible:
		_fail("The roof should reappear when the player leaves the building.")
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
