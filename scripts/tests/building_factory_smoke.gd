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
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	var back_button := factory.find_child("FactoryBackButton", true, false) as Button
	var door_button := factory.find_child("DoorOpenCloseButton", true, false) as Button
	var building := factory.find_child("SecurityBuilding01", true, false) as Node3D
	var fitout := building.find_child("InteriorFitOut", true, false) as Node3D if building != null else null

	if not map_dimensions.is_equal_approx(expected_map_dimensions):
		_fail("The factory map must remain 94 × 69 metres.")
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
		_fail("The campus-style first-person character controller is missing.")
		return
	if player_camera == null or joystick == null or back_button == null or door_button == null:
		_fail("The factory is missing its character camera, joystick, door interaction or back control.")
		return
	if not player_camera.current:
		_fail("The factory must open in first-person character view.")
		return
	if factory.find_child("GodViewCamera", true, false) != null:
		_fail("God View camera must be removed entirely.")
		return
	if factory.find_child("ViewModeToggleButton", true, false) != null or factory.find_child("GodViewZoomInButton", true, false) != null or factory.find_child("GodViewZoomOutButton", true, false) != null:
		_fail("God View controls must be removed entirely.")
		return
	if bool(factory.get_meta("account_required")) or bool(factory.get_meta("login_required")):
		_fail("The Building Factory must remain accessible without login.")
		return
	if building == null:
		_fail("Security Building 01 is missing from the Building Factory.")
		return

	var building_dimensions: Vector2 = building.get_meta("footprint_metres")
	if not building_dimensions.is_equal_approx(expected_building_dimensions):
		_fail("Security Building 01 must use the approved 48 × 32 metre footprint.")
		return
	if not is_equal_approx(float(building.get_meta("wall_height_metres")), 6.0):
		_fail("The building must retain its six-metre exterior walls.")
		return

	# Verify the roof exists, has collision and renders from below while inside.
	if not bool(building.get_meta("has_roof")) or bool(building.get_meta("has_ceiling")):
		_fail("The roof must remain present without a separate ceiling.")
		return
	var roof := building.find_child("RoofAssembly", true, false) as Node3D
	var roof_slab := building.find_child("RoofSlab", true, false) as StaticBody3D
	if roof == null or roof_slab == null or roof_slab.find_child("RoofSlabCollision", true, false) == null:
		_fail("The flat roof slab and collision are missing.")
		return
	var roof_mesh := roof_slab.find_child("RoofSlabMesh", true, false) as MeshInstance3D
	if roof_mesh == null or not roof_mesh.material_override is StandardMaterial3D:
		_fail("The roof underside material is missing.")
		return
	var roof_material := roof_mesh.material_override as StandardMaterial3D
	if roof_material.cull_mode != BaseMaterial3D.CULL_DISABLED:
		_fail("The roof must render when viewed from underneath.")
		return
	player.position = Vector3.ZERO
	if not roof.visible:
		_fail("The roof must stay visible while the player is standing inside.")
		return
	factory.call("_rotate_character_camera", Vector2(0.0, -10000.0))
	if not is_equal_approx(float(factory.get("camera_pitch")), -1.42):
		_fail("The first-person camera must be able to look almost vertically upwards.")
		return

	# Verify every exterior window and its collision pane.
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
			_fail("A window pane or collision is missing: " + window_glass)
			return

	# Verify the interior partitions remain wall-only room demarcations.
	if int(building.get_meta("interior_partition_count")) != 8:
		_fail("The interior must contain all eight room demarcations.")
		return
	for partition_name in [
		"FrontLobbyDividerSection0", "WestCoreDividerSectionA", "EastCoreDividerSectionA",
		"WestWingDividerSection0", "EastWingDividerSection0",
		"RearAccessDividerSection0", "RearWestRoomDivider", "RearEastRoomDivider"
	]:
		if building.find_child(partition_name, true, false) == null:
			_fail("An interior room demarcation is missing: " + partition_name)
			return

	# Every door's closed leaf width must cover the clear opening for its group.
	if int(building.get_meta("door_count")) != 12:
		_fail("The hall should contain twelve operable door leaves.")
		return
	var doors: Array = factory.get("operable_doors")
	if doors.size() != 12:
		_fail("The Building Factory did not register all twelve operable door leaves.")
		return
	var coverage_by_group: Dictionary = {}
	var clear_width_by_group: Dictionary = {}
	for door_value in doors:
		var door := door_value as AnimatableBody3D
		if door == null or door.find_child(door.name + "Collision", true, false) == null:
			_fail("An operable door or its collision is missing.")
			return
		if not bool(door.get_meta("is_open")):
			_fail("Doors should start open for inspection.")
			return
		var group_name := str(door.get_meta("door_group"))
		var leaf_width := float(door.get_meta("closed_leaf_width_metres"))
		var clear_width := float(door.get_meta("clear_opening_width_metres"))
		coverage_by_group[group_name] = float(coverage_by_group.get(group_name, 0.0)) + leaf_width
		clear_width_by_group[group_name] = clear_width
	for group_value in coverage_by_group.keys():
		var group_name := str(group_value)
		if float(coverage_by_group[group_name]) + 0.001 < float(clear_width_by_group[group_name]):
			_fail("Closed door leaves leave a gap across opening: " + group_name)
			return

	# The paired entrance must close and reopen as one set without an uncovered seam.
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
		_fail("The double entrance did not reach its flush closed position.")
		return
	factory.call("_toggle_nearest_door")
	await create_timer(0.38).timeout
	if not bool(main_door.get_meta("is_open")) or not bool(main_door_pair.get_meta("is_open")):
		_fail("The double entrance must reopen both leaves together.")
		return
	if not is_equal_approx(main_door.rotation.y, -PI * 0.5) or not is_equal_approx(main_door_pair.rotation.y, PI * 0.5):
		_fail("The double entrance did not reach its fully open position.")
		return

	if bool(building.get_meta("has_foundation")) or bool(building.get_meta("has_floor_slab")):
		_fail("The fit-out must not silently add a structural foundation or floor slab.")
		return
	if fitout == null:
		_fail("The building must include its complete InteriorFitOut.")
		return
	var furniture_batches := 0
	for child in fitout.get_children():
		if child is MeshInstance3D:
			furniture_batches += 1
			var batch := child as MeshInstance3D
			if batch.mesh == null or batch.material_override == null:
				_fail("Every furniture batch must have a combined mesh and shared material.")
				return
			if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
				_fail("Furniture batches must not introduce real-time shadows or GI costs.")
				return
	if furniture_batches != 8 or int(building.get_meta("furniture_mesh_batch_count")) != 8:
		_fail("The complete fit-out must remain grouped into eight static material batches.")
		return
	for batch_name in [
		"FitOutBatch_wood", "FitOutBatch_fabric", "FitOutBatch_metal",
		"FitOutBatch_screen", "FitOutBatch_tile", "FitOutBatch_stone",
		"FitOutBatch_foliage", "FitOutBatch_light"
	]:
		if fitout.find_child(batch_name, true, false) == null:
			_fail("A required textured furniture material batch is missing: " + batch_name)
			return
	var wood_batch := fitout.find_child("FitOutBatch_wood", true, false) as MeshInstance3D
	var fabric_batch := fitout.find_child("FitOutBatch_fabric", true, false) as MeshInstance3D
	var tile_batch := fitout.find_child("FitOutBatch_tile", true, false) as MeshInstance3D
	if not (wood_batch.material_override is StandardMaterial3D) or (wood_batch.material_override as StandardMaterial3D).albedo_texture == null:
		_fail("Furniture wood must use its procedural grain texture.")
		return
	if not (fabric_batch.material_override is StandardMaterial3D) or (fabric_batch.material_override as StandardMaterial3D).albedo_texture == null:
		_fail("Seating upholstery must use its procedural fabric texture.")
		return
	if not (tile_batch.material_override is StandardMaterial3D) or (tile_batch.material_override as StandardMaterial3D).albedo_texture == null:
		_fail("The floor finish must use its procedural porcelain tile texture.")
		return
	if int(building.get_meta("furniture_count")) < 90 or int(building.get_meta("decoration_count")) < 30:
		_fail("All nine rooms must be fully furnished with practical accessories.")
		return
	var furnished_rooms: Array = building.get_meta("furnished_rooms")
	if furnished_rooms.size() != 9:
		_fail("Every designated building room must be furnished.")
		return
	if int(building.get_meta("furniture_collision_shape_count")) < 25:
		_fail("Major furniture must have shared static collision so the player cannot walk through it.")
		return
	if int(building.get_meta("furniture_dynamic_body_count")) != 0 or int(building.get_meta("furniture_realtime_shadow_count")) != 0:
		_fail("The fit-out must use static, shadow-free furniture for mobile performance.")
		return
	if int(building.get_meta("interior_light_count")) != 4:
		_fail("Each interior zone must have local soft lighting.")
		return
	if int(building.get_meta("emissive_light_panel_count")) != 20:
		_fail("The roof soffit should use twenty batched emissive light panels.")
		return
	if int(building.get_meta("prop_count")) < 30:
		_fail("The complete interior should include practical accessories as well as furniture.")
		return
	if int(factory.get_meta("building_count")) != 1 or int(factory.get_meta("initial_building_count")) != 1:
		_fail("The factory must report exactly one constructed building.")
		return

	factory.free()
	print("BUILDING_FACTORY_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("BUILDING_FACTORY_SMOKE_TEST: FAIL — " + message)
	quit(1)
