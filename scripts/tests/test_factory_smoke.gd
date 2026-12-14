extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
const SkyscraperFacadeBuilderScript = preload("res://scripts/world/skyscraper_facade_builder.gd")
const CEILING_PLANE_JOIN_TOLERANCE_METRES := 0.003


func _initialize() -> void:
	call_deferred("_run_test_factory_test")


func _run_test_factory_test() -> void:
	print("TFSMOKE_STAGE: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	print("TFSMOKE_STAGE: SCENE_INSTANTIATED")
	if factory == null:
		_fail("Test Factory scene failed to instantiate.")
		return
	root.add_child(factory)
	await process_frame
	print("TFSMOKE_STAGE: SCENE_READY")


	var elevator_system := factory.find_child("TestFactoryElevatorSystem", true, false) as Node3D
	var initial_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if initial_building == null:
		_fail("The initial multi-floor Test Factory building must exist.")
		return
	var external_stair_root := initial_building.find_child("InternalStaircaseSystem_01", true, false) as Node3D
	var initial_stairwell_core := initial_building.find_child("StairwellRoomCore", true, false) as Node3D
	var initial_stairwell_bounds: Rect2 = initial_building.get_meta("stairwell_room_bounds_xz", Rect2())
	var initial_footprint: Vector2 = initial_building.get_meta("footprint_metres", Vector2.ZERO)
	if (
		external_stair_root == null
		or initial_stairwell_core == null
		or initial_stairwell_core.get_parent() != external_stair_root
		or not bool(external_stair_root.get_meta("is_internal_staircase_room", false))
		or bool(external_stair_root.get_meta("external_attached_structure", true))
		or str(external_stair_root.get_meta("attachment_side", "")) != "inside_rear_core"
		or int(external_stair_root.get_meta("building_connection_count", -1)) != 10
		or int(external_stair_root.get_meta("staircase_flight_count", -1)) != 18
		or int(external_stair_root.get_meta("staircase_tread_count", -1)) != 216
		or not bool(external_stair_root.get_meta("walkable_collision_enabled", false))
		or not bool(initial_stairwell_core.get_meta("is_dedicated_stairwell", false))
		or bool(initial_stairwell_core.get_meta("attached_externally", true))
		or not bool(initial_stairwell_core.get_meta("excluded_from_normal_room_count", false))
		or int(initial_building.get_meta("stairwell_room_count", -1)) != 1
		or bool(initial_building.get_meta("stairwell_room_attached_externally", true))
		or str(initial_building.get_meta("stairwell_room_attachment_side", "")) != "inside_rear_core"
		or int(initial_building.get_meta("internal_stairwell_room_count", -1)) != 1
		or initial_stairwell_bounds.position.x < -initial_footprint.x * 0.5 - 0.01
		or initial_stairwell_bounds.end.x > initial_footprint.x * 0.5 + 0.01
	):
		_fail("Every multi-floor building must contain a dedicated, walkable internal staircase room excluded from the normal room count.")
		return
	for upper_floor_number in range(1, 10):
		var upper_landing_name := "StairLandingCollision_Floor%02d_Upper" % upper_floor_number
		var upper_landing := external_stair_root.find_child(upper_landing_name, true, false) as CollisionShape3D
		var upper_landing_shape := upper_landing.shape as BoxShape3D if upper_landing != null else null
		if upper_landing_shape == null or not is_equal_approx(upper_landing_shape.size.x, 1.2):
			_fail("Every upper floor must have a matching, physically walkable 1.2 m stair-exit landing.")
			return
	for room_floor_index in range(10):
		var rear_layout: Array = factory.call("_get_room_layout_for_floor", room_floor_index, false)
		for rear_room in rear_layout:
			if (
				float(rear_room["left_x"]) < initial_stairwell_bounds.end.x - 0.01
				and float(rear_room["right_x"]) > initial_stairwell_bounds.position.x + 0.01
			):
				_fail("Normal rear rooms must remain separate from the dedicated internal staircase room.")
				return
	if elevator_system == null:
		_fail("One east-side elevator and the separate west-side staircase must be installed in the Test Factory.")
		return
	if int(elevator_system.get_meta("elevator_count", -1)) != 1 or int(elevator_system.get_meta("floor_count", -1)) != 10:
		_fail("The Test Factory must have one lift serving all ten floors.")
	var vertical_access_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if int(vertical_access_building.get_meta("elevator_facade_door_opening_count", -1)) != 0 or int(vertical_access_building.get_meta("staircase_facade_door_opening_count", -1)) != 0 or not bool(vertical_access_building.get_meta("elevator_facade_openings_covered", false)) or not bool(vertical_access_building.get_meta("side_facade_legacy_vertical_access_openings_removed", false)):
		_fail("Multi-floor buildings must close the obsolete east-side elevator and west-side staircase facade openings because vertical access is internal.")
		return
	if int(elevator_system.get_meta("landing_count", -1)) != 10 or int(elevator_system.get_meta("landing_door_leaf_count", -1)) != 20:
		_fail("Each lift must have a separate landing door at every floor.")
		return
	if int(elevator_system.get_meta("door_leaf_count_total", -1)) != 22 or int(elevator_system.get_meta("render_batch_count", -1)) != 18 or int(elevator_system.get_meta("texture_count", -1)) != 0:
		_fail("The single lift must retain twenty-two moving door leaves in eighteen textureless render batches.")
		return
	var hall_call_indicators := elevator_system.find_child("ElevatorHallCallStationIndicators", true, false) as MeshInstance3D
	if int(elevator_system.get_meta("hall_call_station_count", -1)) != 10 or int(elevator_system.get_meta("hall_call_button_count", -1)) != 20 or elevator_system.find_child("ElevatorHallCallStationMetal", true, false) == null or elevator_system.find_child("ElevatorHallCallStationDisplays", true, false) == null or hall_call_indicators == null or int(hall_call_indicators.get_meta("direction_arrow_count", -1)) != 20:
		_fail("The single elevator must have detailed hall-call hardware, illuminated displays and twenty real clickable direction buttons across its ten floors.")
		return
	if not is_equal_approx(float(elevator_system.get_meta("clear_door_opening_width_metres", -1.0)), 1.7):
		_fail("The two sliding door leaves must create a 1.7 metre clear passenger opening.")
		return
	var shaft_frame_visual := elevator_system.find_child("ElevatorShaftFramesAndLandingSurrounds", true, false) as MeshInstance3D
	if shaft_frame_visual == null or int(shaft_frame_visual.get_meta("horizontal_floor_band_count", -1)) != 0 or not bool(shaft_frame_visual.get_meta("stacked_floor_plate_visuals_removed", false)) or int(shaft_frame_visual.get_meta("vertical_guide_rail_count", -1)) != 4:
		_fail("The elevator shaft must retain continuous vertical guide rails without the repeated horizontal graphite floor bands.")
		return
	var landing_door_visual := elevator_system.find_child("AllElevatorLandingDoorLeaves", true, false) as MultiMeshInstance3D
	if landing_door_visual == null or landing_door_visual.multimesh == null or landing_door_visual.multimesh.mesh.get_surface_count() != 2:
		_fail("Landing doors must use the detailed two-surface stainless and inset-panel finish.")
		return
	var landing_door_body := elevator_system.find_child("ElevatorLandingDoorCollision", true, false) as AnimatableBody3D
	var landing_door_target := elevator_system.find_child("ElevatorLandingDoorInteraction_1_F01", true, false) as Area3D
	if landing_door_body == null or not landing_door_body.sync_to_physics or (int(landing_door_body.collision_layer) & 8) != 0:
		_fail("Lift door physics must remain separate from its camera-aimed interaction target.")
		return
	if landing_door_target == null or int(landing_door_target.collision_layer) != 8 or str(landing_door_target.get_meta("interaction_type", "")) != "elevator_landing_door" or not (landing_door_target.find_child("ElevatorLandingDoorInteractionHitShape", true, false) is CollisionShape3D):
		_fail("The actual landing-door face must have a dedicated camera-aimed interaction hit target.")
		return
	if int(elevator_system.get_meta("landing_door_interaction_target_count", -1)) != 10:
		_fail("Each of the twenty landing doors must have its own interaction target.")
		return
	if str(factory.call("_get_world_interaction_action", landing_door_target, 0)) != "Call":
		_fail("Looking at a closed elevator door must expose the short Call action.")
		return
	var landing_shape_count := 0
	for landing_child in landing_door_body.get_children():
		if landing_child is CollisionShape3D:
			landing_shape_count += 1
			if landing_child.disabled:
				_fail("A lift landing door must never lose its physical collision.")
				return
	if landing_shape_count != 20:
		_fail("All twenty landing-door leaves must have matching physical colliders.")
		return
	for car_name in ["ElevatorCabinBody_West"]:
		var cabin_body := elevator_system.find_child(car_name, true, false) as AnimatableBody3D
		if cabin_body == null or not cabin_body.sync_to_physics or not bool(cabin_body.get_meta("is_moving_platform", false)) or (int(cabin_body.collision_layer) & 8) != 0:
			_fail("The single passenger cabin must be a physics-synchronised moving platform; the lift door surfaces must not be clickable interaction targets.")
			return
		var cabin_shell_visual := cabin_body.find_child("ElevatorCabinInterior", true, false) as MeshInstance3D
		var cabin_detail_visual := cabin_body.find_child("ElevatorCabinInteriorFinishDetails", true, false) as MeshInstance3D
		var cabin_selector_trim := cabin_body.find_child("ElevatorDestinationPanelTrim", true, false) as MeshInstance3D
		var cabin_shell_material := cabin_shell_visual.material_override as StandardMaterial3D if cabin_shell_visual != null else null
		var cabin_detail_material := cabin_detail_visual.material_override as StandardMaterial3D if cabin_detail_visual != null else null
		var cabin_trim_material := cabin_selector_trim.material_override as StandardMaterial3D if cabin_selector_trim != null else null
		if cabin_shell_material == null or cabin_detail_material == null or cabin_trim_material == null:
			_fail("The passenger cabin shell, details and destination-panel trim must have assigned finish materials.")
			return
		for cabin_finish_material in [cabin_shell_material, cabin_detail_material, cabin_trim_material]:
			if cabin_finish_material.albedo_color != Color("#343A3D") or not is_equal_approx(cabin_finish_material.roughness, 0.62) or not is_equal_approx(cabin_finish_material.metallic, 0.22):
				_fail("The passenger cabin must use the same dark matte graphite finish as the stair handrails, not bright reflective stainless steel.")
				return
		if str(cabin_shell_visual.get_meta("finish_profile", "")) != "matte_graphite_powder_coated_wall_finish":
			_fail("The passenger cabin walls must retain the new matte graphite wall-like finish profile.")
			return
		var cabin_floor_visual := cabin_body.find_child("ElevatorCabinFloorFinish", true, false) as MeshInstance3D
		var cabin_floor_collider := cabin_body.find_child("CabinFloor", true, false) as CollisionShape3D
		if cabin_floor_visual == null or cabin_floor_collider == null or not (cabin_floor_visual.mesh is BoxMesh) or not (cabin_floor_collider.shape is BoxShape3D):
			_fail("Each elevator cabin must have a separate finished floor and matching physical floor collider.")
			return
		var cabin_floor_box_mesh := cabin_floor_visual.mesh as BoxMesh
		var floor_shape := cabin_floor_collider.shape as BoxShape3D
		var visual_floor_top := cabin_floor_visual.position.y + cabin_floor_box_mesh.size.y * 0.5
		var collider_floor_top := cabin_floor_collider.position.y + floor_shape.size.y * 0.5
		if not is_equal_approx(visual_floor_top, 0.04) or not is_equal_approx(collider_floor_top, 0.04):
			_fail("The Ground-floor cabin finish and collider must sit above the outdoor ground to prevent coplanar flicker.")
			return
		if cabin_body.find_child("ElevatorCabinInteriorFinishDetails", true, false) == null or cabin_body.find_child("ElevatorCabinCeilingLighting", true, false) == null or cabin_body.find_child("ElevatorCabinFloorDisplayScreen", true, false) == null:
			_fail("The passenger cabin must include modern finish details, LED strips and an inset floor display.")
			return
		var cabin_selector := cabin_body.find_child("ElevatorDestinationPanel3D", true, false) as Node3D
		if cabin_selector == null or not bool(cabin_selector.get_meta("world_space_control", false)) or int(cabin_selector.get_meta("button_count", -1)) != 10 or not cabin_selector.scale.is_equal_approx(Vector3.ONE * 0.75):
			_fail("Each passenger lift must have its own slightly smaller 75-percent physical 3D destination panel mounted on the cabin wall.")
			return
		var selector_target := cabin_selector.find_child("ElevatorDestinationPanelInteractionTarget", true, false) as Area3D
		if selector_target == null or int(selector_target.collision_layer) != 8 or not bool(selector_target.get_meta("interaction_overlay_only", false)) or str(selector_target.get_meta("interaction_type", "")) != "elevator_floor_selector":
			_fail("The complete physical floor panel must have one gaze target that opens the full selection overlay.")
			return
		var cabin_selector_button_count := 0
		for selector_child in cabin_selector.get_children():
			if selector_child is Node3D and str(selector_child.name).begins_with("ElevatorDestinationButton_"):
				cabin_selector_button_count += 1
				if not (selector_child.find_child("ElevatorDestinationButtonFace", true, false) is MeshInstance3D) or not (selector_child.find_child("ElevatorDestinationButtonLabel", true, false) is Label3D):
					_fail("Every physical destination button must retain its visible 3D face and floor label.")
					return
		if cabin_selector_button_count != 10:
			_fail("Each reduced cabin panel must retain ten visible floor choices without individual raycast targets.")
			return
		var cabin_door_visual := cabin_body.find_child("ElevatorCabinDoorLeaves", true, false) as MultiMeshInstance3D
		if cabin_door_visual == null or cabin_door_visual.multimesh == null or cabin_door_visual.multimesh.mesh.get_surface_count() != 2:
			_fail("Cabin doors must retain the same detailed stainless inset-panel finish as the landings.")
			return
		var cabin_leaf_count := 0
		for cabin_child in cabin_body.get_children():
			if cabin_child is CollisionShape3D and str(cabin_child.name).begins_with("CabinDoorLeafCollision_"):
				cabin_leaf_count += 1
				if cabin_child.disabled:
					_fail("Cabin door leaves must retain physical collision while sliding.")
					return
		if cabin_leaf_count != 2:
			_fail("Each elevator cabin must have two physically collidable sliding door leaves.")
			return
	if int(elevator_system.get_meta("floor_selector_panel_count", -1)) != 1 or int(elevator_system.get_meta("floor_selector_button_count", -1)) != 10 or not bool(elevator_system.get_meta("floor_selector_world_space", false)):
		_fail("The passenger cabin must use a physical world-space destination panel rather than floating screen controls.")
		return
	if int(elevator_system.get_meta("door_handle_interaction_count", -1)) != 0 or str(elevator_system.get_meta("landing_interaction_mode", "")) != "camera_aimed_landing_door_surface" or str(elevator_system.get_meta("cabin_interaction_mode", "")) != "gaze_activated_full_floor_selection_overlay":
		_fail("Elevators must use the landing-door surface outside and a complete gaze-activated floor chooser inside.")
		return
	if not is_equal_approx(float(elevator_system.get_meta("floor_selector_physical_scale", -1.0)), 0.75) or not bool(elevator_system.get_meta("floor_selector_live_floor_display", false)) or bool(elevator_system.get_meta("floor_selector_highlights_destination", true)):
		_fail("The physical floor selector must be slightly smaller and highlight the live current floor instead of the requested destination.")
		return
	var elevator_selector := elevator_system.find_child("ElevatorDestinationPanel3D", true, false) as Node3D
	var elevator_selector_target := elevator_selector.find_child("ElevatorDestinationPanelInteractionTarget", true, false) as Area3D if elevator_selector != null else null
	if elevator_selector_target == null:
		_fail("The elevator cabin must have one full-panel gaze target.")
		return
	var panel_interaction_manager := factory.find_child("WorldInteractionManager", true, false) as Node
	panel_interaction_manager.call("_set_target", elevator_selector_target, 0, "", 1.2)
	factory.call("_process", 0.0)
	var floor_selection_overlay := factory.find_child("ElevatorFloorSelectionOverlay", true, false) as PanelContainer
	var floor_choice := floor_selection_overlay.find_child("ElevatorFloorChoice_02", true, false) as Button if floor_selection_overlay != null else null
	if floor_selection_overlay == null or not floor_selection_overlay.visible or int(floor_selection_overlay.get_meta("floor_choice_count", -1)) != 10 or floor_choice == null:
		_fail("Looking at the wall selector must reveal all ten floor choices together in one complete interaction panel.")
		return
	if floor_selection_overlay.find_child("ElevatorFloorSelectionCloseButton", true, false) != null:
		_fail("The full floor-selection interaction panel must not show an X close button.")
		return
	floor_choice.pressed.emit()
	elevator_system.call("_update_floor_selector")
	if not _selector_matches_live_floor(elevator_selector, 0):
		_fail("Requesting floor 02 must leave Ground highlighted until the passenger car physically moves away from Ground.")
		return
	if floor_selection_overlay.visible:
		_fail("Choosing a destination must close the full selector until the player looks away and back.")
		return
	var selected_lift_state: Dictionary = elevator_system.call("get_elevator_state", 0)
	if int(selected_lift_state.get("target_floor", -1)) != 1 or not bool(selected_lift_state.get("moving", false)):
		_fail("Selecting floor 02 from the full interaction panel must dispatch the passenger lift to that floor.")
		return
	var hall_call_button := elevator_system.find_child("ElevatorHallCallButton_1_F03_UP", true, false) as Area3D
	if hall_call_button == null or int(hall_call_button.collision_layer) != 0 or hall_call_button.monitorable or str(hall_call_button.get_meta("interaction_type", "")) != "elevator_hall_call" or int(hall_call_button.get_meta("elevator_index", -1)) != 0 or int(hall_call_button.get_meta("floor_index", -1)) != 2:
		_fail("Hall-call hardware must remain visible as elevator detail but must no longer be the exterior interaction target.")
		return
	if not str(factory.call("_get_world_interaction_action", hall_call_button, 0)).is_empty():
		_fail("The wall-mounted hall-call panel must not display the contextual interaction button.")
		return
	var nearby_internal_shaft: Dictionary = elevator_system.call(
		"get_nearby_target", elevator_system.to_global(Vector3.ZERO)
	)
	var nearby_west_exterior: Dictionary = elevator_system.call(
		"get_nearby_target", Vector3(-23.0, 0.0, 0.0)
	)
	var nearby_east_exterior: Dictionary = elevator_system.call(
		"get_nearby_target", Vector3(23.0, 0.0, 0.0)
	)
	if (
		nearby_internal_shaft.is_empty()
		or int(nearby_internal_shaft.get("elevator_index", -1)) != 0
		or not nearby_west_exterior.is_empty()
		or not nearby_east_exterior.is_empty()
	):
		_fail("The single elevator call target must be located inside its dedicated internal shaft room, with no obsolete exterior corridor call points.")
		return
	print("TFSMOKE_STAGE: ELEVATOR_STRUCTURE_CHECKED")
	elevator_system.call("request_floor", 0, 1)
	for elevator_frame in range(360):
		await physics_frame
	print("TFSMOKE_STAGE: ELEVATOR_TRAVEL_FINISHED")
	var first_lift_state: Dictionary = elevator_system.call("get_elevator_state", 0)
	if int(first_lift_state.get("current_floor", -1)) != 1 or bool(first_lift_state.get("moving", true)) or str(first_lift_state.get("door_state", "")) != "open" or not is_equal_approx(float(first_lift_state.get("door_progress", 0.0)), 1.0):
		_fail("A requested lift must travel to the selected floor, stop precisely and open its landing and cabin doors.")
		return
	if not is_equal_approx(float(first_lift_state.get("car_position", Vector3.ZERO).y), 3.8) or not is_equal_approx(float(first_lift_state.get("travel_velocity", -1.0)), 0.0):
		_fail("The passenger car must settle exactly on the selected floor before the doors finish opening.")
		return
	elevator_system.call("_update_floor_selector")
	if not _selector_matches_live_floor(elevator_selector, 1):
		_fail("After arriving at floor 02, only the physical floor 02 button must glow green.")
		return
	# Exercise the live indicator through several intermediate floors in both
	# directions. The highlighted button must follow the car height, never its
	# requested destination, on every sampled physics frame.
	var observed_up_floors: Dictionary = {}
	var up_trip_started := false
	elevator_system.call("request_floor", 0, 4)
	for up_frame in range(900):
		await physics_frame
		elevator_system.call("_update_floor_selector")
		var up_state: Dictionary = elevator_system.call("get_elevator_state", 0)
		if bool(up_state.get("moving", false)):
			up_trip_started = true
			var up_live_floor := int(elevator_selector.get_meta("live_display_floor_index", -1))
			if up_live_floor != int(up_state.get("live_display_floor", -2)) or not _selector_matches_live_floor(elevator_selector, up_live_floor):
				_fail("During upward travel, the green 3D selector button must follow the live car floor rather than the destination.")
				return
			observed_up_floors[up_live_floor] = true
		elif up_trip_started and int(up_state.get("current_floor", -1)) == 4:
			break
	if not up_trip_started or not observed_up_floors.has(1) or not observed_up_floors.has(2) or not observed_up_floors.has(3) or not observed_up_floors.has(4):
		_fail("The upward selector indicator must visibly progress through floors 02, 03, 04 and 05 in real time.")
		return
	var observed_down_floors: Dictionary = {}
	var down_trip_started := false
	elevator_system.call("request_floor", 0, 1)
	for down_frame in range(900):
		await physics_frame
		elevator_system.call("_update_floor_selector")
		var down_state: Dictionary = elevator_system.call("get_elevator_state", 0)
		if bool(down_state.get("moving", false)):
			down_trip_started = true
			var down_live_floor := int(elevator_selector.get_meta("live_display_floor_index", -1))
			if down_live_floor != int(down_state.get("live_display_floor", -2)) or not _selector_matches_live_floor(elevator_selector, down_live_floor):
				_fail("During downward travel, the green 3D selector button must follow the live car floor rather than the destination.")
				return
			observed_down_floors[down_live_floor] = true
		elif down_trip_started and int(down_state.get("current_floor", -1)) == 1:
			break
	if not down_trip_started or not observed_down_floors.has(4) or not observed_down_floors.has(3) or not observed_down_floors.has(2) or not observed_down_floors.has(1):
		_fail("The downward selector indicator must visibly progress through floors 05, 04, 03 and 02 in real time.")
		return
	# Let the normal landing and cabin door animation finish before the existing
	# door-clearance assertions inspect the fully-open leaf positions.
	var returned_floor_doors_open := false
	for down_open_frame in range(90):
		await physics_frame
		var returned_floor_state: Dictionary = elevator_system.call("get_elevator_state", 0)
		if int(returned_floor_state.get("current_floor", -1)) == 1 and str(returned_floor_state.get("door_state", "")) == "open":
			returned_floor_doors_open = true
			break
	if not returned_floor_doors_open:
		_fail("After the live-indicator downward trip, the lift must finish reopening at floor 02.")
		return
	var open_landing_left := landing_door_body.find_child("LandingDoorLeaf_1_F02_1", true, false) as CollisionShape3D
	var open_landing_right := landing_door_body.find_child("LandingDoorLeaf_1_F02_2", true, false) as CollisionShape3D
	var west_car := elevator_system.find_child("ElevatorCabinBody_West", true, false) as AnimatableBody3D
	var open_cabin_left := west_car.find_child("CabinDoorLeafCollision_1", true, false) as CollisionShape3D if west_car != null else null
	var open_cabin_right := west_car.find_child("CabinDoorLeafCollision_2", true, false) as CollisionShape3D if west_car != null else null
	if open_landing_left == null or open_landing_right == null or open_cabin_left == null or open_cabin_right == null:
		_fail("Both landing and cabin sliding door leaves must have live colliders.")
		return
	for opened_leaf in [open_landing_left, open_landing_right, open_cabin_left, open_cabin_right]:
		if opened_leaf.disabled:
			_fail("Lift door collision must remain active throughout the opening animation.")
			return
	if not is_equal_approx(open_landing_left.position.z, -1.30) or not is_equal_approx(open_landing_right.position.z, 1.30) or not is_equal_approx(open_cabin_left.position.z, -1.30) or not is_equal_approx(open_cabin_right.position.z, 1.30):
		_fail("The two landing and cabin door sets must slide apart to create the same clear opening.")
		return
	var lift_test_player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	if lift_test_player == null:
		_fail("The lift safety sensor needs the active player body.")
		return
	var saved_player_position := lift_test_player.global_position
	var lift_door_local_x := float(elevator_system.call("_get_door_target_x", -1.0))
	lift_test_player.global_position = elevator_system.to_global(Vector3(lift_door_local_x, 3.8, 0.0))
	elevator_system.call("request_floor", 0, 2)
	elevator_system.call("_update_elevator", 0, 1.0 / 60.0)
	var obstruction_state: Dictionary = elevator_system.call("get_elevator_state", 0)
	lift_test_player.global_position = saved_player_position
	if bool(obstruction_state.get("moving", true)) or str(obstruction_state.get("door_state", "")) != "opening":
		_fail("The lift must reopen its doors and remain stationary when a player obstructs the doorway.")
		return
	elevator_system.call("request_floor", 0, 2)
	for interlock_frame in range(3):
		await physics_frame
	print("TFSMOKE_STAGE: DOOR_INTERLOCK_FINISHED")
	var interlock_state: Dictionary = elevator_system.call("get_elevator_state", 0)
	if bool(interlock_state.get("moving", false)) or str(interlock_state.get("door_state", "")) != "closing":
		_fail("A passenger lift must close both door sets fully before the car starts moving.")
		return


	var game_file := FileAccess.open("res://scripts/digitalworld_game.gd", FileAccess.READ)
	if game_file == null:
		_fail("The main game router could not be inspected.")
		return
	var game_source := game_file.get_as_text()
	game_file.close()

	var factory_script_file := FileAccess.open("res://scripts/world/building_runtime.gd", FileAccess.READ)
	if factory_script_file == null:
		_fail("The Test Factory source could not be inspected for collision regressions.")
		return
	var factory_source := factory_script_file.get_as_text()
	factory_script_file.close()
	if (
		factory_source.contains("PopCeilingBuilder")
		or factory_source.contains("POP_SUSPENDED_CEILING")
		or factory_source.contains("func _append_pop_ceiling_design_geometry(")
		or not factory_source.contains("func _append_flat_ceiling_geometry(")
		or not factory_source.contains("func _append_three_tier_raised_ceiling_frame(")
		or not factory_source.contains("RAISED_CEILING_FRAME_INNER_DROP_METRES")
		or not factory_source.contains("var flat_ceiling_geometry := SurfaceTool.new()")
		or not factory_source.contains("var raised_ceiling_geometry := SurfaceTool.new()")
		or not factory_source.contains("raised_geometry: SurfaceTool")
		or not factory_source.contains("const PARTITION_HEIGHT := FLOOR_WALL_HEIGHT + FLOOR_BASE_EMBED_DEPTH")
		or not factory_source.contains("CEILING_WALL_JOIN_OVERLAP_METRES")
		or not factory_source.contains("var combined_interior_mesh := ArrayMesh.new()")
		or not factory_source.contains("wall_ceiling_merged_mesh")
		or not factory_source.contains("partition_top_joins_flat_ceiling")
	):
		_fail("The factory must keep the natural dark-white soffit and near-white raised POP features on separate surfaces in one lightweight mesh, with no separate POP node.")
		return
	if not factory_source.contains("WINDOW_OPENING_COUNT := 181") or not factory_source.contains("func _get_room_window_centers_for_floor") or not factory_source.contains("var rear_windows: Array = _get_room_window_centers_for_floor(floor_index, false)") or not factory_source.contains("var front_windows: Array = _get_room_window_centers_for_floor(floor_index, true)") or not factory_source.contains("func _get_short_elevation_window_centers_for_floor") or not factory_source.contains("var left_end_wall_windows := _get_short_elevation_window_centers_for_floor(floor_index, -building_size.x * 0.5)") or not factory_source.contains("var right_end_wall_windows := _get_short_elevation_window_centers_for_floor(floor_index, building_size.x * 0.5)") or not factory_source.contains("func _is_window_opening_room_owned") or not factory_source.contains("func _get_short_elevation_window_centers"):
		_fail("Both short elevations must cut only room-owned openings that have matching window records; obsolete exterior elevator-door cut-outs must stay closed.")
		return
	if factory_source.count("_append_generated_window_frames(window_frame_geometry, unit_box, 1,") != 2:
		_fail("Both short-elevation window frames must be generated through the shared room-aligned frame system.")
		return
	var elevator_script_file := FileAccess.open("res://scripts/world/building_elevator_system.gd", FileAccess.READ)
	if elevator_script_file == null:
		_fail("The passenger elevator controller script is missing.")
		return
	var elevator_source := elevator_script_file.get_as_text()
	elevator_script_file.close()
	if not elevator_source.contains("func request_floor(") or not elevator_source.contains("func _configure_travel(") or not elevator_source.contains("_is_doorway_obstructed") or not elevator_source.contains("sync_to_physics = true") or not elevator_source.contains("travel_curve_profile"):
		_fail("The elevator controller must contain selectable floors, smooth car travel, synced physics and door obstruction protection.")
		return
	if (
		not factory_source.contains("shell_collision_geometry.append_from(base_mesh, 0, Transform3D.IDENTITY)")
		or not factory_source.contains("shell_collision_geometry.append_from(window_frame_mesh, 0, Transform3D.IDENTITY)")
		or not factory_source.contains("shell_collision_geometry.append_from(skyscraper_curtainwall_mesh, 0, Transform3D.IDENTITY)")
		or not factory_source.contains("interior_collision_geometry.append_from(room_floor_mesh, 0, Transform3D.IDENTITY)")
		or not factory_source.contains("interior_collision_geometry.append_from(corridor_floor_mesh, 0, Transform3D.IDENTITY)")
		or not factory_source.contains("interior_collision_geometry.append_from(interior_wall_mesh, 0, Transform3D.IDENTITY)")
		or not factory_source.contains("func _add_stair_ramp_collision(")
		or factory_source.contains("shell_collision_geometry.append_from(combined_mesh, 0, Transform3D.IDENTITY)")
		or factory_source.contains("shell_collision_geometry.append_from(glazing_collision_mesh, 0, Transform3D.IDENTITY)")
	):
		_fail("The continuous building-body and standard curtain-wall collision must remain, together with the original ramp-based stair collision; entrance infills must not use duplicate colliders.")
		return

	if game_source.contains("LandingTestFactoryButton") or game_source.contains("TEST_FACTORY_SCENE_PATH") or game_source.contains("func _open_test_factory() -> void:"):
		_fail("The standalone Test Factory destination must be retired; building design must flow into the campus.")
		return
	if not game_source.contains("func _open_company_campus() -> void:") and not game_source.contains("COMPANY_CAMPUS_SCENE_PATH"):
		_fail("The production campus destination must remain available after retiring Test Factory.")
		return
	if game_source.contains("building_factory"):
		_fail("The retired Building Factory must have no remaining main-router references.")
		return

	if not bool(factory.get_meta("test_factory", false)):
		_fail("The scene is not identified as Test Factory.")
		return
	if bool(factory.get_meta("account_required", true)) or bool(factory.get_meta("login_required", true)):
		_fail("Test Factory must be accessible without login.")
		return
	if int(factory.get_meta("textures_used", -1)) != 4 or int(factory.get_meta("material_texture_count", -1)) != 4:
		_fail("The factory must share one exterior concrete, one floor tile, one interior plaster and one premium ceiling texture.")
		return
	if int(factory.get_meta("furniture_count", -1)) != 0 or int(factory.get_meta("imported_mesh_count", -1)) != 0:
		_fail("Test Factory must contain no furniture or imported meshes.")
		return

	var map_size: Vector2 = factory.get_meta("map_dimensions_metres")
	if not map_size.is_equal_approx(Vector2(94.0, 69.0)):
		_fail("The Test Factory worksite dimensions are incorrect.")
		return
	var floor_mesh := factory.find_child("TestFactoryWorksiteFloor", true, false) as MeshInstance3D
	if floor_mesh == null or not floor_mesh.mesh is ArrayMesh:
		_fail("Test Factory needs its one combined perimeter-ground mesh.")
		return
	if floor_mesh.mesh.get_surface_count() != 1 or int(floor_mesh.get_meta("ground_section_count", -1)) != 4:
		_fail("The four exterior ground strips must share one render surface.")
		return
	if not bool(floor_mesh.get_meta("building_footprint_excluded", false)):
		_fail("Exterior ground must leave the complete building footprint empty.")
		return
	var ground_faces := floor_mesh.mesh.get_faces()
	if ground_faces.is_empty():
		_fail("The exterior perimeter ground mesh must contain real geometry.")
		return
	for face_index in range(0, ground_faces.size(), 3):
		var face_center := (ground_faces[face_index] + ground_faces[face_index + 1] + ground_faces[face_index + 2]) / 3.0
		if absf(face_center.x) < 24.0 and absf(face_center.z) < 16.0:
			_fail("The green exterior ground must not overlap the first-floor white slab.")
			return
	var ground_body := factory.find_child("TestFactoryGroundCollider", true, false) as StaticBody3D
	if ground_body == null:
		_fail("The exterior ground must retain physical collision outside the building.")
		return
	var ground_collision_count := 0
	for ground_child in ground_body.get_children():
		if ground_child is CollisionShape3D and ground_child.shape is BoxShape3D:
			ground_collision_count += 1
	if ground_collision_count != 4:
		_fail("Ground collision must use four perimeter regions and leave the building footprint clear.")
		return
	var floor_material := floor_mesh.material_override as StandardMaterial3D
	if floor_material == null or floor_material.albedo_texture != null:
		_fail("The test floor must not use a texture.")
		return
	if floor_material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		_fail("The ground must respond to the new sky and sunlight so it reads as a real surface.")
		return

	var world_environment := factory.find_child("TestFactoryWorldEnvironment", true, false) as WorldEnvironment
	var sun := factory.find_child("TestFactorySun", true, false) as DirectionalLight3D
	var approach := factory.find_child("TestFactoryEntranceApproach", true, false) as MeshInstance3D
	if world_environment == null or world_environment.environment == null or sun == null or approach == null:
		_fail("Stage 2.1 must include a sky environment, sunlight and a grounded entrance approach.")
		return
	if world_environment.environment.background_mode != Environment.BG_SKY or world_environment.environment.sky == null:
		_fail("Test Factory must render a visible sky and horizon.")
		return
	if sun.shadow_enabled:
		_fail("The Stage 2.1 sun must not introduce real-time shadow cost.")
		return
	if approach.mesh == null or not approach.mesh is PlaneMesh:
		_fail("The entrance approach must remain a simple flat ground reference.")
		return
	if factory.find_child("EntranceApproachGuide_Left", true, false) == null or factory.find_child("EntranceApproachGuide_Right", true, false) == null:
		_fail("The entrance approach needs visible spatial guide markings.")
		return
	if int(factory.get_meta("environment_texture_count", -1)) != 0:
		_fail("Stage 2.1 must use procedural sky and material colours, not environment textures.")
		return

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	var building_visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var building_collision := factory.find_child("TestBuildingCollision", true, false) as StaticBody3D
	var collision_shape := factory.find_child("TestBuildingCollisionShape", true, false) as CollisionShape3D
	if building == null or building_visual == null or building_collision == null or collision_shape == null:
		_fail("The plain white building mesh or its shared static collision is missing.")
		return
	var merged_wall_ceiling := building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	if merged_wall_ceiling == null or merged_wall_ceiling.mesh == null or merged_wall_ceiling.mesh.get_surface_count() != 3 or not bool(merged_wall_ceiling.get_meta("wall_ceiling_merged_mesh", false)) or not bool(merged_wall_ceiling.get_meta("partition_top_joins_flat_ceiling", false)):
		_fail("The flat ceiling and full-height partitions must share the combined interior mesh.")
		return
	var building_size: Vector2 = building.get_meta("footprint_metres")
	if not building_size.is_equal_approx(Vector2(48.0, 32.0)):
		_fail("The raw building footprint must remain 48 × 32 metres.")
		return
	if int(building.get_meta("floor_count", -1)) != 10:
		_fail("The UL6 Security Building shell must contain ten floors.")
		return

	# The ceiling rebuild deliberately removes the slab underside from the render
	# mesh. Prove that the separate walkable floor supports remain in physics.
	var expected_floor_collision_count := 174
	var actual_floor_collision_count := 0
	for collision_child in building_collision.get_children():
		if collision_child is CollisionShape3D and collision_child.name.begins_with("FloorPlateCollision_Floor"):
			actual_floor_collision_count += 1
	if actual_floor_collision_count != expected_floor_collision_count:
		_fail("The integrated floor system must retain 174 dedicated walkable slab collision regions around the internal elevator and staircase cores; found %d." % actual_floor_collision_count)
		return
	if int(building.get_meta("floor_plate_collision_shape_count", -1)) != expected_floor_collision_count:
		_fail("The building must report the same verified walkable floor collider count as its shared physics body.")
		return

	await physics_frame
	var physics_space_state := factory.get_world_3d().direct_space_state
	var floor_probe_regions := [
		Vector2(-building_size.x * 0.30, -building_size.y * 0.25),
		Vector2(0.0, 0.0),
		Vector2(building_size.x * 0.30, building_size.y * 0.25)
	]
	for floor_index in range(10):
		var floor_local_y := float(floor_index) * 3.8
		for region_index in range(floor_probe_regions.size()):
			var probe_xz: Vector2 = floor_probe_regions[region_index]
			var ray_from := building.to_global(Vector3(probe_xz.x, floor_local_y + 0.35, probe_xz.y))
			var ray_to := building.to_global(Vector3(probe_xz.x, floor_local_y - 0.15, probe_xz.y))
			var floor_query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
			var floor_hit := physics_space_state.intersect_ray(floor_query)
			if floor_hit.is_empty() or floor_hit.get("collider") != building_collision:
				_fail("The player must have a physical floor beneath walkable region %d on building floor %d; falling through the building is not allowed." % [region_index + 1, floor_index + 1])
				return
	if not is_equal_approx(float(building.get_meta("total_height_metres", -1.0)), 38.0):
		_fail("The ten-floor building height must be 38 metres.")
		return
	if int(building.get_meta("rooms_per_floor", -1)) != 12 or int(building.get_meta("first_floor_room_count", -1)) != 12 or int(building.get_meta("total_room_shells", -1)) != 120:
		_fail("The entrance-side pair must be one room on floor one, with all other rooms unchanged (120 total).")
		return
	if int(building.get_meta("merged_entrance_room_count", -1)) != 1 or not bool(building.get_meta("merged_entrance_room_partition_removed", false)):
		_fail("The two central rooms immediately behind the main entrance must be merged.")
		return
	if not is_equal_approx(float(building.get_meta("merged_entrance_room_width_metres", 0.0)), 47.6 * 2.0 / 6.0):
		_fail("The merged entrance room must span the width of the two original central rooms.")
		return
	var reported_maximum_rooms := int(building.get_meta("maximum_supported_rooms_per_floor", -1))
	var calculated_maximum_rooms := int(factory.call("get_max_supported_rooms_per_floor"))
	if (
		not bool(building.get_meta("room_dimensions_auto_calculated", false))
		or str(building.get_meta("room_sizing_mode", "")) != "automatic_from_building_width_depth_and_selected_room_count"
		or calculated_maximum_rooms < 12
		or reported_maximum_rooms != calculated_maximum_rooms
	):
		_fail("The current footprint must derive each room's dimensions from the building footprint and selected room count, without a fixed room-size setting. Auto=%s; sizing_mode=%s; reported_max=%d; calculated_max=%d; footprint=%s; elevators=%d; stairs=%d." % [
			str(building.get_meta("room_dimensions_auto_calculated", false)),
			str(building.get_meta("room_sizing_mode", "")),
			reported_maximum_rooms, calculated_maximum_rooms,
			str(building.get_meta("footprint_metres", Vector2.ZERO)),
			int(factory.get("elevator_count")),
			int(factory.get("staircase_count"))
		])
		return
	var calculated_widths: Array = building.get_meta("calculated_room_widths_metres", [])
	if calculated_widths.size() != 120 or int(building.get_meta("calculated_room_width_count", -1)) != 120 or not is_equal_approx(float(building.get_meta("calculated_room_depth_metres", 0.0)), 14.2):
		_fail("Every generated room must receive a width from the selected floor plan and a depth derived from the building depth.")
		return
	var smallest_room_width := INF
	var largest_room_width := 0.0
	for room_width_value in calculated_widths:
		smallest_room_width = minf(smallest_room_width, float(room_width_value))
		largest_room_width = maxf(largest_room_width, float(room_width_value))
	if smallest_room_width <= 3.4 or largest_room_width <= smallest_room_width:
		_fail("Room widths must be calculated from the footprint and count, including the proportional entrance lobby bay.")
		return
	var saved_room_count := int(factory.get("rooms_per_floor"))
	factory.set("rooms_per_floor", 27)
	factory.call("_sync_floor_count_derived_values")
	var clamped_capacity_room_count := int(factory.get("rooms_per_floor"))
	if clamped_capacity_room_count != int(building.get_meta("maximum_supported_rooms_per_floor", -1)):
		_fail("Room-count changes must clamp to the calculated footprint capacity before laying out the entrance.")
		return
	var maximum_capacity_lobby_width := 0.0
	var maximum_capacity_front_layout: Array = factory.call("_get_room_layout_for_floor", 0, true)
	for maximum_capacity_room in maximum_capacity_front_layout:
		if bool(maximum_capacity_room.get("is_main_lobby", false)):
			maximum_capacity_lobby_width = float(maximum_capacity_room.get("right_x", 0.0)) - float(maximum_capacity_room.get("left_x", 0.0))
			break
	var maximum_capacity_entry_width := float(factory.call("_get_front_entry_door_width"))
	factory.set("rooms_per_floor", saved_room_count)
	factory.call("_sync_floor_count_derived_values")
	if maximum_capacity_lobby_width <= 0.0 or maximum_capacity_entry_width > maximum_capacity_lobby_width - 0.29 or maximum_capacity_entry_width < 4.8:
		_fail("At maximum room capacity, the entrance opening must adapt to its own lobby bay and preserve both structural piers. Rooms=%d; reported_max=%d; lobby_width=%.3f m; entry_width=%.3f m; front_rooms=%d." % [
			clamped_capacity_room_count,
			int(building.get_meta("maximum_supported_rooms_per_floor", -1)),
			maximum_capacity_lobby_width,
			maximum_capacity_entry_width,
			maximum_capacity_front_layout.size()
		])
		return
	if int(building.get_meta("window_opening_count", -1)) != 181 or not bool(building.get_meta("window_room_ownership_enforced", false)) or int(building.get_meta("window_room_owner_count", -1)) != 120 or not bool(building.get_meta("window_room_coverage_complete", false)) or int(building.get_meta("window_room_minimum_windows_per_room", 0)) < 1:
		_fail("Every one of the 120 actual rooms must own at least one room-aligned facade window.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_center_x", -999.0)), 0.0):
		_fail("The ground-floor entrance must align with the player spawn path.")
		return
	if int(building.get_meta("texture_count", -1)) != 4 or int(building.get_meta("furniture_count", -1)) != 0:
		_fail("The four shared architectural textures must be present while the building remains unfurnished.")
		return
	if building_visual.mesh == null or building_visual.mesh.get_surface_count() != 3:
		_fail("The continuous exterior shell, structural graphite and room-facing perimeter finish must share the combined building mesh.")
		return
	var interior_floors := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	var interior_walls := building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	var interior_ceilings := interior_walls
	if interior_floors == null or interior_walls == null or building.find_child("TestBuildingInteriorCeilings", true, false) != null:
		_fail("Stage 4.1 must provide a floor mesh and one shared wall/flat-ceiling mesh without a separate ceiling object.")
		return
	for surface_mesh in [interior_floors, interior_walls]:
		var expected_surface_count := 6 if surface_mesh == interior_floors else 3
		if surface_mesh.mesh == null or surface_mesh.mesh.get_surface_count() != expected_surface_count:
			_fail("The floor finish mesh must retain six surfaces and the merged walls, flat ceiling and raised POP finish must use three surfaces.")
			return
		if surface_mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or surface_mesh.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
			_fail("Interior wall and ceiling finish meshes must not introduce shadow or GI rendering cost.")
			return
	if int(interior_walls.get_meta("texture_count", -1)) != 2 or int(interior_walls.get_meta("ceiling_texture_count", -1)) != 1:
		_fail("The merged interior mesh must retain separate wall and ceiling finish materials.")
		return
	var flat_ceiling_material := interior_walls.get_surface_override_material(1) as StandardMaterial3D
	var raised_ceiling_feature_material := interior_walls.get_surface_override_material(2) as StandardMaterial3D
	if flat_ceiling_material == null or raised_ceiling_feature_material == null or not flat_ceiling_material.albedo_color.is_equal_approx(Color("#EAE9E5")) or not raised_ceiling_feature_material.albedo_color.is_equal_approx(Color("#FAFAF7")):
		_fail("The flat ceiling must use natural dark white and raised POP details must use a separate near-pure-white finish.")
		return
	if not bool(interior_walls.get_meta("wall_ceiling_merged_mesh", false)) or not bool(interior_walls.get_meta("flat_ceiling_integrated", false)) or not bool(interior_walls.get_meta("partition_top_joins_flat_ceiling", false)) or absf(float(interior_walls.get_meta("partition_top_clearance_to_flat_ceiling_metres", INF))) > 0.0001:
		_fail("All partitions must reach the flat ceiling plane without a visible head gap.")
		return
	if int(interior_walls.get_meta("ceiling_floor_count", -1)) != 10 or not is_equal_approx(float(interior_walls.get_meta("ceiling_plane_y_metres", -1.0)), float(building.get_meta("floor_to_floor_height_metres", 0.0)) - float(building.get_meta("floor_slab_thickness_metres", 0.0))):
		_fail("The flat ceiling must cover all ten floors at the structural slab underside.")
		return
	if (
		int(interior_walls.get_meta("raised_ceiling_frame_tier_count", -1)) != 3
		or int(interior_walls.get_meta("raised_ceiling_frame_room_count", -1)) <= 0
		or int(interior_walls.get_meta("raised_ceiling_frame_corridor_module_count", -1)) != 80
		or not bool(interior_walls.get_meta("raised_ceiling_frame_geometry_in_shared_mesh", false))
		or bool(interior_walls.get_meta("ceiling_pure_white", true))
		or str(interior_walls.get_meta("ceiling_material_color", "")) != "#EAE9E5"
		or int(interior_walls.get_meta("raised_ceiling_feature_surface_index", -1)) != 2
		or str(interior_walls.get_meta("raised_ceiling_feature_material_color", "")) != "#FAFAF7"
		or not bool(interior_walls.get_meta("raised_ceiling_features_near_pure_white", false))
		or int(building.get_meta("raised_ceiling_frame_room_count", -1)) <= 0
		or int(building.get_meta("raised_ceiling_frame_corridor_module_count", -1)) != 80
		or not bool(building.get_meta("raised_ceiling_frame_geometry_in_shared_mesh", false))
	):
		_fail("Every floor must use three raised ceiling tiers in the shared mesh, with room and corridor coverage and a separate natural-white/near-white finish.")
		return
	if not bool(interior_walls.get_meta("wall_ceiling_merged_mesh", false)) or not bool(interior_walls.get_meta("flat_ceiling_integrated", false)):
		_fail("Raised ceiling details must not detach the continuous ceiling from the full-height wall mesh.")
		return
	if interior_floors.mesh.get_surface_count() != 6 or int(interior_floors.get_meta("texture_count", -1)) != 2 or int(interior_floors.get_meta("floor_zone_surface_count", -1)) != 3:
		_fail("Stage 5.3 must group room, corridor and stair finishes into three surfaces on the existing floor mesh.")
		return
	if _surface_has_downward_horizontal_faces(interior_floors.mesh, 0) or _surface_has_downward_horizontal_faces(interior_floors.mesh, 1):
		_fail("Structural floor slabs must not retain downward-facing underside polygons in the walkable floor mesh.")
		return
	if interior_floors.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or interior_floors.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("Textured floor surfaces must not introduce shadow or GI rendering cost.")
		return
	if int(interior_floors.get_meta("floor_plate_count", -1)) != 10 or int(interior_walls.get_meta("floor_count", -1)) != 10:
		_fail("The shared floor and wall/ceiling finish meshes must span all ten floors.")
		return
	if not bool(interior_walls.get_meta("combined_partition_mesh", false)):
		_fail("All room partitions must remain in one shared interior-wall mesh.")
		return

	var ceiling_surface_arrays: Array = interior_walls.mesh.surface_get_arrays(1)
	var ceiling_vertices := ceiling_surface_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var ceiling_normals := ceiling_surface_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	if ceiling_vertices.is_empty() or ceiling_normals.size() != ceiling_vertices.size():
		_fail("The merged ceiling surface must contain flat geometry with complete vertex normals.")
		return
	if ceiling_vertices.size() > 280000:
		_fail("The ten-floor flat ceiling exceeded its mobile geometry budget of 280,000 vertices.")
		return
	var expected_flat_ceiling_levels: Dictionary = {}
	var flat_plane_vertex_counts: Dictionary = {}
	var flat_plane_downward_counts: Dictionary = {}
	var floor_spacing := float(building.get_meta("floor_to_floor_height_metres", 3.8))
	var first_ceiling_y := float(interior_walls.get_meta("ceiling_plane_y_metres", 3.6))
	for vertex_index in range(ceiling_vertices.size()):
		var ceiling_vertex := ceiling_vertices[vertex_index]
		if absf(ceiling_vertex.x) > building_size.x * 0.5 + 0.02 or absf(ceiling_vertex.z) > building_size.y * 0.5 + 0.02:
			_fail("Flat ceiling geometry must remain inside the structural building footprint.")
			return
		# Raised plaster rings and recessed panels deliberately add lower and
		# slightly embedded vertices. Validate the actual continuous soffit at
		# the slab underside separately from those decorative tier surfaces.
		var candidate_floor := roundi((ceiling_vertex.y - first_ceiling_y) / floor_spacing)
		if candidate_floor < 0 or candidate_floor >= int(building.get_meta("floor_count", 0)):
			continue
		var expected_plane_y := first_ceiling_y + float(candidate_floor) * floor_spacing
		# Raised-frame tops intentionally overlap the soffit by 2 mm to close
		# joins. Keep a 1 mm measurement margin without relaxing the slab datum.
		if absf(ceiling_vertex.y - expected_plane_y) > CEILING_PLANE_JOIN_TOLERANCE_METRES:
			continue
		expected_flat_ceiling_levels[candidate_floor] = true
		flat_plane_vertex_counts[candidate_floor] = int(flat_plane_vertex_counts.get(candidate_floor, 0)) + 1
		if ceiling_normals[vertex_index].y < -0.99:
			flat_plane_downward_counts[candidate_floor] = int(flat_plane_downward_counts.get(candidate_floor, 0)) + 1
	if expected_flat_ceiling_levels.size() != 10:
		var ceiling_y_samples: Dictionary = {}
		var minimum_ceiling_y := INF
		var maximum_ceiling_y := -INF
		for ceiling_vertex in ceiling_vertices:
			minimum_ceiling_y = minf(minimum_ceiling_y, ceiling_vertex.y)
			maximum_ceiling_y = maxf(maximum_ceiling_y, ceiling_vertex.y)
			if absf(ceiling_vertex.y - first_ceiling_y) <= 0.10:
				ceiling_y_samples[snappedf(ceiling_vertex.y, 0.001)] = true
		_fail("The combined mesh must retain a separate flat soffit plane on all ten floors. Detected %d planes; expected base Y %.3f and spacing %.3f; nearby Y values %s; overall Y range %.3f..%.3f." % [
			expected_flat_ceiling_levels.size(), first_ceiling_y, floor_spacing,
			str(ceiling_y_samples.keys()), minimum_ceiling_y, maximum_ceiling_y
		])
		return
	for ceiling_floor_index in range(10):
		var floor_vertex_count := int(flat_plane_vertex_counts.get(ceiling_floor_index, 0))
		var floor_downward_count := int(flat_plane_downward_counts.get(ceiling_floor_index, 0))
		if floor_vertex_count < 4 or floor_downward_count < 4:
			var floor_vertex_samples: Array[String] = []
			for sample_index in range(ceiling_vertices.size()):
				var sample_vertex := ceiling_vertices[sample_index]
				var sample_floor := roundi((sample_vertex.y - first_ceiling_y) / floor_spacing)
				var sample_plane_y := first_ceiling_y + float(sample_floor) * floor_spacing
				if sample_floor == ceiling_floor_index and absf(sample_vertex.y - sample_plane_y) <= CEILING_PLANE_JOIN_TOLERANCE_METRES:
					floor_vertex_samples.append("p=%s n=%s" % [str(sample_vertex), str(ceiling_normals[sample_index])])
					if floor_vertex_samples.size() >= 6:
						break
			_fail("Floor %d is missing the continuous downward-facing flat ceiling plane. Nearby vertices=%d downward=%d samples=%s" % [
				ceiling_floor_index + 1, floor_vertex_count, floor_downward_count, str(floor_vertex_samples)
			])
			return
	var ceiling_indices := ceiling_surface_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var ceiling_face_index_count := ceiling_indices.size() if not ceiling_indices.is_empty() else ceiling_vertices.size()
	var stair_void_bounds: Rect2 = building.get_meta("stair_opening_clearance_rect_xz", Rect2())
	for face_index in range(0, ceiling_face_index_count, 3):
		var index_a := int(ceiling_indices[face_index]) if not ceiling_indices.is_empty() else face_index
		var index_b := int(ceiling_indices[face_index + 1]) if not ceiling_indices.is_empty() else face_index + 1
		var index_c := int(ceiling_indices[face_index + 2]) if not ceiling_indices.is_empty() else face_index + 2
		var face_center := (ceiling_vertices[index_a] + ceiling_vertices[index_b] + ceiling_vertices[index_c]) / 3.0
		if face_center.y < 35.0 and stair_void_bounds.has_point(Vector2(face_center.x, face_center.z)):
			_fail("The flat ceiling must preserve the real stairwell opening on upper floors.")
			return
	var generated_window_records: Array = factory.get("window_data")
	for window_index_a in range(generated_window_records.size()):
		var window_a: Dictionary = generated_window_records[window_index_a]
		if int(window_a.get("axis", -1)) == 0 and int(window_a.get("floor_index", -1)) == 0 and str(window_a.get("elevation", "")) == "front":
			if absf(float(window_a.get("center_along_wall", 0.0))) < (3.2 + 7.2) * 0.5 + 0.12:
				_fail("Ground-floor lobby windows must keep the full entry-door clearance.")
				return
		for window_index_b in range(window_index_a + 1, generated_window_records.size()):
			var window_b: Dictionary = generated_window_records[window_index_b]
			if (
				int(window_a.get("floor_index", -1)) == int(window_b.get("floor_index", -1))
				and int(window_a.get("axis", -1)) == int(window_b.get("axis", -1))
				and is_equal_approx(float(window_a.get("fixed_wall_position", 0.0)), float(window_b.get("fixed_wall_position", 0.0)))
				and absf(float(window_a.get("center_along_wall", 0.0)) - float(window_b.get("center_along_wall", 0.0))) < 3.23
			):
				_fail("Two windows must never overlap on the same wall and floor.")
				return
	if interior_floors.mesh == null or interior_floors.mesh.get_surface_count() != 6 or int(interior_floors.get_meta("texture_count", -1)) != 2 or int(interior_floors.get_meta("floor_zone_surface_count", -1)) != 3:
		_fail("Stage 5.3 must group room, corridor and stair finishes into three surfaces on the existing floor mesh.")
		return
	if interior_floors.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or interior_floors.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("Textured floor surfaces must not introduce shadow or GI rendering cost.")
		return
	var interior_wall_material := interior_walls.get_surface_override_material(0) as StandardMaterial3D
	var interior_ceiling_material := interior_ceilings.get_surface_override_material(1) as StandardMaterial3D
	if str(interior_floors.get_meta("floor_design", "")) != "Square Grid" or str(interior_floors.get_meta("floor_color", "")) != "#C9C6BD":
		_fail("The Test Factory must start with the Building Engine's default Square Grid design and neutral floor color.")
		return
	var floor_structure_material := interior_floors.get_surface_override_material(0) as StandardMaterial3D
	var floor_corridor_structure_material := interior_floors.get_surface_override_material(1) as StandardMaterial3D
	var room_floor_material := interior_floors.get_surface_override_material(2) as ShaderMaterial
	var corridor_floor_material := interior_floors.get_surface_override_material(3) as ShaderMaterial
	var stair_floor_material := interior_floors.get_surface_override_material(4) as ShaderMaterial
	if floor_structure_material == null or floor_corridor_structure_material == null or room_floor_material == null or corridor_floor_material == null or stair_floor_material == null or interior_wall_material == null or interior_ceiling_material == null:
		_fail("Structural slabs, all patterned walking surfaces, walls and ceilings must have assigned materials.")
		return
	if floor_structure_material != floor_corridor_structure_material or floor_structure_material.albedo_texture != null or floor_structure_material.albedo_color != Color("#C9C6BD"):
		_fail("Structural slab faces must share the selected solid color and must not receive a pattern texture.")
		return
	var floor_tile_texture := room_floor_material.get_shader_parameter("floor_pattern_texture") as Texture2D
	if floor_tile_texture == null or corridor_floor_material.get_shader_parameter("floor_pattern_texture") != floor_tile_texture or stair_floor_material.get_shader_parameter("floor_pattern_texture") != floor_tile_texture:
		_fail("Room, corridor and stair walking tops must reuse one identical selected-design texture.")
		return
	if room_floor_material.get_shader_parameter("floor_base_color") != Color("#C9C6BD") or corridor_floor_material.get_shader_parameter("floor_base_color") != Color("#C9C6BD") or stair_floor_material.get_shader_parameter("floor_base_color") != Color("#C9C6BD"):
		_fail("Every patterned walking surface must retain the selected floor color independently of its grout contrast.")
		return
	if not is_equal_approx(float(room_floor_material.get_shader_parameter("surface_roughness")), 0.84) or not is_equal_approx(float(corridor_floor_material.get_shader_parameter("surface_roughness")), 0.72) or not is_equal_approx(float(stair_floor_material.get_shader_parameter("surface_roughness")), 0.82):
		_fail("Room, corridor and stair finishes must retain the existing finish profiles.")
		return
	var expected_floor_uv_scale := Vector2(1.25, 1.25)
	for tile_material in [room_floor_material, corridor_floor_material, stair_floor_material]:
		if tile_material.shader == null or tile_material.shader != room_floor_material.shader or tile_material.get_shader_parameter("tile_uv_scale") != expected_floor_uv_scale:
			_fail("Every patterned surface must use the shared contrast-aware shader and consistent 0.8 m building-space mapping.")
			return
	if not room_floor_material.shader.code.contains("dark_floor_mix") or not room_floor_material.shader.code.contains("light_floor_mix") or not room_floor_material.shader.code.contains("grout_mask"):
		_fail("The floor shader must independently adapt grout contrast for both dark and light tile colours.")
		return
	var dark_floor_test_material := factory.call("_create_stage_5_3_floor_material", Color("#121820"), 0.84) as ShaderMaterial
	var light_floor_test_material := factory.call("_create_stage_5_3_floor_material", Color("#E8E4DA"), 0.84) as ShaderMaterial
	if dark_floor_test_material == null or light_floor_test_material == null or dark_floor_test_material.get_shader_parameter("floor_base_color") != Color("#121820") or light_floor_test_material.get_shader_parameter("floor_base_color") != Color("#E8E4DA"):
		_fail("Dark and light floor colours must remain unchanged while the shader adjusts only their grout contrast.")
		return
	var floor_tile_image := floor_tile_texture.get_image() if floor_tile_texture != null else null
	if floor_tile_image == null or floor_tile_image.get_width() != 256 or floor_tile_image.get_height() != 256 or floor_tile_image.get_format() != Image.FORMAT_L8 or floor_tile_image.get_mipmap_count() <= 0:
		_fail("Large-format flooring must use a compact 256×256 luminance tile map with mipmaps.")
		return
	if interior_floors.material_override != null or int(interior_floors.get_meta("floor_plate_count", -1)) != 10 or int(interior_floors.get_meta("room_floor_zone_count", -1)) != 20 or int(interior_floors.get_meta("corridor_floor_zone_count", -1)) != 10 or int(interior_floors.get_meta("structural_surface_count", -1)) != 2 or interior_floors.get_meta("pattern_surface_indices") != [2, 3] or not bool(interior_floors.get_meta("floor_pattern_repeat_enabled", false)) or not is_equal_approx(float(interior_floors.get_meta("floor_tile_size_metres", -1.0)), 0.8) or not is_equal_approx(float(interior_floors.get_meta("grout_width_metres", -1.0)), 0.0094):
		_fail("Room and corridor floors must cover their interior zones with 0.8 m square tiles and subtle grout; the internal stair finish stays in its dedicated stairwell room.")
		return
	if room_floor_material == corridor_floor_material:
		_fail("Room and corridor zones must not share the same finish material.")
		return
	if factory.call("_create_stage_5_3_floor_material", Color("#C9C6BD"), 0.84) != room_floor_material or factory.call("_create_stage_5_3_floor_material", Color("#C9C6BD"), 0.72) != corridor_floor_material or factory.call("_create_stage_5_3_floor_material", Color("#C9C6BD"), 0.82) != stair_floor_material:
		_fail("Stage 5.7 must reuse the cached room, corridor and stair finish material resources.")
		return
	for surface_index in [2, 3]:
		var floor_arrays: Array = interior_floors.mesh.surface_get_arrays(surface_index)
		var floor_vertices: PackedVector3Array = floor_arrays[Mesh.ARRAY_VERTEX]
		var floor_normals: PackedVector3Array = floor_arrays[Mesh.ARRAY_NORMAL]
		var floor_uvs: PackedVector2Array = floor_arrays[Mesh.ARRAY_TEX_UV]
		if floor_vertices.is_empty() or floor_normals.size() != floor_vertices.size() or floor_uvs.size() != floor_vertices.size():
			_fail("Every patterned floor region must contain complete surface geometry, normals and UVs.")
			return
		for vertex_index in range(floor_vertices.size()):
			if absf(floor_normals[vertex_index].y) < 0.999 or not floor_uvs[vertex_index].is_equal_approx(Vector2(floor_vertices[vertex_index].x, floor_vertices[vertex_index].z)):
				_fail("Every pattern surface must stay horizontal and use the shared building-local XZ UV coordinates.")
				return
	var room_top_arrays: Array = interior_floors.mesh.surface_get_arrays(2)
	var room_top_vertices: PackedVector3Array = room_top_arrays[Mesh.ARRAY_VERTEX]
	var corridor_top_arrays: Array = interior_floors.mesh.surface_get_arrays(3)
	var corridor_top_vertices: PackedVector3Array = corridor_top_arrays[Mesh.ARRAY_VERTEX]
	if room_top_vertices.is_empty() or corridor_top_vertices.is_empty():
		_fail("The selected floor design must cover both room rows and the complete central corridor.")
		return
	var room_min_y := INF
	var room_max_y := -INF
	for vertex in room_top_vertices:
		room_min_y = minf(room_min_y, vertex.y)
		room_max_y = maxf(room_max_y, vertex.y)
	if not is_equal_approx(room_min_y, 0.003) or not is_equal_approx(room_max_y, 9.0 * 3.8 + 0.003):
		_fail("The patterned room finish must cover all ten floor levels.")
		return
	var floor_noise := FastNoiseLite.new()
	floor_noise.seed = 5301
	if not is_equal_approx(
		float(factory.call("_sample_seamless_floor_noise", floor_noise, 0.0, 73.0, 256.0)),
		float(factory.call("_sample_seamless_floor_noise", floor_noise, 256.0, 73.0, 256.0))
	) or not is_equal_approx(
		float(factory.call("_sample_seamless_floor_noise", floor_noise, 73.0, 0.0, 256.0)),
		float(factory.call("_sample_seamless_floor_noise", floor_noise, 73.0, 256.0, 256.0))
	):
		_fail("Procedural floor texture grain must repeat without visible seams.")
		return
	var cached_wall_base := factory.call("_create_stage_5_4_interior_wall_material") as StandardMaterial3D
	var cached_ceiling_material := factory.call("_create_flat_interior_ceiling_material") as StandardMaterial3D
	if cached_wall_base == null or cached_wall_base == interior_wall_material or cached_wall_base.albedo_texture != interior_wall_material.albedo_texture or cached_ceiling_material != interior_ceiling_material:
		_fail("Stage 5.7 must share the cached wall texture while giving each building an independent paintable wall material instance.")
		return
	if interior_wall_material.albedo_texture == null or interior_wall_material.albedo_color != Color("#E5E1D8") or not is_equal_approx(interior_wall_material.roughness, 0.93):
		_fail("Stage 5.4 interior walls must use the warm-neutral mineral plaster finish.")
		return
	if interior_wall_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or interior_wall_material.uv1_triplanar or not interior_wall_material.uv1_scale.is_equal_approx(Vector3.ONE * (1.0 / 1.25)) or interior_wall_material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		_fail("Interior plaster must use seamless triplanar world mapping at the approved 1.25 m repeat scale.")
		return
	var wall_texture := interior_wall_material.albedo_texture as Texture2D
	var wall_image := wall_texture.get_image() if wall_texture != null else null
	if wall_image == null or wall_image.get_width() != 256 or wall_image.get_height() != 256 or wall_image.get_format() != Image.FORMAT_L8 or wall_image.get_mipmap_count() <= 0:
		_fail("Interior plaster must use one compact 256×256 mipmapped luminance texture.")
		return
	if str(building.get_meta("interior_wall_finish_stage", "")) != "5.4" or not bool(building.get_meta("stage_5_3_preserved", false)):
		_fail("Stage 5.4 must be recorded without replacing the completed Stage 5.3 flooring.")
		return
	var cladding_panel_count := int(building.get_meta("interior_wall_cladding_panel_count", -1))
	var perimeter_wall_run_count := int(interior_walls.get_meta("perimeter_wall_run_count", -1))
	if cladding_panel_count != 586 or perimeter_wall_run_count != 40:
		_fail("Warm plaster cladding coverage mismatch: expected 586 panels over 40 runs, got %d panels over %d runs (factory floors=%d)." % [cladding_panel_count, perimeter_wall_run_count, int(factory.get("floor_count"))])
		return
	if interior_ceiling_material.albedo_texture == null or interior_ceiling_material.albedo_color != Color("#EAE9E5") or not is_equal_approx(interior_ceiling_material.roughness, 0.94):
		_fail("Stage 5.5 flat ceilings must use the shared natural dark-white premium matte mineral finish.")
		return
	if interior_ceiling_material.cull_mode != BaseMaterial3D.CULL_DISABLED:
		_fail("Ceiling finish planes must remain visible from below.")
		return
	if interior_ceiling_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or interior_ceiling_material.uv1_triplanar or not interior_ceiling_material.uv1_scale.is_equal_approx(Vector3.ONE * (1.0 / 2.4)) or interior_ceiling_material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		_fail("Stage 5.5 ceiling texture mapping must remain seamless, world-scaled and mipmapped.")
		return
	var ceiling_texture := interior_ceiling_material.albedo_texture as Texture2D
	var ceiling_image := ceiling_texture.get_image() if ceiling_texture != null else null
	if ceiling_image == null or ceiling_image.get_width() != 256 or ceiling_image.get_height() != 256 or ceiling_image.get_format() != Image.FORMAT_L8 or ceiling_image.get_mipmap_count() <= 0:
		_fail("Premium ceiling finish must use one compact 256×256 mipmapped luminance texture.")
		return
	for sample_y in range(ceiling_image.get_height()):
		for sample_x in range(ceiling_image.get_width()):
			var ceiling_pixel := ceiling_image.get_pixel(sample_x, sample_y)
			if ceiling_pixel.r < 0.999 or ceiling_pixel.g < 0.999 or ceiling_pixel.b < 0.999:
				_fail("Every pixel in the ceiling texture must be pure white, without a grey or warm tint.")
				return
	var building_uvs_ok := _has_complete_planar_uvs(building_visual.mesh as ArrayMesh)
	var floor_uvs_ok := _has_complete_planar_uvs(interior_floors.mesh as ArrayMesh)
	var wall_uvs_ok := _has_complete_planar_uvs(interior_walls.mesh as ArrayMesh)
	var ceiling_uvs_ok := _has_complete_planar_uvs(interior_ceilings.mesh as ArrayMesh)
	if not building_uvs_ok or not floor_uvs_ok or not wall_uvs_ok or not ceiling_uvs_ok:
		_fail("Stage 5.7 planar UV failure: facade=%s floors=%s walls=%s ceilings=%s." % [building_uvs_ok, floor_uvs_ok, wall_uvs_ok, ceiling_uvs_ok])
		return
	if str(factory.get_meta("material_optimization_stage", "")) != "5.7" or str(building.get_meta("material_optimization_stage", "")) != "5.7" or int(factory.get_meta("texture_memory_estimate_bytes", -1)) != 283988 or int(building.get_meta("texture_memory_estimate_bytes", -1)) != 283988 or not bool(building.get_meta("texture_memory_estimate_includes_mipmaps", false)):
		_fail("Stage 5.7 must record its four-texture, mipmap-inclusive memory estimate and material optimization profile.")
		return
	if str(building.get_meta("material_inspection_stage", "")) != "5.8" or int(building.get_meta("material_inspection_elevation_count", -1)) != 4 or int(building.get_meta("material_inspection_floor_count", -1)) != 10 or int(building.get_meta("material_inspection_room_count", -1)) != 120 or str(building.get_meta("reflection_finish_profile", "")) != "blue_reflective_architectural_glass_satin_aluminium_and_graphite_mullions" or not bool(building.get_meta("stage_5_8_preserves_stage_5_7_mapping", false)):
		_fail("Stage 5.8 must cover four exterior elevations, all ten floors and every room while preserving the Stage 5.7 UV/material mapping.")
		return
	if str(interior_ceilings.get_meta("ceiling_finish_stage", "")) != "5.5" or int(interior_ceilings.get_meta("texture_size_px", -1)) != 256:
		_fail("The combined ceiling surface must identify the Stage 5.5 premium finish.")
		return
	if str(building.get_meta("interior_ceiling_finish_stage", "")) != "5.5" or not bool(building.get_meta("stage_5_4_preserved", false)) or not bool(building.get_meta("stage_5_5_preserved", false)):
		_fail("Stage 5.5 must be recorded while preserving all completed Stage 5.4 wall work.")
		return
	if str(factory.get_meta("finish_detail_stage", "")) != "5.6" or str(building.get_meta("finish_detail_stage", "")) != "5.6" or not bool(building.get_meta("stage_5_6_preserves_opening_and_hinge_logic", false)):
		_fail("Stage 5.6 finishes must be recorded while preserving the Stage 5.5 ceiling and all door/window mechanisms.")
		return
	var interior_details := building.find_child("TestBuildingInteriorDetails", true, false) as MeshInstance3D
	var stair_railings := building.find_child("TestBuildingStairRailings", true, false) as MeshInstance3D
	var external_stair_details := building.find_child("ExternalStairStepAndPortalDetails", true, false) as MeshInstance3D
	var window_frames := building.find_child("TestBuildingWindowFrames", true, false) as MeshInstance3D
	var stair_floors := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	var stair_structure := building.find_child("InternalStairStructure", true, false) as MeshInstance3D
	var interior_wall_visual_for_stairs := building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	var stair_structure_material := stair_structure.material_override as StandardMaterial3D if stair_structure != null else null
	var interior_wall_paint_material := interior_wall_visual_for_stairs.get_surface_override_material(0) as StandardMaterial3D if interior_wall_visual_for_stairs != null else null
	if stair_floors == null or stair_railings == null or window_frames == null:
		_fail("The staircase finish surfaces and railings must both exist.")
		return
	if stair_structure == null or stair_structure_material == null or interior_wall_paint_material == null or stair_structure_material != interior_wall_paint_material or not bool(stair_structure.get_meta("stair_structure_uses_interior_wall_material", false)):
		_fail("The staircase structure must use the selected interior wall paint material, never the exterior building-body finish.")
		return
	var stair_finish_material := stair_floors.get_surface_override_material(4) as ShaderMaterial
	var stair_rail_palette_material := stair_railings.material_override as StandardMaterial3D
	if stair_finish_material == null or stair_finish_material.get_shader_parameter("floor_base_color") != Color("#C9C6BD") or not is_equal_approx(float(stair_finish_material.get_shader_parameter("surface_roughness")), 0.82):
		_fail("The staircase must use the selected floor color with its separate matte stone roughness.")
		return
	if stair_rail_palette_material == null or stair_rail_palette_material.albedo_color != Color("#343A3D") or not is_equal_approx(stair_rail_palette_material.roughness, 0.62) or not is_equal_approx(stair_rail_palette_material.metallic, 0.22) or str(stair_railings.get_meta("stair_rail_finish_profile", "")) != "matte_graphite_powder_coated_metal":
		_fail("The staircase railings must use restrained matte graphite metal.")
		return
	if interior_details == null or stair_railings == null or external_stair_details == null:
		_fail("Stage 4.2 must provide combined interior-detail and stair-railing meshes.")
		return
	if int(window_frames.get_meta("window_frame_opening_count", -1)) != 181 or int(window_frames.get_meta("window_frame_component_count", -1)) != 724 or str(window_frames.get_meta("window_frame_material_profile", "")) != "satin_anodized_aluminium" or str(window_frames.get_meta("finish_detail_stage", "")) != "5.6" or not bool(window_frames.get_meta("shared_metalwork_batch", false)):
		_fail("All 181 fixed window frames must use satin aluminium in their shared combined frame mesh.")
		return
	if factory_source.count("_append_generated_window_frames(window_frame_geometry, unit_box,") != 4:
		_fail("All four window elevations must use the shared satin-aluminium frame material.")
		return
	if not bool(building.get_meta("ceiling_fixture_positions_preserved", false)) or int(building.get_meta("ceiling_fixture_count", -1)) != 200:
		_fail("The Stage 5.5 ceiling transformation must preserve all 200 existing fixture positions.")
		return
	for detail_mesh in [interior_details, stair_railings, external_stair_details]:
		if detail_mesh.mesh == null or detail_mesh.mesh.get_surface_count() != 1 or int(detail_mesh.get_meta("texture_count", -1)) != 0:
			_fail("Stage 4.2 details must remain textureless single-surface combined meshes.")
			return
		if detail_mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or detail_mesh.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
			_fail("Stage 4.2 details must not introduce shadow or GI rendering cost.")
			return
	if int(interior_details.get_meta("room_door_frame_count", -1)) != 120 or int(interior_details.get_meta("ceiling_edge_detail_level_count", -1)) != 0:
		_fail("Every room opening must retain its frame without adding separate ceiling-edge mouldings.")
		return
	if int(external_stair_details.get_meta("stair_tread_nosing_count", -1)) != 216 or int(external_stair_details.get_meta("stair_landing_edge_detail_count", -1)) != 18:
		_fail("Stage 4.4 tread nosings and landing-edge accents must use the separate combined external-stair detail mesh.")
		return
	if external_stair_details.mesh == null or external_stair_details.mesh.get_surface_count() != 1 or int(external_stair_details.get_meta("texture_count", -1)) != 0:
		_fail("Stage 4.4 must not add a separate staircase mesh or texture.")
		return
	if int(stair_railings.get_meta("flight_count", -1)) != 18 or int(stair_railings.get_meta("handrail_run_count", -1)) != 36 or int(stair_railings.get_meta("vertical_post_count", -1)) != 432:
		_fail("All nine stair connections must have 432 tread-centred vertical supports across their four railing runs.")
		return
	if int(stair_railings.get_meta("footplate_count", -1)) != 432 or int(stair_railings.get_meta("post_handrail_connector_count", -1)) != 432 or int(stair_railings.get_meta("handrail_segment_count", -1)) != 396:
		_fail("Every upright must have a tread-seated footplate and a top saddle, with 396 sloped rail sections joining the supports.")
		return
	if not is_equal_approx(float(stair_railings.get_meta("support_pitch_metres", 0.0)), 0.30) or not is_equal_approx(float(stair_railings.get_meta("handrail_height_above_tread_metres", 0.0)), 0.90):
		_fail("Stair supports must follow the 0.30 m tread pitch and maintain a consistent 0.90 m handrail height.")
		return
	if not bool(stair_railings.get_meta("support_footplates_rest_on_tread_surfaces", false)) or not bool(stair_railings.get_meta("every_upright_has_a_handrail_saddle_connection", false)) or not bool(stair_railings.get_meta("handrail_sections_follow_step_rise_and_tread_pitch", false)):
		_fail("The railing assembly must prove foot-to-tread seating, top-to-rail connections and slope alignment.")
		return
	var flight_a_rail_z_positions: Array = stair_railings.get_meta("flight_a_rail_z_positions", [])
	var flight_b_rail_z_positions: Array = stair_railings.get_meta("flight_b_rail_z_positions", [])
	if flight_a_rail_z_positions.size() != 2 or flight_b_rail_z_positions.size() != 2:
		_fail("Each stair flight must have distinct inner and outer handrail positions.")
		return
	if not is_equal_approx(float(flight_a_rail_z_positions[0]), -6.810) or not is_equal_approx(float(flight_a_rail_z_positions[1]), -5.640) or not is_equal_approx(float(flight_b_rail_z_positions[0]), -5.160) or not is_equal_approx(float(flight_b_rail_z_positions[1]), -3.990):
		_fail("Handrails must be inset consistently so all support plates remain fully seated on their 1.35 m tread widths.")
		return
	if str(stair_railings.get_meta("alignment_profile", "")) != "one_tread_seated_upright_per_step_with_slope_aligned_rail_segments_and_wrapped_saddles":
		_fail("The stair railing must use individual step-aligned supports and mechanically joined sloped rail sections.")
		return
	var rail_helper_start := factory_source.find("func _append_switchback_stair_railings(")
	var rail_helper_end := factory_source.find("\n\nfunc _append_stair_handrail_run(", rail_helper_start)
	if rail_helper_start < 0 or rail_helper_end <= rail_helper_start:
		_fail("The switchback railing support placement helper could not be verified.")
		return
	var rail_helper_source := factory_source.substr(rail_helper_start, rail_helper_end - rail_helper_start)
	if rail_helper_source.contains("center_rail_z") or rail_helper_source.contains("first_post_index") or not rail_helper_source.contains("step_top_y := floor_y + float(step_index + 1) * step_rise") or not rail_helper_source.contains("STAIR_RAIL_SUPPORT_EDGE_INSET"):
		_fail("Each support must be placed at the real centre and top height of its own tread.")
		return
	var handrail_run_start := factory_source.find("func _append_stair_handrail_run(")
	var handrail_run_end := factory_source.find("\n\nfunc _append_beam_between(", handrail_run_start)
	if handrail_run_start < 0 or handrail_run_end <= handrail_run_start:
		_fail("The individual handrail segment and post-connection construction could not be verified.")
		return
	var handrail_run_source := factory_source.substr(handrail_run_start, handrail_run_end - handrail_run_start)
	if not handrail_run_source.contains("STAIR_RAIL_FOOTPLATE_HEIGHT") or not handrail_run_source.contains("STAIR_RAIL_CONNECTOR_HEIGHT") or not handrail_run_source.contains("rail_points[segment_index + 1]"):
		_fail("Every tread post must be seated on its footplate and joined to the next sloped handrail section with a saddle.")
		return
	var beam_helper_start := factory_source.find("func _append_beam_between(")
	var beam_helper_end := factory_source.find("\n\nfunc _append_floor_slab_band(", beam_helper_start)
	if beam_helper_start < 0 or beam_helper_end <= beam_helper_start:
		_fail("The explicit handrail beam-orientation helper could not be verified.")
		return
	var beam_helper_source := factory_source.substr(beam_helper_start, beam_helper_end - beam_helper_start)
	if not beam_helper_source.contains("direction_axis * beam_length") or not beam_helper_source.contains("thickness_axis * thickness") or not beam_helper_source.contains("Vector3(0.0, 0.0, depth)"):
		_fail("Every handrail and saddle beam must be oriented directly along its endpoint vector.")
		return
	var interior_detail_material := interior_details.material_override as StandardMaterial3D
	var stair_rail_material := stair_railings.material_override as StandardMaterial3D
	if interior_detail_material == null or stair_rail_material == null:
		_fail("The shared interior-detail and stair-rail materials must be assigned.")
		return
	if interior_detail_material.albedo_texture != null or interior_detail_material.albedo_color != Color("#B7C0BF") or not is_equal_approx(interior_detail_material.roughness, 0.62):
		_fail("Baseboards, partition caps and door casings must share the satin-neutral finish without separate ceiling mouldings.")
		return
	if stair_rail_material.albedo_texture != null or stair_rail_material.albedo_color != Color("#343A3D") or not is_equal_approx(stair_rail_material.roughness, 0.62) or not is_equal_approx(stair_rail_material.metallic, 0.22):
		_fail("Stair handrails must use the selected matte graphite powder-coated finish.")
		return
	if not bool(building.get_meta("stair_railing_collision_included", false)):
		_fail("The new stair railings must be included in the existing shared building collision mesh.")
		return
	var building_visual_bounds := building_visual.mesh.get_aabb()
	var interior_floor_bounds := interior_floors.mesh.get_aabb()
	var interior_wall_bounds := interior_walls.mesh.get_aabb()
	var interior_ceiling_bounds := interior_ceilings.mesh.get_aabb()
	var expected_partition_top_y := float(building.get_meta("floor_count", 0)) * float(building.get_meta("floor_to_floor_height_metres", 0.0)) - float(building.get_meta("floor_slab_thickness_metres", 0.0))
	var partition_top_clearance := float(interior_walls.get_meta("partition_top_clearance_to_flat_ceiling_metres", INF))
	if (
		not bool(interior_walls.get_meta("partition_top_joins_flat_ceiling", false))
		or absf(partition_top_clearance) > 0.0001
		or absf(interior_wall_bounds.end.y - expected_partition_top_y) > 0.01
		or not is_equal_approx(float(interior_walls.get_meta("partition_height_metres", 0.0)), float(building.get_meta("interior_partition_height_metres", -1.0)))
	):
		_fail("Internal partitions must meet the flat ceiling at the structural slab height with zero visible head gap. Wall mesh top %.3f m; expected %.3f m; clearance %.4f m." % [interior_wall_bounds.end.y, expected_partition_top_y, partition_top_clearance])
		return
	var building_bounds := building_visual_bounds.merge(interior_floor_bounds).merge(interior_wall_bounds).merge(interior_ceiling_bounds)
	var expected_structure_height := float(building.get_meta("total_height_metres", 0.0))
	if building_bounds.size.y < expected_structure_height - 0.5 or building_bounds.size.y > expected_structure_height + 0.2:
		_fail("Roofless height %.3f m expected %.3f m. Body %.3f..%.3f, floors %.3f..%.3f, walls %.3f..%.3f, ceilings %.3f..%.3f." % [building_bounds.size.y, expected_structure_height, building_visual_bounds.position.y, building_visual_bounds.end.y, interior_floor_bounds.position.y, interior_floor_bounds.end.y, interior_wall_bounds.position.y, interior_wall_bounds.end.y, interior_ceiling_bounds.position.y, interior_ceiling_bounds.end.y])
		return
	var exterior_concrete_material := building_visual.get_surface_override_material(0) as StandardMaterial3D
	var graphite_facade_material := building_visual.get_surface_override_material(1) as StandardMaterial3D
	if building_visual.material_override != null or exterior_concrete_material == null or graphite_facade_material == null:
		_fail("Stage 5.2 must assign the continuous shell and structural graphite finishes as per-surface materials on one combined exterior mesh.")
		return
	if exterior_concrete_material.albedo_texture == null or graphite_facade_material.albedo_texture == null or exterior_concrete_material.albedo_texture != graphite_facade_material.albedo_texture:
		_fail("The continuous concrete shell and graphite facade structures must reuse the same procedural texture.")
		return
	if exterior_concrete_material.albedo_color != Color("#C4C1B8") or graphite_facade_material.albedo_color != Color("#343B40"):
		_fail("The shell, structural piers and graphite facade accents must use the approved premium palette.")
		return
	if not is_equal_approx(exterior_concrete_material.roughness, 0.94) or not is_equal_approx(graphite_facade_material.roughness, 0.84):
		_fail("Facade material roughness must distinguish matte concrete from the restrained graphite finish.")
		return
	for facade_material in [exterior_concrete_material, graphite_facade_material]:
		if facade_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or facade_material.uv1_triplanar or not facade_material.uv1_scale.is_equal_approx(Vector3(0.38, 0.38, 0.38)):
			_fail("All exterior materials must preserve the same low-cost object-space triplanar texture mapping.")
			return
	var concrete_texture := exterior_concrete_material.albedo_texture as Texture2D
	var concrete_image := concrete_texture.get_image() if concrete_texture != null else null
	if concrete_image == null or concrete_image.get_width() != 128 or concrete_image.get_height() != 128 or concrete_image.get_format() != Image.FORMAT_L8 or concrete_image.get_mipmap_count() <= 0:
		_fail("The shared concrete map must remain one 128×128 luminance texture with generated mipmaps.")
		return
	if int(building_visual.get_meta("texture_count", -1)) != 1 or int(building_visual.get_meta("material_count", -1)) != 3 or int(building_visual.get_meta("render_batch_count", -1)) != 3 or str(building_visual.get_meta("uv_mapping_profile", "")) != "building_local_planar_uv_metres":
		_fail("The three-surface exterior must remain one combined mesh, including the room-facing perimeter finish.")
		return
	if building_visual.mesh.get_surface_count() != 3 or building_visual.get_meta("material_surface_roles") != ["light_warm_grey_concrete_shell", "graphite_vertical_structural_piers_and_floor_bands", "room_facing_perimeter_shell_cladding"]:
		_fail("The conventional exterior must contain only the continuous concrete shell, graphite structure and room-facing perimeter shell surfaces.")
		return
	if str(building.get_meta("architectural_stage", "")) != "5.5" or not bool(building.get_meta("stage_5_1_preserved", false)) or not bool(building.get_meta("stage_5_2_preserved", false)) or not bool(building.get_meta("stage_5_3_preserved", false)) or not bool(building.get_meta("stage_4_7_preserved", false)) or str(building.get_meta("architectural_detail_stage", "")) != "4.2" or str(building.get_meta("room_identity_stage", "")) != "4.3" or str(building.get_meta("interior_surface_stage", "")) != "5.5":
		_fail("The building must identify current Stage 5.5 while preserving Stages 5.1–5.4 and all completed Stage 4 architectural work.")
		return
	if not bool(building.get_meta("stage_4_6_preserved", false)) or str(building.get_meta("window_finish_stage", "")) != "4.6":
		_fail("Stage 4.7 must preserve Stage 4.6 sliding-window finishing.")
		return
	if not bool(building.get_meta("stage_4_4_preserved", false)):
		_fail("Stage 4.5 must preserve the completed staircase and its joined handrail construction.")
		return
	if not bool(building.get_meta("stage_3_4_preserved", false)):
		_fail("Stage 4.1 must preserve the complete Stage 3.4 ceiling-fixture and lighting work.")
		return
	if not bool(building.get_meta("stage_4_1_preserved", false)):
		_fail("Stage 4.2 must preserve the approved Stage 4.1 floor, wall and ceiling finishes.")
		return
	if not bool(building.get_meta("stage_4_2_preserved", false)):
		_fail("Stage 4.3 must preserve all approved Stage 4.2 interior trims and stair railings.")
		return
	if not bool(building.get_meta("stage_4_3_preserved", false)):
		_fail("Stage 4.4 must preserve the approved Stage 4.3 room identity work.")
		return
	if not bool(building.get_meta("stage_3_3_preserved", false)):
		_fail("Stage 3.4 must preserve the complete Stage 3.3 entrance and door work.")
		return
	if str(building.get_meta("material_finish_stage", "")) != "5.4" or int(building.get_meta("interior_floor_surface_count", -1)) != 4 or int(building.get_meta("interior_floor_material_count", -1)) != 3 or int(building.get_meta("interior_floor_render_batch_count", -1)) != 4:
		_fail("Stage 5.4 must preserve all three floor materials and the four grouped structural/room/corridor surfaces from Stage 5.3.")
		return
	if int(building.get_meta("stair_surface_finish_tread_count", -1)) != 216 or int(building.get_meta("stair_surface_finish_landing_count", -1)) != 18 or int(building.get_meta("stair_surface_finish_render_batch_count", -1)) != 1:
		_fail("All 216 stair treads and 18 landings must receive one combined satin surface finish.")
		return
	var stair_surface_finish_visual := building.find_child("InternalStairWalkableFinishes", true, false) as MeshInstance3D
	if (
		interior_floors == null
		or int(interior_floors.get_meta("stair_surface_index", -1)) != -1
		or int(interior_floors.get_meta("tread_surface_count", -1)) != 0
		or int(interior_floors.get_meta("landing_surface_count", -1)) != 0
		or stair_surface_finish_visual == null
		or stair_surface_finish_visual.mesh == null
		or stair_surface_finish_visual.mesh.get_surface_count() != 1
		or int(stair_surface_finish_visual.get_meta("tread_surface_count", -1)) != 216
		or int(stair_surface_finish_visual.get_meta("landing_surface_count", -1)) != 28
	):
		_fail("The dedicated internal staircase room must own the tread and landing finish mesh; the main building floor mesh must contain no stair surfaces.")
		return
	var stair_surface_finish_material := stair_surface_finish_visual.material_override as ShaderMaterial
	if stair_surface_finish_material == null or stair_surface_finish_material.get_shader_parameter("floor_pattern_texture") != floor_tile_texture or stair_surface_finish_material.get_shader_parameter("floor_base_color") != Color("#C9C6BD") or not is_equal_approx(float(stair_surface_finish_material.get_shader_parameter("surface_roughness")), 0.82):
		_fail("Internal stair surfaces must reuse the shared tile map with a satin finish.")
		return
	if stair_surface_finish_visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or stair_surface_finish_visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("Internal stair surface finishing must remain one low-cost, shadow-free geometry batch.")
		return
	if not factory_source.contains("func _append_switchback_stair_surface_finishes(") or not factory_source.contains("_append_switchback_stair_surface_finishes(external_stair_surface_geometry, stair_surface_plane, floor_y)"):
		_fail("The internal staircase room must build its tread and landing finishes in its dedicated room.")
	if int(building.get_meta("exterior_facade_surface_count", -1)) != 3 or int(building.get_meta("exterior_facade_material_count", -1)) != 3:
		_fail("Stage 5.2 must provide three grouped facade finishes inside the existing exterior mesh.")
		return
	if int(building.get_meta("facade_secondary_concrete_component_count", -1)) != 0 or int(building.get_meta("facade_graphite_component_count", -1)) != 64:
		_fail("Stage 5.2 material groups must cover the structural piers and floor bands without creating separate entrance surround geometry.")
		return
	if str(building.get_meta("exterior_facade_design_profile", "")) != "transparent_dark_blue_reflective_architectural_glazing_with_building_specific_graphite_or_concrete_structure" or str(building.get_meta("structural_pier_finish_profile", "")) != "matte_graphite_full_height_vertical_accents" or str(building.get_meta("entrance_portal_finish_profile", "")) != "continuous_building_body_with_integrated_doorway_no_separate_portal_or_canopy" or str(building.get_meta("roof_edge_finish_profile", "")) != "open_roofless_top_edge":
		_fail("The approved warm-grey and graphite facade must stay active, with the ten-floor building left roofless.")
		return
	if int(building.get_meta("vertical_pier_count", -1)) != 18:
		_fail("The exterior must include 18 window-aligned structural piers across all four elevations.")
		return
	var front_long_piers: Array = building.get_meta("long_facade_pier_x_positions", [])
	var rear_long_piers: Array = building.get_meta("rear_long_facade_pier_x_positions", [])
	var short_facade_piers: Array = building.get_meta("short_facade_pier_z_positions", [])
	var short_facade_windows: Array = building.get_meta("short_facade_window_centers_z", [])
	var front_long_windows: Array = building.get_meta("front_long_facade_window_centers_x", [])
	var rear_long_windows: Array = building.get_meta("long_facade_window_centers_x", [])
	var ground_front_windows: Array = building.get_meta("ground_front_window_centers_x", [])
	var ground_rear_windows: Array = building.get_meta("ground_rear_window_centers_x", [])
	var long_pier_width := float(building.get_meta("long_facade_pier_width_metres", 0.0))
	var long_window_width := float(building.get_meta("window_opening_width_metres", 0.0))
	var front_entry_width := float(building.get_meta("front_entry_door_clear_width", 0.0))
	if front_long_piers.size() != 6 or rear_long_piers.size() != 6 or short_facade_piers.size() != 3 or short_facade_windows.size() != 4 or front_long_windows.is_empty() or rear_long_windows.is_empty() or ground_front_windows.is_empty() or ground_rear_windows.is_empty() or long_pier_width <= 0.0 or long_window_width <= 0.0:
		_fail("The per-elevation structural pier alignment profile is incomplete.")
		return
	var required_window_clearance := (long_pier_width + long_window_width) * 0.5 + 0.001
	for pier_value in front_long_piers:
		var pier_x := float(pier_value)
		if absf(pier_x) <= (long_pier_width + front_entry_width) * 0.5 + 0.001:
			_fail("A front-elevation pier must never intrude into the entrance opening.")
			return
		if not _are_facade_piers_clear_of_windows([pier_x], front_long_windows, required_window_clearance) or not _are_facade_piers_clear_of_windows([pier_x], ground_front_windows, required_window_clearance):
			_fail("A front-elevation graphite pier overlaps a room window opening.")
			return
	for pier_value in rear_long_piers:
		var pier_x := float(pier_value)
		if not _are_facade_piers_clear_of_windows([pier_x], rear_long_windows, required_window_clearance) or not _are_facade_piers_clear_of_windows([pier_x], ground_rear_windows, required_window_clearance):
			_fail("A rear-elevation graphite pier overlaps a room window opening.")
			return
	var required_short_pier_clearance := (0.64 + long_window_width) * 0.5 + 0.14
	if not _are_facade_piers_clear_of_windows(short_facade_piers, short_facade_windows, required_short_pier_clearance):
		_fail("Short-elevation structural piers must sit in the clear wall bays between room windows.")
		return
	if int(building.get_meta("floor_band_count", -1)) != 36:
		_fail("The exterior must include nine levels of floor bands across four elevations.")
		return
	if int(building.get_meta("roof_crown_segment_count", -1)) != 0 or bool(building.get_meta("has_roof", true)) or bool(building.get_meta("roof_slab_present", true)):
		_fail("Buildings with five or more floors must remain roofless, without a roof slab or crown geometry.")
		return
	if int(building.get_meta("entrance_portal_component_count", -1)) != 0:
		_fail("The doorway must be cut directly into the continuous building body, without a separate entrance portal.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_wall_z", -999.0)), 16.0):
		_fail("The main entrance must face the player approach on the positive-Z front elevation.")
		return
	var expected_physical_entry_width := float(building.get_meta("front_entry_door_leaf_width_metres", 0.0)) * 2.0
	if (
		not is_equal_approx(float(building.get_meta("front_entry_door_clear_width", 0.0)), expected_physical_entry_width)
		or expected_physical_entry_width <= 0.0
		or not is_equal_approx(float(building.get_meta("front_entry_door_clear_height", 0.0)), 2.65)
		or not is_equal_approx(float(building.get_meta("front_entry_door_leaf_bottom_metres", -1.0)), 0.0)
		or not is_equal_approx(float(building.get_meta("front_entry_door_leaf_top_metres", -1.0)), 2.65)
		or not is_equal_approx(float(building.get_meta("front_entry_threshold_height_metres", -1.0)), 0.0)
		or str(building.get_meta("front_entry_threshold_profile", "")) != "flush_with_finished_ground_floor"
	):
		_fail("The only facade opening must match the complete paired-door width and retain the full-height public entrance.")
		return
	if not is_zero_approx(float(building.get_meta("front_entrance_canopy_depth", -1.0))):
		_fail("The oversized projecting entrance canopy must be absent.")
		return
	if int(building.get_meta("stair_connection_count", -1)) != 9:
		_fail("The building must connect all ten floors with nine stair connections.")
		return
	if int(building.get_meta("stair_flight_count", -1)) != 18 or int(building.get_meta("stair_tread_count", -1)) != 216:
		_fail("The building must contain two visible stair flights and 24 treads per floor connection.")
		return
	if int(building.get_meta("stair_landing_count", -1)) != 18:
		_fail("Each floor connection needs a mid-landing and upper transfer landing.")
		return
	if not factory_source.contains("func _append_switchback_stair_finish(") or not factory_source.contains("_append_switchback_stair_finish(external_stair_detail_geometry, unit_box, floor_y)"):
		_fail("The staircase finish helper must contribute to the existing combined detail mesh.")
		return
	if int(building.get_meta("stair_tread_nosing_count", -1)) != 216 or int(building.get_meta("stair_landing_edge_detail_count", -1)) != 18:
		_fail("Stage 4.4 must refine all 216 tread edges and all 18 landing transitions.")
		return
	if str(building.get_meta("stair_finish_profile", "")) != "low_profile_satin_nosings_on_all_treads_and_landing_transitions" or int(building.get_meta("stair_finish_render_batch_count", -1)) != 1:
		_fail("Stair refinements must share the existing satin interior-detail render batch.")
		return
	if int(building.get_meta("stair_opening_count", -1)) != 0 or int(building.get_meta("external_staircase_opening_count", -1)) != 0:
		_fail("Every main-building floor slab must remain continuous because the dedicated staircase is housed inside the building footprint.")
		return
	if int(building.get_meta("stair_ramp_collision_count", -1)) != 18:
		_fail("Every visible stair flight needs a walkable continuous ramp collider.")
		return
	if int(building.get_meta("stair_ramp_collision_nodes", -1)) != 18 or int(building.get_meta("stair_landing_collision_nodes", -1)) != 18:
		_fail("The internal stairwell collider must contain all 18 ramps and 18 landing platforms.")
		return
	var ramp_collision_count := 0
	var landing_collision_count := 0
	var external_stair_collision := external_stair_root.find_child("InternalStairCollision", true, false) as StaticBody3D
	if external_stair_collision == null:
		_fail("The internal staircase room must own an independent walkable collision body.")
		return
	for collision_child in external_stair_collision.get_children():
		if collision_child is CollisionShape3D and collision_child.name.begins_with("StairRampCollision_"):
			ramp_collision_count += 1
		elif collision_child is CollisionShape3D and collision_child.name.begins_with("StairLandingCollision_"):
			landing_collision_count += 1
	if ramp_collision_count != 18 or landing_collision_count != 18:
		_fail("The stair ramps and transfer landings must be inside the dedicated staircase-room collider.")
		return
	if external_stair_collision.find_child("ExternalStairStructureCollisionShape", false, false) != null or not bool(building.get_meta("stair_full_mesh_collider_removed", false)):
		_fail("The solid stair-step trimesh must be absent so its vertical risers cannot block the player.")
		return
	if str(building.get_meta("floor_surface_profile", "")) != "stage_5_3_selected_pattern_continuous_on_all_room_corridor_and_stair_walkable_tops_with_0_8m_base_tile_scale_and_9_4mm_grout":
		_fail("Interior floor slabs must use the new shared neutral floor finish without reintroducing floor flicker.")
		return
	if float(building.get_meta("floor_base_embed_depth_metres", 0.0)) < 0.03:
		_fail("Wall bottoms must be embedded into the slabs to prevent white floor z-fighting.")
		return
	if int(building.get_meta("architecture_render_batches", -1)) != 18 or int(building.get_meta("exterior_material_render_batch_count", -1)) != 3:
		_fail("Stage 4.5 must add one operable-window render batch while preserving the combined building geometry strategy.")
		return
	if not factory_source.contains("var fixture_center_y := ceiling_y - 0.0125") or not factory_source.contains("for room_record in _get_room_layout_for_floor(floor_index, is_front_row):") or not factory_source.contains("var corridor_x := lerpf(-building_size.x * 0.5 + 4.0, building_size.x * 0.5 - 4.0, float(corridor_index) / 7.0)"):
		_fail("Stage 5.5 must not move or re-space any existing ceiling fixture.")
		return
	if int(building.get_meta("ceiling_fixture_count", -1)) != 200:
		_fail("All ten floors must have twelve room fixtures and eight corridor fixtures.")
		return
	if int(building.get_meta("ceiling_fixtures_per_floor", -1)) != 20:
		_fail("Each floor must have exactly twenty combined ceiling fixtures.")
		return
	if int(building.get_meta("room_ceiling_fixture_count_per_floor", -1)) != 12 or int(building.get_meta("corridor_ceiling_fixture_count_per_floor", -1)) != 8:
		_fail("Room and corridor ceiling fixture coverage is incomplete.")
		return
	if int(building.get_meta("ceiling_fixture_render_batch_count", -1)) != 1:
		_fail("All ceiling fixtures must share exactly one render batch.")
		return
	if int(building.get_meta("dynamic_interior_light_count", -1)) != 0 or int(building.get_meta("interior_light_shadow_count", -1)) != 0:
		_fail("The interior lighting pass must not add real-time or shadow-casting lights.")
		return
	if building.find_child("TestBuildingCeilingFixtures", true, false) != null or interior_floors.mesh.get_surface_count() != 6:
		_fail("Flush ceiling light panels must remain batched on the existing floor finish mesh, not a separate fixture node.")
		return
	if int(interior_floors.get_meta("fixture_count", -1)) != 200 or int(interior_floors.get_meta("room_fixture_count", -1)) != 120 or int(interior_floors.get_meta("corridor_fixture_count", -1)) != 80 or not bool(interior_floors.get_meta("ceiling_fixtures_flush_to_flat_ceiling", false)):
		_fail("The integrated ceiling must contain 120 room and 80 corridor diffusers.")
		return
	var fixture_material := interior_floors.get_surface_override_material(5) as StandardMaterial3D
	if fixture_material == null or fixture_material.albedo_texture != null or not fixture_material.emission_enabled or fixture_material.emission_energy_multiplier <= 0.0:
		_fail("Flush ceiling light panels must use one textureless pure-white emissive material surface on the shared floor mesh.")
		return
	if fixture_material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		_fail("Recessed diffusers must remain consistently visible without expensive lighting.")
		return
	if fixture_material.albedo_color != Color("#FFFFFF") or fixture_material.emission != Color("#FFFFFF"):
		_fail("The recessed ceiling diffusers and their emissive finish must remain pure white.")
		return
	if interior_ceilings.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or interior_ceilings.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("The integrated ceiling must not cast shadows or participate in GI.")
		return
	if not building.find_children("*", "Light3D", true, false).is_empty():
		_fail("Stage 3.4 must not create any real-time interior light nodes.")
		return
	if not bool(building.get_meta("stage_3_1_preserved", false)):
		_fail("Stage 3.2 must preserve all Stage 3.1 structural facade work.")
		return
	if not bool(building.get_meta("has_glass", false)):
		_fail("All window openings must now have glazing.")
		return
	if int(building.get_meta("window_glass_pane_count", -1)) != 181:
		_fail("Stage 3.2 must glaze all 181 room-owned window openings without glazing the main entrance.")
		return
	if int(building.get_meta("window_frame_component_count", -1)) != 724:
		_fail("Every window opening must have four integrated frame rails.")
		return
	var glazing_visual := building.find_child("TestBuildingGlazing", true, false) as MeshInstance3D
	var fixed_glazing_material := SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
	var conventional_body_material: Material = building_visual.get_surface_override_material(0)
	if (
		glazing_visual != null
		or conventional_body_material == null
		or int(building.get_meta("front_entry_fixed_glass_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_solid_side_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_upper_body_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_body_panel_count", -1)) != 0
		or str(building.get_meta("front_entry_upper_panel_finish_profile", "")) != "continuous_building_body"
		or str(building.get_meta("front_entry_solid_side_panel_finish_profile", "")) != "continuous_building_body"
		or not bool(building.get_meta("front_entry_building_body_side_regions_are_continuous", false))
		or not bool(building.get_meta("front_entry_building_body_above_door_is_continuous", false))
		or int(building.get_meta("front_entry_standalone_body_component_count", -1)) != 0
		or not bool(building.get_meta("front_entry_building_body_collision_included", false))
	):
		_fail("The conventional entrance must be one continuous building wall around and above the paired door, with no separate infill components.")
		return
	if fixed_glazing_material == null or fixed_glazing_material.shader == null or not fixed_glazing_material.shader.code.contains("ALPHA =") or fixed_glazing_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or not is_equal_approx(float(fixed_glazing_material.get_shader_parameter("exterior_view_opacity")), 0.94) or not is_equal_approx(float(fixed_glazing_material.get_shader_parameter("interior_view_opacity")), 0.24) or not is_equal_approx(float(fixed_glazing_material.get_shader_parameter("surface_roughness")), 0.22) or not is_equal_approx(float(fixed_glazing_material.get_shader_parameter("surface_metallic")), 0.16) or not is_equal_approx(float(fixed_glazing_material.get_shader_parameter("specular_strength")), 0.72) or not is_equal_approx(float(fixed_glazing_material.get_shader_parameter("fresnel_strength")), 0.82) or fixed_glazing_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94") or bool(fixed_glazing_material.get_shader_parameter("module_grid_enabled")):
		_fail("The shared transparent dark-blue architectural-glass material must remain available for actual building windows.")
		return
	var operable_windows := building.find_child("TestBuildingOpenableWindows", true, false) as MultiMeshInstance3D
	if operable_windows == null or operable_windows.multimesh == null or operable_windows.multimesh.instance_count != 362 or operable_windows.multimesh.mesh == null or operable_windows.multimesh.mesh.get_surface_count() != 1:
		_fail("All 181 facade windows must use one shared, single-surface operable-window MultiMesh.")
		return
	if int(operable_windows.get_meta("window_count", -1)) != 181 or int(operable_windows.get_meta("panel_leaf_count", -1)) != 362 or int(operable_windows.get_meta("fixed_panel_count", -1)) != 181 or int(operable_windows.get_meta("sliding_panel_count", -1)) != 181 or str(operable_windows.get_meta("opening_style", "")) != "two_panel_horizontal_slider_one_fixed_one_movable":
		_fail("Every opening must have two aligned glazed sliding panels: one fixed and one horizontally movable.")
		return
	if operable_windows.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or operable_windows.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or int(operable_windows.get_meta("texture_count", -1)) != 0:
		_fail("The operable window batch must remain textureless and must not add shadow or GI cost.")
		return
	var operable_window_material := operable_windows.material_override as StandardMaterial3D
	var operable_window_glass := building.find_child("TestBuildingOpenableWindowGlass", true, false) as MultiMeshInstance3D
	var operable_window_glass_material := operable_window_glass.material_override as ShaderMaterial if operable_window_glass != null else null
	if operable_window_material == null or not operable_window_material.vertex_color_use_as_albedo or operable_window_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not is_equal_approx(operable_window_material.roughness, 0.42) or not is_equal_approx(operable_window_material.metallic, 0.56) or operable_window_material.albedo_texture != null:
		_fail("Operable window sash frames must retain their separate satin-anodized aluminium and hardware finish.")
		return
	if operable_window_glass == null or operable_window_glass.multimesh == null or operable_window_glass.multimesh.instance_count != 362 or operable_window_glass.multimesh.mesh == null or operable_window_glass.multimesh.mesh.get_surface_count() != 1 or operable_window_glass_material == null or operable_window_glass_material != fixed_glazing_material or operable_window_glass_material.shader == null or not operable_window_glass_material.shader.code.contains("ALPHA =") or operable_window_glass_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or not is_equal_approx(float(operable_window_glass_material.get_shader_parameter("exterior_view_opacity")), 0.94) or not is_equal_approx(float(operable_window_glass_material.get_shader_parameter("interior_view_opacity")), 0.24) or not is_equal_approx(float(operable_window_glass_material.get_shader_parameter("surface_roughness")), 0.22) or not is_equal_approx(float(operable_window_glass_material.get_shader_parameter("surface_metallic")), 0.16) or not is_equal_approx(float(operable_window_glass_material.get_shader_parameter("specular_strength")), 0.72) or not is_equal_approx(float(operable_window_glass_material.get_shader_parameter("fresnel_strength")), 0.82) or operable_window_glass_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94") or bool(operable_window_glass_material.get_shader_parameter("module_grid_enabled")):
		_fail("All conventional window glass panes must reuse the exact skyscraper blue-glass material, independently of their metal sashes.")
		return
	if str(operable_windows.get_meta("finish_detail_stage", "")) != "5.6" or str(operable_windows.get_meta("sash_material_profile", "")) != "satin_anodized_aluminium_with_dark_metal_hardware" or str(operable_window_glass.get_meta("glazing_material_profile", "")) != "transparent_dark_blue_reflective_architectural_glass_shared_game_wide" or not bool(operable_window_glass.get_meta("glazing_is_transparent", false)):
		_fail("The updated glazing must not alter the independent aluminium sash design or transparency state.")
		return
	if str(operable_windows.get_meta("sash_finish_profile", "")) != "four_rail_weather_seals_and_recessed_three_part_pull" or int(operable_windows.get_meta("sash_weather_seal_run_count", -1)) != 4 or int(operable_windows.get_meta("sash_handle_component_count", -1)) != 3:
		_fail("Every reusable sash must include four weather-seal runs and a recessed three-part handle.")
		return
	var window_finish_visual := building.find_child("TestBuildingWindowDetails", true, false) as MeshInstance3D
	if window_finish_visual == null or window_finish_visual.mesh == null or window_finish_visual.mesh.get_surface_count() != 1:
		_fail("Window tracks and frame seals must be in their own perimeter detail batch.")
		return
	if int(building.get_meta("window_finish_render_batch_count", -1)) != 1 or int(window_finish_visual.get_meta("window_horizontal_track_run_count", -1)) != 362 or int(window_finish_visual.get_meta("window_vertical_seal_run_count", -1)) != 362 or int(window_finish_visual.get_meta("window_sill_drip_detail_count", -1)) != 181 or int(window_finish_visual.get_meta("window_finish_detail_component_count", -1)) != 905:
		_fail("Stage 4.6 must finish all 181 room-owned windows with paired tracks, side seals and sill edges in one shared detail batch.")
		return
	if str(window_finish_visual.get_meta("window_finish_profile", "")) != "dual_channel_tracks_compression_seals_and_sill_drip_edge" or window_finish_visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or window_finish_visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or int(window_finish_visual.get_meta("texture_count", -1)) != 0:
		_fail("Window finishing details must remain textureless, shadow-free and part of the low-cost interior detail surface.")
		return
	if not bool(building.get_meta("stage_4_5_preserved", false)) or str(building.get_meta("window_alignment_stage", "")) != "4.5" or str(building.get_meta("window_operability_style", "")) != "two_panel_horizontal_slider_one_fixed_one_movable" or str(building.get_meta("window_finish_stage", "")) != "4.6":
		_fail("Stage 4.6 must preserve Stage 4.5 window alignment and horizontal sliding operation.")
		return
	var window_catalogue: Array = factory.get("window_data")
	if window_catalogue.size() != 181 or int(building.get_meta("window_openable_count", -1)) != 181:
		_fail("The ten-floor window catalogue must contain exactly 181 uniquely positioned, room-owned opening panels.")
		return
	var window_floor_counts: Dictionary = {}
	var window_ids: Dictionary = {}
	var elevation_centres: Dictionary = {}
	var room_window_owner_counts: Dictionary = {}
	for window_record in window_catalogue:
		var window_floor := int(window_record.get("floor_index", -1))
		var window_id := str(window_record.get("window_id", ""))
		var window_elevation := str(window_record.get("elevation", ""))
		var window_axis := int(window_record.get("axis", -1))
		var window_center_along := float(window_record.get("center_along_wall", 0.0))
		var adjacent_room_id := str(window_record.get("adjacent_room_id", ""))
		var frame_center: Vector3 = window_record["frame_center"]
		var pane_center: Vector3 = window_record["pane_center"]
		if window_floor < 0 or window_floor >= 10 or window_id.is_empty() or window_ids.has(window_id):
			_fail("Every opening must have a unique floor-specific window identity.")
			return
		if adjacent_room_id.is_empty():
			_fail("Every window must identify the single room that owns its opening.")
			return
		window_ids[window_id] = true
		room_window_owner_counts[adjacent_room_id] = int(room_window_owner_counts.get(adjacent_room_id, 0)) + 1
		window_floor_counts[window_floor] = int(window_floor_counts.get(window_floor, 0)) + 1
		var expected_y := float(window_floor) * 3.8 + 1.8
		if not is_equal_approx(frame_center.y, expected_y) or not is_equal_approx(pane_center.y, expected_y):
			_fail("Every frame and pane must share the exact same 1.8 m centre datum on each 3.8 m floor level.")
			return
		var allowed_centres: Array = []
		if window_axis == 0:
			var expected_room_layout: Array = factory.call("_get_room_layout_for_floor", window_floor, window_elevation == "front")
			for room_record_value in expected_room_layout:
				var room_record: Dictionary = room_record_value
				if bool(room_record.get("is_main_lobby", false)):
					var lobby_bay_width := float(room_record["right_x"]) - float(room_record["left_x"])
					var lobby_entry_width := float(factory.call("_get_front_entry_door_width"))
					var lobby_window_offset := lobby_entry_width * 0.5 + 3.2 * 0.5 + 0.12
					if lobby_window_offset + 3.2 * 0.5 <= lobby_bay_width * 0.5 - 0.01:
						allowed_centres.append(-lobby_window_offset)
						allowed_centres.append(lobby_window_offset)
				else:
					allowed_centres.append(float(room_record["center_x"]))
		else:
			allowed_centres = factory.call(
				"_get_short_elevation_window_centers_for_floor",
				window_floor,
				float(window_record.get("fixed_wall_position", 0.0))
			)
		if window_axis < 0 or window_axis > 1 or not allowed_centres.has(window_center_along):
			_fail("Every long-wall window must align with its individual room centre; the merged lobby retains two balanced windows.")
			return
		var expected_facade := "rear" if window_axis == 0 and float(window_record["fixed_wall_position"]) < 0.0 else "front" if window_axis == 0 else "left" if float(window_record["fixed_wall_position"]) < 0.0 else "right"
		if window_elevation != expected_facade:
			_fail("Window records must resolve to the correct building elevation.")
			return
		var wall_normal := signf(float(window_record["fixed_wall_position"]))
		var expected_interior_normal := Vector3(0.0, 0.0, -wall_normal) if window_axis == 0 else Vector3(-wall_normal, 0.0, 0.0)
		var window_basis: Basis = window_record["base_basis"]
		if window_basis.z.normalized().dot(expected_interior_normal) < 0.999:
			_fail("%s must mount its sash handle toward the room interior on every elevation." % window_id)
			return
		var half_opening_width := float(building.get_meta("window_opening_width_metres", 0.0)) * 0.5
		if window_axis == 0:
			var room_layout_for_clearance: Array = factory.call("_get_room_layout_for_floor", window_floor, window_elevation == "front")
			var opening_is_inside_one_room := false
			for room_record_value in room_layout_for_clearance:
				var room_record: Dictionary = room_record_value
				if window_center_along - half_opening_width >= float(room_record["left_x"]) + 0.01 and window_center_along + half_opening_width <= float(room_record["right_x"]) - 0.01:
					opening_is_inside_one_room = true
					break
			if not opening_is_inside_one_room:
				_fail("A long-elevation window opening must stay completely inside its individual room bay.")
				return
		elif absf(window_center_along) <= 1.6 + half_opening_width:
			_fail("An end-elevation window must stay fully inside the front or rear room, clear of the central corridor.")
			return
		var frame_offset := absf(float(window_record["frame_normal_position"]) - float(window_record["glass_normal_position"]))
		if not is_equal_approx(frame_offset, 0.095) or not is_equal_approx(float(window_record["glass_width"]), 3.0) or not is_equal_approx(float(window_record["glass_height"]), 2.0):
			_fail("All 181 panes must fit the same 3.0 x 2.04 m inset within their matching perimeter frames.")
			return
		var elevation_key := "%d-%s" % [window_floor, window_elevation]
		elevation_centres[elevation_key] = int(elevation_centres.get(elevation_key, 0)) + 1
	for window_floor_index in range(10):
		var expected_floor_windows := 18 + (1 if window_floor_index == 0 else 0)
		var actual_floor_windows := int(window_floor_counts.get(window_floor_index, 0))
		if actual_floor_windows != expected_floor_windows:
			_fail("Facade window count mismatch on floor %d: expected %d, got %d. Counts=%s" % [window_floor_index, expected_floor_windows, actual_floor_windows, str(window_floor_counts)])
			return
	if room_window_owner_counts.size() != 120:
		_fail("All 120 individual rooms must own at least one of the 181 facade windows.")
		return
	if int(room_window_owner_counts.get("GF-R10", 0)) != 2 or int(room_window_owner_counts.get("GF-R04", 0)) < 1:
		_fail("The lobby may own two windows, but every other ground-floor room must also own at least one.")
		return
	for floor_index in range(10):
		for room_index in range(1, 13):
			var room_id := "GF-R%02d" % room_index if floor_index == 0 else "L%02d-R%02d" % [floor_index + 1, room_index]
			if int(room_window_owner_counts.get(room_id, 0)) < 1:
				_fail("Room %s has no individually assigned window." % room_id)
				return
	for window_floor_index in range(10):
		for facade_name in ["rear", "front", "left", "right"]:
			var elevation_key := "%d-%s" % [window_floor_index, facade_name]
			var expected_count := 3
			if facade_name == "rear":
				var rear_layout_for_count: Array = factory.call("_get_room_layout_for_floor", window_floor_index, false)
				expected_count = rear_layout_for_count.size()
			elif facade_name == "front":
				var front_layout_for_count: Array = factory.call("_get_room_layout_for_floor", window_floor_index, true)
				expected_count = front_layout_for_count.size()
				if window_floor_index == 0:
					expected_count += 1
			if int(elevation_centres.get(elevation_key, 0)) != expected_count:
				_fail("Each room on every facade must have its own aligned window opening.")
				return
	var expected_short_window_centers: Array = factory.call("_get_short_elevation_window_centers")
	var expected_short_window_spacing := float(expected_short_window_centers[3]) - float(expected_short_window_centers[2])
	if not is_equal_approx(float(building.get_meta("window_long_elevation_spacing_metres", 0.0)), 47.6 / 6.0) or not is_equal_approx(float(building.get_meta("window_short_elevation_spacing_metres", 0.0)), expected_short_window_spacing) or not is_equal_approx(float(building.get_meta("window_floor_spacing_metres", 0.0)), 3.8):
		_fail("Long-wall windows must derive from room centres while end-wall spacing and vertical alignment remain consistent.")
		return

	var glazing_material := fixed_glazing_material
	if glazing_material == null or glazing_material.shader == null or not glazing_material.shader.code.contains("ALPHA ="):
		_fail("Window panes must use one shared transparent shader material without textures.")
		return
	if glazing_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or not is_equal_approx(float(glazing_material.get_shader_parameter("surface_roughness")), 0.22) or not is_equal_approx(float(glazing_material.get_shader_parameter("surface_metallic")), 0.16) or bool(glazing_material.get_shader_parameter("module_grid_enabled")):
		_fail("Window panes must retain the shared blue reflective glazing finish without the curtain-wall module grid.")
		return
	if not is_equal_approx(float(glazing_material.get_shader_parameter("specular_strength")), 0.72) or not is_equal_approx(float(glazing_material.get_shader_parameter("fresnel_strength")), 0.82) or glazing_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94"):
		_fail("The shared window-glass material must retain its PBR reflection response.")
		return
	if not bool(building.get_meta("stage_3_2_preserved", false)):
		_fail("Stage 3.3 must preserve all Stage 3.2 window glazing.")
		return
	if int(building.get_meta("front_entry_glass_panel_count", -1)) != 0:
		_fail("The selected solid Metal doors and all fixed entrance infills must contain no glass.")
		return
	if int(building.get_meta("front_entry_fixed_glass_panel_count", -1)) != 0 or int(building.get_meta("front_entry_solid_side_panel_count", -1)) != 0 or int(building.get_meta("front_entry_moving_glass_panel_count", -1)) != 0 or int(building.get_meta("front_entry_moving_solid_panel_count", -1)) != 2 or not bool(building.get_meta("front_entry_building_body_side_regions_are_continuous", false)) or not bool(building.get_meta("front_entry_building_body_above_door_is_continuous", false)):
		_fail("The entrance must contain only the paired solid Metal door leaves; the side and upper areas remain the original building body.")
		return
	if int(building.get_meta("front_entry_door_leaf_count", -1)) != 2:
		_fail("The main entrance must have two glazed sliding door leaves.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_clear_passage_width", 0.0)), 2.20):
		_fail("Normal Push/Pull entry must open both 1.10 metre leaves for a 2.20 metre clear passage.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_wide_clear_passage_width_metres", 0.0)), 2.20):
		_fail("The paired entrance must provide its full 2.20 metre clear opening during normal operation.")
		return
	if str(building.get_meta("front_entry_door_state", "")) != "closed":
		_fail("The main entrance must start closed.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_closed_gap_metres", -1.0)), 0.0):
		_fail("The closed door leaves must meet without a visible gap.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_closed_aperture_coverage_width_metres", 0.0)), 2.20) or not is_equal_approx(float(building.get_meta("front_entry_door_fixed_sidelight_width_metres", -1.0)), 0.0):
		_fail("The paired leaves must close the exact 2.20 metre facade opening; the surrounding facade must not be treated as door infill.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_closed_center_offset_metres", 0.0)), 0.55):
		_fail("The compact 1.10 metre leaves must meet precisely at the centre.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_open_center_offset_metres", 0.0)), 1.10):
		_fail("The active Push/Pull leaf must rotate from its compact outer-edge hinge.")
		return
	if int(building.get_meta("front_entry_frame_component_count", -1)) != 16:
		_fail("The main entrance frame, sliding-leaf rails and pull bars are incomplete.")
		return
	if str(building.get_meta("entry_canopy_finish_profile", "")) != "no_projecting_entrance_canopy":
		_fail("The entrance must keep its integrated frame without restoring a projecting canopy.")
	if int(factory.get_meta("building_render_batch_count", -1)) != 18:
		_fail("The conventional building must use nineteen batches, including the separate perimeter inner shell and window-detail batches.")
		return
	if int(factory.get_meta("building_collision_body_count", -1)) != 1 or not bool(building.get_meta("window_glazing_collision_included", false)):
		_fail("Window panes must be included in the existing shared building collision body.")
		return
	var window_collision_shapes: Array = factory.get("window_collision_shapes")
	var shared_building_collision := building.find_child("TestBuildingCollision", true, false) as StaticBody3D
	if window_collision_shapes.size() != 181 or shared_building_collision == null:
		_fail("All 181 operable windows must have an independently switchable collider on the existing building body.")
		return
	for window_collision_shape in window_collision_shapes:
		if not is_instance_valid(window_collision_shape) or not window_collision_shape is CollisionShape3D or not window_collision_shape.shape is BoxShape3D or window_collision_shape.get_parent() != shared_building_collision:
			_fail("Window colliders must be lightweight box shapes attached to the existing shared building body.")
			return
	if int(building.get_meta("window_collision_shape_count", -1)) != 181 or not bool(building.get_meta("window_panels_share_building_collision_body", false)):
		_fail("Window collision must use one lightweight switchable shape per window without adding physics bodies.")
		return

	var building_mesh_instance_count := 0
	for building_child in building.get_children():
		if building_child is MeshInstance3D:
			building_mesh_instance_count += 1
	if building_mesh_instance_count != 7:
		_fail("The building must retain eight combined mesh nodes, including room identity boards, with the flat ceiling merged into the shared interior-wall mesh.")
		return
	var door_system := building.find_child("EntranceDoorSystem", true, false) as Node3D
	var left_door := building.find_child("EntranceDoorLeafLeft", true, false) as AnimatableBody3D
	var right_door := building.find_child("EntranceDoorLeafRight", true, false) as AnimatableBody3D
	if door_system == null or left_door == null or right_door == null:
		_fail("Both synchronized entrance door leaves must exist.")
		return
	if str(left_door.get_meta("door_role", "")) != "paired_primary" or not bool(left_door.get_meta("normal_entry_leaf", false)) or str(right_door.get_meta("door_role", "")) != "paired_secondary" or not bool(right_door.get_meta("normal_entry_leaf", false)) or bool(right_door.get_meta("independently_operable", true)):
		_fail("Both entrance leaves must be normal paired leaves, with neither leaf independently operated.")
		return
	if str(door_system.get_meta("door_type", "")) != "Push/Pull" or str(door_system.get_meta("door_design", "")) != "Metal" or str(door_system.get_meta("opening_style", "")) != "paired_synchronized_push_pull_swing" or int(door_system.get_meta("normal_entry_leaf_count", -1)) != 2 or int(door_system.get_meta("wide_access_leaf_count", -1)) != 2 or not bool(door_system.get_meta("push_from_exterior_pull_from_interior", false)) or str(door_system.get_meta("leaf_hardware_profile", "")) != "dark_metal_hinges_and_recessed_handles" or str(door_system.get_meta("finish_detail_stage", "")) != "5.6":
		_fail("The main entrance must use the selected default hinged opening type and Metal finish.")
		return
	if int(factory.get_meta("building_door_collision_body_count", -1)) != 2:
		_fail("Both moving door leaves must retain physical collision.")
		return
	if (int(left_door.collision_layer) & 8) == 0 or str(left_door.get_meta("interaction_type", "")) != "entrance_door":
		_fail("The actual sliding entrance leaf must expose its existing physics collider to direct ray interaction.")
		return
	var proximity_sensor := factory.find_child("InteractionProximitySensor", true, false) as Area3D
	var proximity_shape := proximity_sensor.get_node_or_null("InteractionProximityShape") as CollisionShape3D if proximity_sensor != null else null
	var proximity_sphere := proximity_shape.shape as SphereShape3D if proximity_shape != null else null
	if proximity_sensor == null or proximity_sensor.collision_layer != 0 or proximity_sensor.collision_mask != 8 or not proximity_sensor.monitoring or proximity_sphere == null or not is_equal_approx(proximity_sphere.radius, 2.8):
		_fail("World interaction must use a live camera-centred spherical proximity sensor with the approved 2.8 m range.")
		return
	var entrance_obstruction_sensor := door_system.find_child("EntranceDoorObstructionSensor", true, false) as Area3D
	var entrance_obstruction_shape := entrance_obstruction_sensor.get_node_or_null("EntranceDoorObstructionShape") as CollisionShape3D if entrance_obstruction_sensor != null else null
	var entrance_obstruction_box := entrance_obstruction_shape.shape as BoxShape3D if entrance_obstruction_shape != null else null
	if entrance_obstruction_sensor == null or entrance_obstruction_sensor.collision_layer != 0 or entrance_obstruction_sensor.collision_mask != 1 or not entrance_obstruction_sensor.monitoring or entrance_obstruction_box == null or not entrance_obstruction_box.size.is_equal_approx(Vector3(3.6, 2.95, 2.8)):
		_fail("The hinged entrance must have a live obstruction sensor covering the full swing of both leaves.")
		return
	if not bool(door_system.get_meta("automatic_close_enabled", false)) or not is_equal_approx(float(door_system.get_meta("automatic_close_hold_seconds", -1.0)), 4.0) or not bool(entrance_obstruction_sensor.get_meta("reopen_on_obstruction", false)) or not bool(entrance_obstruction_sensor.get_meta("covers_full_leaf_sweep", false)):
		_fail("The entrance door must auto-close after a four-second hold and reopen or hold on obstruction.")
		return
	var entrance_handle_areas := left_door.find_children("*", "Area3D", true, false)
	var secondary_handle_areas := right_door.find_children("*", "Area3D", true, false)
	if entrance_handle_areas.size() != 4 or secondary_handle_areas.size() != 4:
		_fail("Both leaves must expose separate pull targets on their interior and exterior faces.")
		return
	for handle_area_node in entrance_handle_areas + secondary_handle_areas:
		var handle_area := handle_area_node as Area3D
		var handle_shape := handle_area.find_child("EntranceDoorHandleHitShape", true, false) as CollisionShape3D
		if handle_area.collision_layer != 8 or str(handle_area.get_meta("interaction_type", "")) != "entrance_door" or str(handle_area.get_meta("interaction_component", "")) != "door_handle" or handle_shape == null or not (handle_shape.shape is BoxShape3D):
			_fail("Every visible entrance pull must have a matching physics ray target on the world-interaction layer.")
			return
	if factory.find_child("TestFactoryEntranceDoorButton", true, false) != null:
		_fail("The old floating right-side OPEN/CLOSE button must be removed completely.")
		return
	if str(factory.get_meta("room_door_type", "")) != "Push/Pull" or str(building.get_meta("room_door_type", "")) != "Push/Pull":
		_fail("The Test Factory must default to the normal Push/Pull room-door type.")
		return
	var room_doors := building.find_child("AllRoomDoorsMultiMesh", true, false) as MultiMeshInstance3D
	var room_collision_shapes: Array = factory.get("room_door_collision_shapes")
	var room_collision_body := building.find_child("RoomDoorCollisionBody", true, false) as AnimatableBody3D
	var room_opening_targets := building.find_child("RoomDoorOpeningInteractionTargets", true, false) as Area3D
	if room_doors == null or room_doors.multimesh == null or room_doors.multimesh.instance_count != 240:
		_fail("All 120 room-door openings must render as 240 paired solid leaves in one MultiMesh.")
		return
	if room_collision_body == null or room_collision_shapes.size() != 240 or not room_collision_body.sync_to_physics or (int(room_collision_body.collision_layer) & 8) != 0 or str(room_collision_body.get_meta("interaction_type", "")) != "room_door":
		_fail("All 240 room-door leaves must retain physical collision without serving as the contextual ray target.")
		return
	if room_opening_targets == null or int(room_opening_targets.collision_layer) != 8 or int(room_opening_targets.collision_mask) != 0 or room_opening_targets.monitoring or not room_opening_targets.monitorable or room_opening_targets.get_child_count() != 120 or str(room_opening_targets.get_meta("interaction_target_profile", "")) != "fixed_doorway_aperture_for_open_and_closed_states":
		_fail("Every room doorway must retain a fixed, non-blocking contextual target through both open and closed states.")
		return
	for room_shape in room_collision_shapes:
		if int(room_shape.get_meta("interaction_index", -1)) < 0:
			_fail("Every room-door collider must identify the physical room door it belongs to.")
			return
	for room_collision_shape in room_collision_shapes:
		if not is_instance_valid(room_collision_shape) or not room_collision_shape.shape is BoxShape3D or room_collision_shape.get_parent() != room_collision_body or room_collision_shape.disabled:
			_fail("Every room-door leaf must retain an enabled box collider on the shared animated room-door body.")
			return
	if str(room_doors.get_meta("opening_style", "")) != "double_leaf_center_split_hinged_swing_into_room" or str(room_doors.get_meta("panel_style", "")) != "paired_solid_security_panels_with_center_meeting_lever_handles_and_six_compact_hinges":
		_fail("All 120 room doors must use solid double leaves that meet at the centre and swing apart.")
		return
	if int(room_doors.get_meta("door_count", -1)) != 120 or int(room_doors.get_meta("leaf_count", -1)) != 240:
		_fail("Every room doorway must contain exactly two separately animated solid door leaves.")
		return
	var hinge_dimensions: Array = room_doors.get_meta("hinge_plate_dimensions_metres", [])
	if hinge_dimensions.size() != 3 or float(hinge_dimensions[0]) > 0.035 or float(hinge_dimensions[1]) > 0.095 or float(hinge_dimensions[2]) > 0.012:
		_fail("Door hinges must use the new compact, low-profile dimensions.")
		return
	if int(room_doors.get_meta("hinge_count_per_door", -1)) != 6 or int(room_doors.get_meta("hinge_count_per_leaf", -1)) != 3 or int(room_doors.get_meta("hinge_count", -1)) != 720 or int(room_doors.get_meta("handle_face_count", -1)) != 480 or not is_equal_approx(float(room_doors.get_meta("swing_angle_degrees", -1.0)), 90.0):
		_fail("Every double door must have six small hinges, four handle faces and a ninety-degree inward swing.")
		return
	if str(building.get_meta("room_door_opening_style", "")) != "double_leaf_center_split_hinged_swing_into_room" or int(building.get_meta("room_door_leaf_count", -1)) != 240 or int(building.get_meta("room_door_hinge_count", -1)) != 720 or int(building.get_meta("room_door_handle_face_count", -1)) != 480:
		_fail("The building-wide double-leaf door hardware and opening metadata is incomplete.")
		return
	if int(building.get_meta("room_door_hardware_render_batch_count", -1)) != 1 or int(building.get_meta("room_door_collision_shape_count", -1)) != 240 or str(building.get_meta("room_door_collision_policy", "")) != "animated_leaf_colliders_follow_visible_door_panels":
		_fail("Door hardware must remain one render batch while all 240 animated leaves retain matching physical collision.")
		return
	if room_doors.multimesh.mesh == null or room_doors.multimesh.mesh.get_surface_count() != 1 or room_doors.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or room_doors.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("All room doors must remain one textureless, shadow-free MultiMesh surface.")
		return
	var room_door_material := room_doors.material_override as StandardMaterial3D
	if room_door_material == null or room_door_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not room_door_material.vertex_color_use_as_albedo or room_door_material.albedo_texture != null:
		_fail("The room doors must use one opaque, untextured vertex-coloured material.")
		return
	if str(room_doors.get_meta("door_design", "")) != "Metal" or not is_equal_approx(room_door_material.roughness, 0.52) or not is_equal_approx(room_door_material.metallic, 0.34) or not room_door_material.clearcoat_enabled or not is_equal_approx(room_door_material.clearcoat, 0.10) or str(room_doors.get_meta("finish_detail_stage", "")) != "5.6" or str(room_doors.get_meta("surface_finish_profile", "")) != "satin_finished_brushed_metal_panels" or str(room_doors.get_meta("hardware_finish_profile", "")) != "dark_metal_hinges_and_recessed_handles":
		_fail("Room doors must have finished satin panels and dark metallic hinges and handles.")
		return
	if int(building.get_meta("room_door_count", -1)) != 120 or int(building.get_meta("room_doors_per_floor", -1)) != 12 or int(building.get_meta("first_floor_room_door_count", -1)) != 12:
		_fail("Every floor must have twelve room doors, including the merged lobby.")
		return
	var room_identity_catalogue: Array = building.get_meta("room_identity_catalogue", [])
	if room_identity_catalogue.size() != 120 or int(building.get_meta("room_identity_catalogue_count", -1)) != 120:
		_fail("Every physical room must have exactly one functional identity record.")
		return
	if int(building.get_meta("room_identity_floor_count", -1)) != 10 or int(building.get_meta("room_identity_floor_profile_count", -1)) != 10:
		_fail("All ten floors must have distinct departmental identity profiles.")
		return
	var identity_floor_counts: Dictionary = {}
	var identity_room_ids: Dictionary = {}
	var lobby_identity_count := 0
	for identity_record in room_identity_catalogue:
		var identity_floor := int(identity_record.get("floor_index", -1))
		var identity_room_id := str(identity_record.get("room_id", ""))
		var identity_purpose := str(identity_record.get("room_purpose", ""))
		var identity_floor_name := str(identity_record.get("floor_name", ""))
		var identity_profile := str(identity_record.get("layout_profile", ""))
		if identity_floor < 0 or identity_floor >= 10 or identity_room_id.is_empty() or identity_purpose.is_empty() or identity_floor_name.is_empty() or identity_profile.is_empty():
			_fail("Every room identity must include a floor, unique ID, purpose and layout profile.")
			return
		if identity_room_ids.has(identity_room_id):
			_fail("Room identity IDs must be unique throughout the ten-floor building.")
			return
		identity_room_ids[identity_room_id] = true
		identity_floor_counts[identity_floor] = int(identity_floor_counts.get(identity_floor, 0)) + 1
		if bool(identity_record.get("is_main_lobby", false)):
			lobby_identity_count += 1
			var identity_position: Vector3 = identity_record["position"]
			if identity_purpose != "Main Lobby" or identity_floor != 0 or not is_equal_approx(identity_position.x, 0.0) or not is_equal_approx(identity_position.z, 1.6):
				_fail("The merged entrance room must be identified as the central ground-floor Main Lobby.")
				return
	if lobby_identity_count != 1 or int(identity_floor_counts.get(0, 0)) != 12:
		_fail("The ground floor must identify one merged Main Lobby and eleven other rooms.")
		return
	for identity_floor_index in range(1, 10):
		if int(identity_floor_counts.get(identity_floor_index, 0)) != 12:
			_fail("Every upper floor must keep twelve separately identified rooms.")
			return
	var room_identity_visual := building.find_child("TestBuildingRoomIdentityArchitecture", true, false) as MeshInstance3D
	if room_identity_visual == null or room_identity_visual.mesh == null or room_identity_visual.mesh.get_surface_count() != 1:
		_fail("Room identities must be expressed through one combined architectural feature mesh.")
		return
	if int(room_identity_visual.get_meta("room_panel_count", -1)) != 119 or int(room_identity_visual.get_meta("lobby_feature_wall_count", -1)) != 1 or int(room_identity_visual.get_meta("floor_profile_count", -1)) != 10:
		_fail("The room identity mesh must include 119 room panels, one lobby feature wall and ten floor profiles.")
		return
	if int(room_identity_visual.get_meta("lobby_wall_panel_count", -1)) != 2 or int(room_identity_visual.get_meta("lobby_front_entry_blocker_count", -1)) != 0:
		_fail("The lobby must have two wall-mounted feature boards and no board in the entrance doorway.")
		return
	if str(room_identity_visual.get_meta("lobby_wall_panel_mount_profile", "")) != "two_bay_lobby_boards_on_verified_window_clear_solid_wall_spans":
		_fail("Lobby boards must use verified solid wall spans, not assume a facade edge is a partition.")
		return
	if int(room_identity_visual.get_meta("lobby_merged_bay_count", -1)) != 2:
		_fail("The entrance lobby must remain explicitly represented as one merged two-bay room.")
		return
	var lobby_width := float(room_identity_visual.get_meta("lobby_merged_width_metres", 0.0))
	var lobby_standard_bay_width := float(room_identity_visual.get_meta("lobby_standard_bay_width_metres", 0.0))
	if lobby_width <= 0.0 or lobby_standard_bay_width <= 0.0 or not is_equal_approx(lobby_width, lobby_standard_bay_width * 2.0):
		_fail("The entrance room board sizing must use the complete two-standard-bay lobby width.")
		return

	var room_panel_layouts: Array = room_identity_visual.get_meta("room_panel_layouts", [])
	if room_panel_layouts.size() != 119:
		_fail("Every standard room with a usable solid wall must receive one room-sized identity board.")
		return
	for room_panel_variant in room_panel_layouts:
		var panel_layout: Dictionary = room_panel_variant
		var room_width := float(panel_layout.get("room_width_metres", 0.0))
		var room_depth := float(panel_layout.get("room_depth_metres", 0.0))
		var panel_width := float(panel_layout.get("panel_width_metres", 0.0))
		var panel_height := float(panel_layout.get("panel_height_metres", 0.0))
		var expected_panel_dimensions: Dictionary = factory.call("_get_room_identity_panel_dimensions", room_width, room_depth, false)
		var expected_panel_width := float(expected_panel_dimensions.get("panel_width_metres", 0.0))
		var inward_sign := float(panel_layout.get("inward_sign", 0.0))
		var wall_face_x := float(panel_layout.get("wall_face_x", 0.0))
		var panel_back_face_x := float(panel_layout.get("panel_back_face_x", 0.0))
		var panel_front_face_x := float(panel_layout.get("panel_front_face_x", 0.0))
		var mount_type := str(panel_layout.get("mount_surface_type", ""))
		if room_width <= 0.5 or room_depth <= 0.5 or panel_height <= 0.4 or not is_equal_approx(panel_width, expected_panel_width):
			_fail("Room identity boards must scale from each room's real width and depth.")
			return
		if float(panel_layout.get("room_depth_clearance_metres", -1.0)) < 0.0 or float(panel_layout.get("mount_gap_metres", 99.0)) > 0.0021:
			_fail("Room identity boards must remain inside the room and directly seated against the supporting wall.")
			return
		if absf(panel_back_face_x - wall_face_x) > 0.0021 or (panel_front_face_x - wall_face_x) * inward_sign <= 0.0:
			_fail("Each room board's back must meet its wall and its finished face must project into the room.")
			return
		if not bool(panel_layout.get("wall_support_verified", false)) or not ["shared_internal_partition", "window_free_exterior_end_wall_segment"].has(mount_type):
			_fail("Every room board must be attached to a verified physical wall span.")
			return
		if not bool(panel_layout.get("window_clearance_verified", false)) or bool(panel_layout.get("sits_on_window_opening", true)) or not bool(factory.call("_room_identity_panel_clear_of_windows", panel_layout)):
			_fail("A room board must never overlap a real window opening, regardless of building footprint.")
			return

	var lobby_panel_layouts: Array = room_identity_visual.get_meta("lobby_wall_panel_layouts", [])
	var lobby_panel_x_positions: Array = room_identity_visual.get_meta("lobby_wall_panel_mount_x_positions", [])
	if lobby_panel_layouts.size() != 2 or lobby_panel_x_positions.size() != 2:
		_fail("The merged two-bay lobby must have two separate wall-mounted boards where its two solid side walls are available.")
		return
	for lobby_panel_variant in lobby_panel_layouts:
		var lobby_panel_layout: Dictionary = lobby_panel_variant
		var lobby_room_width := float(lobby_panel_layout.get("room_width_metres", 0.0))
		var lobby_room_depth := float(lobby_panel_layout.get("room_depth_metres", 0.0))
		var lobby_panel_width := float(lobby_panel_layout.get("panel_width_metres", 0.0))
		var expected_lobby_dimensions: Dictionary = factory.call("_get_room_identity_panel_dimensions", lobby_room_width, lobby_room_depth, true)
		var expected_lobby_width := float(expected_lobby_dimensions.get("panel_width_metres", 0.0))
		var lobby_inward_sign := float(lobby_panel_layout.get("inward_sign", 0.0))
		var lobby_wall_face_x := float(lobby_panel_layout.get("wall_face_x", 0.0))
		var lobby_back_face_x := float(lobby_panel_layout.get("panel_back_face_x", 0.0))
		var lobby_front_face_x := float(lobby_panel_layout.get("panel_front_face_x", 0.0))
		var lobby_mount_type := str(lobby_panel_layout.get("mount_surface_type", ""))
		if lobby_panel_width <= 0.5 or not is_equal_approx(lobby_panel_width, expected_lobby_width) or float(lobby_panel_layout.get("panel_height_metres", 0.0)) <= 0.4:
			_fail("Lobby feature boards must scale from the complete merged two-bay room dimensions.")
			return
		if float(lobby_panel_layout.get("room_depth_clearance_metres", -1.0)) < 0.0 or absf(lobby_back_face_x - lobby_wall_face_x) > 0.0021 or float(lobby_panel_layout.get("mount_gap_metres", 99.0)) > 0.0021:
			_fail("Lobby boards must have no gap behind them and must sit directly against the wall.")
			return
		if (lobby_front_face_x - lobby_wall_face_x) * lobby_inward_sign <= 0.0 or not bool(lobby_panel_layout.get("wall_support_verified", false)) or not ["shared_internal_partition", "window_free_exterior_end_wall_segment"].has(lobby_mount_type):
			_fail("Lobby boards must face into the lobby from an actual solid wall, not a glazed facade.")
			return
		if not bool(lobby_panel_layout.get("window_clearance_verified", false)) or bool(lobby_panel_layout.get("sits_on_window_opening", true)) or not bool(factory.call("_room_identity_panel_clear_of_windows", lobby_panel_layout)):
			_fail("The merged lobby's boards must remain clear of every generated window opening.")
			return
		if int(lobby_panel_layout.get("merged_lobby_bay_count", 2)) != 2 or not is_equal_approx(float(lobby_panel_layout.get("merged_lobby_width_metres", 0.0)), lobby_width):
			_fail("Both entrance boards must use the same merged two-bay lobby boundary data.")
			return
	var first_lobby_layout: Dictionary = lobby_panel_layouts[0]
	var second_lobby_layout: Dictionary = lobby_panel_layouts[1]
	if not is_equal_approx(float(lobby_panel_x_positions[0]), float(first_lobby_layout["panel_center_x"])) or not is_equal_approx(float(lobby_panel_x_positions[1]), float(second_lobby_layout["panel_center_x"])):
		_fail("Lobby board position metadata must match the generated board geometry.")
		return
	if not is_equal_approx(float(room_identity_visual.get_meta("lobby_wall_panel_center_z", -1.0)), float(first_lobby_layout["panel_center_z"])):
		_fail("Lobby board depth metadata must match the actual mounted panel position.")
		return

	var merged_neighbour_mounts: Array = room_identity_visual.get_meta("merged_lobby_neighbour_panel_mount_x_positions", [])
	if merged_neighbour_mounts.size() != 2:
		_fail("The adjacent lobby rooms must keep their own separate identity boards.")
		return

	var identity_dimensions_start := factory_source.find("func _get_room_identity_panel_dimensions(")
	var window_clearance_start := factory_source.find("func _room_identity_panel_clear_of_windows(")
	var end_wall_start := factory_source.find("func _get_room_identity_end_wall_layout(")
	var room_fit_source_start := factory_source.find("func _get_room_identity_panel_layout(")
	var lobby_fit_source_start := factory_source.find("func _get_lobby_identity_panel_layout(")
	var identity_builder_start := factory_source.find("func _build_room_identity_architecture(")
	var lobby_function_start := factory_source.find("func _append_lobby_identity_wall(")
	var room_panel_function_start := factory_source.find("func _append_room_identity_panel(")
	var identity_builder_end := factory_source.find("\n\nfunc _append_lobby_identity_wall(", identity_builder_start)
	var lobby_function_end := factory_source.find("\n\nfunc _append_room_identity_panel(", lobby_function_start)
	if identity_dimensions_start < 0 or window_clearance_start <= identity_dimensions_start or end_wall_start <= window_clearance_start or room_fit_source_start <= end_wall_start or lobby_fit_source_start <= room_fit_source_start or identity_builder_start < 0 or identity_builder_end <= identity_builder_start or lobby_function_start < 0 or lobby_function_end <= lobby_function_start or room_panel_function_start < 0:
		_fail("The room identity sizing, window-exclusion and wall-support helpers could not be verified.")
		return
	var dimension_source := factory_source.substr(identity_dimensions_start, window_clearance_start - identity_dimensions_start)
	var window_clearance_source := factory_source.substr(window_clearance_start, end_wall_start - window_clearance_start)
	var end_wall_source := factory_source.substr(end_wall_start, room_fit_source_start - end_wall_start)
	var identity_builder_source := factory_source.substr(identity_builder_start, identity_builder_end - identity_builder_start)
	var lobby_function_source := factory_source.substr(lobby_function_start, lobby_function_end - lobby_function_start)
	var lobby_fit_source_end := factory_source.find("\n\nfunc _build_room_identity_architecture(", lobby_fit_source_start)
	if lobby_fit_source_end <= lobby_fit_source_start:
		_fail("The merged lobby fitting helper could not be isolated.")
		return
	var lobby_fit_source := factory_source.substr(lobby_fit_source_start, lobby_fit_source_end - lobby_fit_source_start)
	var room_panel_function_source := factory_source.substr(room_panel_function_start)
	if not dimension_source.contains("room_width * width_factor") or not dimension_source.contains("room_depth * 0.58"):
		_fail("Board dimensions must be derived from both room width and room depth.")
		return
	if not window_clearance_source.contains("window_data") or not window_clearance_source.contains("window_record") or not window_clearance_source.contains("overlaps_x") or not window_clearance_source.contains("overlaps_z") or not window_clearance_source.contains("ROOM_IDENTITY_WINDOW_CLEARANCE_METRES"):
		_fail("Board placement must check real window-opening bounds with a safety margin.")
		return
	if not end_wall_source.contains("blocked_intervals") or not end_wall_source.contains("free_segments") or not end_wall_source.contains("window_free_exterior_end_wall_segment"):
		_fail("Exterior fallback boards must be fitted only to solid wall gaps between actual windows.")
		return
	if not identity_builder_source.contains("_get_room_identity_panel_layout(room_record)") or not identity_builder_source.contains("room_panel_layouts.append(panel_layout)") or not identity_builder_source.contains("room_panel_layouts.duplicate(true)"):
		_fail("The building must apply and retain the verified room-board layouts.")
		return
	if not lobby_function_source.contains("_get_lobby_identity_panel_layout(float(wall_side), floor_y, lobby_record)") or not lobby_fit_source.contains("_get_room_identity_end_wall_layout(") or not lobby_fit_source.contains("merged_bay_count"):
		_fail("Lobby boards must use the merged lobby bounds and only verified solid wall spans.")
		return
	if not room_panel_function_source.contains("panel_front_x + inward_sign") or not room_panel_function_source.contains("panel_width * 0.70"):
		_fail("Room-board trim must stay attached to the exposed board face as the panel scales.")
		return

	var baseline_room_dimensions: Dictionary = factory.call("_get_room_identity_panel_dimensions", 8.0, 14.0, false)
	var narrow_room_dimensions: Dictionary = factory.call("_get_room_identity_panel_dimensions", 2.2, 14.0, false)
	var shallow_room_dimensions: Dictionary = factory.call("_get_room_identity_panel_dimensions", 8.0, 3.0, false)
	if (
		float(narrow_room_dimensions.get("panel_width_metres", 0.0)) >= float(baseline_room_dimensions.get("panel_width_metres", 0.0)) - 0.001
		or float(shallow_room_dimensions.get("panel_width_metres", 0.0)) >= float(baseline_room_dimensions.get("panel_width_metres", 0.0)) - 0.001
	):
		_fail("Room identity boards must shrink when either their room width or room depth is reduced.")
		return
	var merged_lobby_dimensions: Dictionary = factory.call("_get_room_identity_panel_dimensions", lobby_standard_bay_width * 2.0, 14.0, true)
	if not is_equal_approx(float(merged_lobby_dimensions.get("panel_width_metres", 0.0)), minf(4.80, minf(lobby_standard_bay_width * 2.0 * 0.60, 14.0 * 0.58))):
		_fail("Entrance board sizing must use the full width of both merged standard bays.")
		return
	if int(room_identity_visual.get_meta("texture_count", -1)) != 0 or room_identity_visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or room_identity_visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("Room identity architecture must remain textureless and add no shadow or GI cost.")
		return
	var room_identity_material := room_identity_visual.material_override as StandardMaterial3D
	if room_identity_material == null or room_identity_material.albedo_texture != null or room_identity_material.albedo_color != Color("#879B99"):
		_fail("All room identity panels must use the single shared muted architectural finish.")
		return
	if int(building.get_meta("room_identity_render_batch_count", -1)) != 1 or int(building.get_meta("room_identity_material_count", -1)) != 1:
		_fail("The entire room identity system must use one render batch and one shared material.")
		return
	var room_door_data: Array = factory.get("room_door_data")
	var room_hinge_verified_count := 0
	for room_door_index in range(room_door_data.size()):
		var room_record: Dictionary = room_door_data[room_door_index]
		var room_origin: Vector3 = room_record["position"]
		for leaf_index in range(2):
			var closed_transform: Transform3D = factory.call("_get_room_door_leaf_transform", room_door_index, leaf_index, 0.0)
			var open_transform: Transform3D = factory.call("_get_room_door_leaf_transform", room_door_index, leaf_index, 1.0)
			var expected_hinge_x := -1.1 if leaf_index == 0 else 1.1
			var expected_hinge := room_origin + Vector3(expected_hinge_x, 0.0, 0.0)
			var closed_hinge := closed_transform * Vector3(-0.55, 0.0, 0.0)
			var open_hinge := open_transform * Vector3(-0.55, 0.0, 0.0)
			var opened_forward: Vector3 = open_transform.basis * Vector3.RIGHT
			var record_hinge: Vector3 = room_record["left_hinge_position"] if leaf_index == 0 else room_record["right_hinge_position"]
			var closed_centre_edge: Vector3 = closed_transform * Vector3(0.55, 0.0, 0.0)
			if str(room_record.get("hinge_side", "")) != "outer_edges" or not record_hinge.is_equal_approx(expected_hinge) or not closed_hinge.is_equal_approx(expected_hinge) or not open_hinge.is_equal_approx(expected_hinge):
				_fail("Both door leaves must rotate around their fixed outer hinges without drifting out of the frame.")
				return
			if not closed_centre_edge.is_equal_approx(room_origin):
				_fail("The two solid door leaves must meet precisely at the centre line when closed.")
				return
			if room_origin.z > 0.0 and opened_forward.z < 0.99:
				_fail("Both front-row door leaves must swing into their rooms, away from the corridor.")
				return
			if room_origin.z < 0.0 and opened_forward.z > -0.99:
				_fail("Both rear-row door leaves must swing into their rooms, away from the corridor.")
				return
		room_hinge_verified_count += 1
	if room_hinge_verified_count != 120:
		_fail("The paired hinge positions and swing directions must be configured for all 120 room entrances.")
		return
	var floor_door_counts: Dictionary = {}
	var first_floor_front_door_count := 0
	var first_floor_rear_door_count := 0
	var merged_center_door_found := false
	var old_left_door_found := false
	var old_right_door_found := false
	for door_record in room_door_data:
		var door_origin: Vector3 = door_record["position"]
		var door_floor := roundi(door_origin.y / 3.8)
		floor_door_counts[door_floor] = int(floor_door_counts.get(door_floor, 0)) + 1
		if door_floor == 0 and is_equal_approx(door_origin.z, 1.6):
			first_floor_front_door_count += 1
			if is_equal_approx(door_origin.x, 0.0):
				merged_center_door_found = true
			if is_equal_approx(door_origin.x, -4.0):
				old_left_door_found = true
			if is_equal_approx(door_origin.x, 4.0):
				old_right_door_found = true
		elif door_floor == 0 and is_equal_approx(door_origin.z, -1.6):
			first_floor_rear_door_count += 1
	if first_floor_front_door_count != 5 or first_floor_rear_door_count != 7 or not merged_center_door_found or old_left_door_found or old_right_door_found:
		_fail("The entrance-side pair must have one centered door; the rear-side rooms keep their normal doors.")
		return
	if int(floor_door_counts.get(0, 0)) != 12:
		_fail("The ground floor must have twelve doors, counting the merged lobby as one room.")
		return
	for floor_index in range(1, 10):
		if int(floor_door_counts.get(floor_index, 0)) != 12:
			_fail("All upper floors must retain their original twelve room doors.")
			return
	if not factory_source.contains("func _append_room_row_dividers") or not factory_source.contains("_get_room_layout_for_floor(floor_index, is_front_row)"):
		_fail("The shared wall between the two entrance-side rooms must be removed only on the first floor.")
		return
	var divider_wall_append_count := factory_source.split("func _append_room_row_dividers").size() - 1
	if divider_wall_append_count != 1:
		_fail("Stage 4.2 must preserve both the front and rear vertical room-divider wall geometry.")
		return
	var expected_room_door_top := float(building.get_meta("floor_to_floor_height_metres", 0.0)) * (int(building.get_meta("floor_count", 0)) - 1) + float(building.get_meta("room_door_height_metres", 0.0))
	for room_collision_shape in room_collision_shapes:
		var room_box := room_collision_shape.shape as BoxShape3D
		if not is_equal_approx(room_box.size.x, 1.1) or not is_equal_approx(room_box.size.y, 2.4) or not is_equal_approx(room_box.size.z, 0.34):
			_fail("Each room-door leaf collider must match its 1.1 by 2.4 metre panel and clearance depth.")
			return
		if room_collision_shape.position.y < 0.0 or room_collision_shape.position.y > expected_room_door_top:
			_fail("Room-door leaf collision must cover the ten-floor building without oversized panels.")
			return
	if int(factory.get_meta("room_door_collision_body_count", -1)) != 1 or not room_collision_body.sync_to_physics:
		_fail("All room-door leaf collision must be synchronized by one shared animated physics body.")
		return
	if int(building.get_meta("room_door_render_batch_count", -1)) != 1:
		_fail("All 120 room doors must be rendered through one MultiMesh batch.")
		return
	print("TFSMOKE_STAGE: ROOM_DOOR_DATA_CHECKED")
	var nearby_test_player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	nearby_test_player.position = Vector3(-19.8, 0.0, -1.6)
	if not bool(factory.call("_handle_world_component_interaction", room_opening_targets, 0)):
		_fail("Tapping a room door panel must directly open that exact door without a floating action control.")
		return
	if not bool(factory.get("room_door_open_states").get(0, false)) or room_collision_shapes[0].disabled or room_collision_shapes[1].disabled:
		_fail("Opening a room door must animate both physical door leaves without disabling their colliders.")
		return
	if str(factory.call("_get_world_interaction_action", room_opening_targets, 0)) != "Close":
		_fail("An open room door must show the short Close action.")
		return
	factory.call("_set_room_door_visual_progress", 1.0, 0)
	for leaf_index in range(2):
		var opened_leaf_transform: Transform3D = factory.call("_get_room_door_leaf_transform", 0, leaf_index, 1.0)
		var expected_collider_transform := opened_leaf_transform * Transform3D(Basis.IDENTITY, Vector3.UP * 1.2)
		if not room_collision_shapes[leaf_index].transform.is_equal_approx(expected_collider_transform):
			_fail("Each room-door physics collider must follow its matching visible leaf throughout the swing.")
			return
	if not bool(factory.call("_handle_world_component_interaction", room_opening_targets, 0)):
		_fail("Tapping the same open door leaf must close that door again.")
		return
	if bool(factory.get("room_door_open_states").get(0, true)):
		_fail("The same room door must close when its contextual action is activated again.")
		return
	if str(factory.call("_get_world_interaction_action", room_opening_targets, 0)) != "Open":
		_fail("A closed room door must show the short Open action.")
		return
	factory.call("_set_room_door_visual_progress", 0.0, 0)
	factory.call("_finish_room_door_close", 0)
	if room_collision_shapes[0].disabled or room_collision_shapes[1].disabled:
		_fail("Closing a hinged room door must leave both leaf colliders enabled at the closed position.")
		return
	var closed_room_left_transform: Transform3D = factory.call("_get_room_door_leaf_transform", 0, 0, 0.0)
	var closed_room_right_transform: Transform3D = factory.call("_get_room_door_leaf_transform", 0, 1, 0.0)
	var closed_room_progress := float(factory.get("room_door_progress").get(0, -1.0))
	var expected_closed_room_position: Vector3 = room_door_data[0]["position"]
	var closed_left_meeting_edge: Vector3 = closed_room_left_transform * Vector3(0.55, 0.0, 0.0)
	var closed_right_meeting_edge: Vector3 = closed_room_right_transform * Vector3(0.55, 0.0, 0.0)
	if not closed_left_meeting_edge.is_equal_approx(expected_closed_room_position) or not closed_right_meeting_edge.is_equal_approx(expected_closed_room_position) or not is_equal_approx(closed_room_progress, 0.0):
		_fail("A closed double door must return both leaves to the exact centre seam and zero animation progress.")
		return
	if str(building.get_meta("front_entry_door_type", "")) != "Push/Pull" or str(building.get_meta("front_entry_door_design", "")) != "Metal" or str(building.get_meta("front_entry_door_opening_style", "")) != "paired_synchronized_push_pull_swing":
		_fail("The entrance must expose synchronized paired Push/Pull opening architecture.")
		return
	if not is_equal_approx(left_door.position.x, -1.10) or not is_equal_approx(right_door.position.x, 1.10):
		_fail("The compact leaves must use outer-edge pivots only 1.10 metres apart.")
		return
	var left_entrance_visual := left_door.find_child("EntranceDoorLeafVisual", true, false) as MeshInstance3D
	var right_entrance_visual := right_door.find_child("EntranceDoorLeafVisual", true, false) as MeshInstance3D
	if left_entrance_visual == null or right_entrance_visual == null or not is_equal_approx(left_entrance_visual.position.x, 0.55) or not is_equal_approx(right_entrance_visual.position.x, -0.55):
		_fail("The two hinged entrance panels must meet cleanly at the centre while rotating from their outer hinges.")
		return
	for door_leaf in [left_door, right_door]:
		var door_visual := door_leaf.find_child("EntranceDoorLeafVisual", true, false) as MeshInstance3D
		var door_collision := door_leaf.find_child("EntranceDoorLeafCollision", true, false) as CollisionShape3D
		var actual_collision_size := (door_collision.shape as BoxShape3D).size if door_collision != null and door_collision.shape is BoxShape3D else Vector3.ZERO
		if door_visual == null or door_visual.mesh == null or door_visual.mesh.get_surface_count() != 1:
			_fail("Each moving door must use one combined frame-and-glass mesh surface.")
			return
		var door_material := door_visual.material_override as StandardMaterial3D
		if door_material == null or not door_material.vertex_color_use_as_albedo or door_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or door_visual.get_meta("door_design", "") != "Metal":
			_fail("The default Metal entrance must use its opaque, textureless vertex-coloured finish.")
			return
		if not door_material.clearcoat_enabled or not is_equal_approx(door_material.roughness, 0.52) or not is_equal_approx(door_material.metallic, 0.34) or not is_equal_approx(door_material.clearcoat, 0.12) or str(door_visual.get_meta("finish_detail_stage", "")) != "5.6":
			_fail("Moving entrance doors must use the selected finished Metal surface profile.")
			return
		if door_collision == null or not door_collision.shape is BoxShape3D or not actual_collision_size.is_equal_approx(Vector3(1.10, 2.65, 0.14)):
			_fail("Each compact Push/Pull leaf must physically cover its own 1.10 metre opening.")
			return
		if not door_leaf.sync_to_physics:
			_fail("Door collision transforms must synchronize with physics.")
			return
	if collision_shape.shape == null or not collision_shape.shape is ConcavePolygonShape3D:
		_fail("The building must retain one combined static mesh collider.")
		return
	if building.find_child("InteriorFitOut", true, false) != null or building.find_child("Furniture", true, false) != null:
		_fail("The test building must not contain fit-out or furniture nodes.")
		return

	var player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	var camera := factory.find_child("CharacterViewCamera", true, false) as Camera3D
	var interaction_manager := factory.find_child("WorldInteractionManager", true, false) as Node
	var interaction_button := factory.find_child("WorldInteractionButton", true, false) as Button
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	var back_button := factory.find_child("TestFactoryBackButton", true, false) as Button
	var run_button := factory.find_child("TestFactoryRunButton", true, false) as Button
	var jump_button := factory.find_child("TestFactoryJumpButton", true, false) as Button
	var bend_button := factory.find_child("TestFactoryBendButton", true, false) as Button
	var player_collision := player.find_child("Humanoid_Collision", true, false) as CollisionShape3D if player != null else null
	if player == null or player_collision == null:
		_fail("The first-person player controller is missing.")
		return
	if camera == null or joystick == null or back_button == null or run_button == null or jump_button == null or bend_button == null or interaction_manager == null or interaction_button == null or not camera.current:
		_fail("Test Factory is missing its camera, movement controls or contextual interaction system.")
		return
	if interaction_button.visible or not bool(interaction_button.get_meta("contextual_interaction_button", false)) or str(interaction_button.get_meta("control_side", "")) != "right":
		_fail("The single compact contextual action button must start hidden and remain on the right side.")
		return
	if interaction_button.custom_minimum_size != Vector2(82.0, 82.0) or not bool(interaction_button.get_meta("round_action_button", false)) or not bool(interaction_button.get_meta("matches_movement_action_button_size", false)):
		_fail("The contextual interaction control must be the same 82×82 circular button size as the movement controls.")
		return
	var interaction_manager_script := interaction_manager.get_script() as Script
	if interaction_manager_script == null or not interaction_manager_script.source_code.contains("project_ray_normal") or not interaction_manager_script.source_code.contains("OCCLUSION_SURFACE_TOLERANCE") or not interaction_manager_script.source_code.contains("refresh_target()"):
		_fail("The shared interaction manager must use camera-centre ray selection, line-of-sight checks and live target refresh.")
		return
	if not jump_button.pressed.is_connected(Callable(factory, "_request_jump")):
		_fail("JUMP must be connected to the player jump action.")
		return
	if not bend_button.toggle_mode or not bend_button.toggled.is_connected(Callable(factory, "_set_bend_pressed")):
		_fail("BEND must be a working tap-to-toggle movement control.")
		return
	if str(jump_button.get_meta("control_side", "")) != "left" or str(bend_button.get_meta("control_side", "")) != "left":
		_fail("JUMP and BEND must remain in the left-side movement section.")
		return
	var jump_normal_style := jump_button.get_theme_stylebox("normal") as StyleBoxFlat
	var bend_normal_style := bend_button.get_theme_stylebox("normal") as StyleBoxFlat
	var movement_run_style := run_button.get_theme_stylebox("normal") as StyleBoxFlat
	var interaction_normal_style := interaction_button.get_theme_stylebox("normal") as StyleBoxFlat
	if jump_normal_style == null or bend_normal_style == null or movement_run_style == null or interaction_normal_style == null or jump_normal_style.bg_color != movement_run_style.bg_color or bend_normal_style.bg_color != movement_run_style.bg_color or interaction_normal_style.bg_color != movement_run_style.bg_color:
		_fail("JUMP, BEND and the contextual interaction control must share the same circular action-button palette.")
		return
	if jump_button.custom_minimum_size != Vector2(82.0, 82.0) or bend_button.custom_minimum_size != Vector2(82.0, 82.0) or run_button.custom_minimum_size != Vector2(82.0, 82.0):
		_fail("JUMP, BEND and RUN must retain their shared 82×82 circular size.")
		return
	if not factory.get_script().source_code.contains("const LOOK_SENSITIVITY := 0.004675"):
		_fail("Camera rotation sensitivity must be reduced by 15 percent from the original 0.0055.")
		return
	if not factory.get_script().source_code.contains("camera_pitch + relative_motion.y * LOOK_SENSITIVITY * 0.72"):
		_fail("Vertical camera sensitivity must preserve the existing 0.72 ratio.")
		return
	if not run_button.toggle_mode or not bool(run_button.get_meta("tap_to_toggle_sprint", false)):
		_fail("RUN must be a tap-to-toggle control, not a press-and-hold button.")
		return
	if not bool(run_button.get_meta("round_action_button", false)):
		_fail("RUN must retain its existing round movement-control appearance.")
		return
	print("TFSMOKE_STAGE: ROOM_DOOR_INTERACTION_CHECKED")
	if factory.get_script().source_code.contains("func _input(event: InputEvent)") or factory.get_script().source_code.contains("_interact_with_world_at"):
		_fail("World components must no longer use raw screen taps as their interaction path.")
		return
	if int(factory.get_meta("world_interaction_context_button_count", -1)) != 1 or bool(factory.get_meta("world_interaction_direct_taps_enabled", true)):
		_fail("Test Factory must expose exactly one shared contextual action and disable direct world taps.")
		return
	factory.call("_set_sprint_pressed", true)
	if not bool(factory.get("sprint_requested")):
		_fail("One RUN tap must enable sprint mode.")
		return
	var full_run_velocity: Vector3 = factory.call("_calculate_move_velocity", Vector2(0.0, 1.0), true)
	if not is_equal_approx(full_run_velocity.length(), 5.5):
		_fail("With RUN enabled, full joystick input must reach 5.5 m/s.")
		return
	factory.call("_set_sprint_pressed", false)
	if bool(factory.get("sprint_requested")):
		_fail("A second RUN tap must disable sprint mode.")
		return

	var player_capsule := player_collision.shape as CapsuleShape3D
	factory.call("_set_bend_pressed", true)
	if not bool(factory.get("bend_requested")) or player_capsule == null or not is_equal_approx(player_capsule.height, 1.10) or not is_equal_approx(player_collision.position.y, 0.55) or not is_equal_approx(float(factory.get("camera_eye_height")), 1.02):
		_fail("BEND must lower the player collision capsule and first-person camera together.")
		return
	factory.call("_set_bend_pressed", false)
	if bool(factory.get("bend_requested")) or not is_equal_approx(player_capsule.height, 1.84) or not is_equal_approx(player_collision.position.y, 0.92) or not is_equal_approx(float(factory.get("camera_eye_height")), 1.62):
		_fail("Releasing BEND must restore the standing collision capsule and camera height.")
		return

	player.velocity = Vector3.ZERO
	factory.call("_physics_process", 0.016)
	if not player.is_on_floor():
		_fail("The player must be grounded before the jump action is tested.")
		return
	factory.call("_request_jump")
	if not is_equal_approx(player.velocity.y, 4.8):
		_fail("JUMP must apply the configured upward impulse while the player is grounded.")
		return
	player.velocity = Vector3.ZERO
	var entrance_handle := left_door.find_child("EntranceDoorHandleInteractionArea_2", true, false) as Area3D
	if entrance_handle == null:
		_fail("The inward-facing entrance pull handle must be directly addressable.")
		return

	# The action stays hidden outside the interaction radius, even when the
	# player is facing the entrance component.
	player.global_position = Vector3(0.0, 0.0, 20.0)
	player.reset_physics_interpolation()
	factory.call("_update_camera")
	var far_direction := (entrance_handle.global_position - camera.global_position).normalized()
	factory.set("camera_yaw", atan2(far_direction.x, -far_direction.z))
	factory.set("camera_pitch", -asin(clampf(far_direction.y, -1.0, 1.0)))
	factory.call("_update_camera")
	await physics_frame
	interaction_manager.call("refresh_target")
	if interaction_button.visible or bool(factory.get("entrance_door_open")):
		_fail("The contextual Open action must stay hidden when the entrance is beyond the interaction radius.")
		return

	# At close range, looking away hides the action; looking directly at the
	# visible handle reveals the single short Open label.
	player.global_position = Vector3(0.0, 0.0, 18.2)
	player.reset_physics_interpolation()
	factory.call("_update_camera")
	factory.set("camera_yaw", 1.2)
	factory.set("camera_pitch", 0.0)
	factory.call("_update_camera")
	await physics_frame
	interaction_manager.call("refresh_target")
	if interaction_button.visible:
		_fail("A nearby entrance component must not show an action unless the player is looking at it.")
		return
	var handle_direction := (entrance_handle.global_position - camera.global_position).normalized()
	factory.set("camera_yaw", atan2(handle_direction.x, -handle_direction.z))
	factory.set("camera_pitch", -asin(clampf(handle_direction.y, -1.0, 1.0)))
	factory.call("_update_camera")
	await physics_frame
	interaction_manager.call("refresh_target")
	if not interaction_button.visible or interaction_button.text != "Open" or interaction_manager.call("get_current_target") != entrance_handle:
		_fail("Looking directly at a nearby entrance handle must reveal one compact Open action.")
		return
	if not interaction_button.pressed.is_connected(Callable(interaction_manager, "_on_action_button_pressed")):
		_fail("The contextual action button must be connected to the shared interaction manager.")
		return
	interaction_button.pressed.emit()
	if not bool(factory.get("entrance_door_open")):
		_fail("Pressing the contextual Open button must operate the actual entrance door.")
		return

	# Retarget the open leaf; the same button must update to Close and preserve
	# the existing automatic close and obstruction-safe door controller.
	await create_timer(0.50).timeout
	# Once open, aim at the broad door leaf itself rather than the much smaller
	# moving pull. The leaf remains a valid component target from either side.
	player.global_position = Vector3(-1.8, 0.0, 13.0)
	player.reset_physics_interpolation()
	await physics_frame
	factory.call("_update_camera")
	var open_leaf_aim_point := left_door.to_global(Vector3(0.55, 1.40, 0.0))
	var open_leaf_direction := (open_leaf_aim_point - camera.global_position).normalized()
	factory.set("camera_yaw", atan2(open_leaf_direction.x, -open_leaf_direction.z))
	factory.set("camera_pitch", -asin(clampf(open_leaf_direction.y, -1.0, 1.0)))
	factory.call("_update_camera")
	await physics_frame
	interaction_manager.call("refresh_target")
	var open_leaf_target := interaction_manager.call("get_current_target") as Node
	var open_leaf_target_ancestor := open_leaf_target
	while open_leaf_target_ancestor != null and open_leaf_target_ancestor != left_door:
		open_leaf_target_ancestor = open_leaf_target_ancestor.get_parent()
	var target_belongs_to_primary_leaf := open_leaf_target_ancestor == left_door
	if not interaction_button.visible or interaction_button.text != "Close" or not target_belongs_to_primary_leaf:
		var open_leaf_target_name := str(open_leaf_target.name) if open_leaf_target != null else "none"
		_fail("The open entrance must expose Close on its leaf or one of its own handles (visible=%s, action=%s, target=%s)." % [str(interaction_button.visible), interaction_button.text, open_leaf_target_name])
		return
	interaction_button.pressed.emit()
	if bool(factory.get("entrance_door_open")):
		_fail("Pressing Close must operate the entrance door through the shared interaction handler.")
		return

	# Keep the body-wide door hit target as a fallback as well as the handle targets.
	if not bool(factory.call("_handle_world_component_interaction", left_door, 0)) or not bool(factory.get("entrance_door_open")):
		_fail("Tapping the entrance door leaf itself must also open it.")
		return
	if not bool(factory.call("_handle_world_component_interaction", left_door, 0)) or bool(factory.get("entrance_door_open")):
		_fail("Tapping the same entrance door leaf again must close it.")
		return
	await create_timer(0.50).timeout

	# Either entrance leaf must operate the complete pair, just like a room door.
	player.global_position = Vector3(0.0, 0.0, 20.0)
	player.reset_physics_interpolation()
	if not bool(factory.call("_handle_world_component_interaction", right_door, 0)):
		_fail("Tapping the right entrance leaf must open the complete paired doorway.")
		return
	await create_timer(0.50).timeout
	if not bool(left_door.get_meta("door_open", false)) or not bool(right_door.get_meta("door_open", false)) or not is_equal_approx(left_door.rotation.y, PI * 0.5) or not is_equal_approx(right_door.rotation.y, -PI * 0.5):
		_fail("Opening either entrance leaf must swing both leaves inward together.")
		return
	if str(factory.call("_get_world_interaction_action", right_door, 0)) != "Close":
		_fail("Both leaves of an open paired entrance must expose the Close action.")
		return
	if not bool(factory.call("_handle_world_component_interaction", left_door, 0)):
		_fail("Tapping the left entrance leaf must close the complete paired doorway.")
		return
	await create_timer(0.50).timeout
	if bool(factory.get("entrance_door_open")) or bool(left_door.get_meta("door_open", true)) or bool(right_door.get_meta("door_open", true)) or not is_zero_approx(left_door.rotation.y) or not is_zero_approx(right_door.rotation.y):
		_fail("Closing either entrance leaf must return both leaves to the centre seam.")
		return

	# Pulling from inside reverses the same active leaf's swing direction.
	player.global_position = Vector3(0.0, 0.0, 13.0)
	player.reset_physics_interpolation()
	factory.call("_set_entrance_door_open", true)
	await create_timer(0.50).timeout
	if not is_equal_approx(left_door.rotation.y, -PI * 0.5) or not is_equal_approx(right_door.rotation.y, PI * 0.5):
		_fail("An interior pull must swing both entrance leaves outward together.")
		return
	factory.call("_set_entrance_door_open", false)
	await create_timer(0.50).timeout
	if bool(factory.get("entrance_door_open")) or not is_zero_approx(left_door.rotation.y):
		_fail("The interior-pulled active leaf must close cleanly.")
		return

	# Verify the entrance closes itself after the full open hold when the doorway is clear.
	player.global_position = Vector3(0.0, 0.0, 20.0)
	player.reset_physics_interpolation()
	await physics_frame
	factory.call("_set_entrance_door_open", true)
	await create_timer(0.50).timeout
	if not is_equal_approx(left_door.rotation.y, PI * 0.5) or not is_equal_approx(right_door.rotation.y, -PI * 0.5):
		_fail("An exterior push must swing both entrance leaves inward together.")
		return
	factory.call("_update_entrance_door_safety", 4.1)
	if bool(factory.get("entrance_door_open")) or not bool(factory.get("entrance_door_closing")):
		_fail("The entrance door must begin automatic closing after its hold-open duration.")
		return
	await create_timer(0.50).timeout
	if bool(factory.get("entrance_door_open")) or bool(factory.get("entrance_door_closing")):
		_fail("The entrance door must finish its automatic close when its swept path is clear.")
		return
	if not is_zero_approx(left_door.rotation.y) or not is_zero_approx(right_door.rotation.y):
		_fail("The automatic close must return both hinged entrance leaves to their closed alignment.")
		return

	# A person standing in the doorway must hold the doors open.
	factory.call("_set_entrance_door_open", true)
	await create_timer(0.50).timeout
	player.global_position = Vector3(0.0, 0.0, 16.22)
	player.reset_physics_interpolation()
	await physics_frame
	if not bool(factory.call("_is_entrance_door_obstructed")):
		_fail("The entrance obstruction sensor must detect a player standing in the doorway.")
		return
	factory.call("_update_entrance_door_safety", 5.0)
	if not bool(factory.get("entrance_door_open")) or bool(factory.get("entrance_door_closing")) or bool(factory.call("_request_entrance_door_close")):
		_fail("Automatic or manual closing must be inhibited while a player occupies the entrance sensor.")
		return
	factory.call("_set_entrance_door_open", false)
	if not bool(factory.get("entrance_door_open")) or bool(factory.get("entrance_door_closing")):
		_fail("A direct close request must never push entrance leaves into an obstructing player.")
		return

	# Also test a person entering while the leaves are already closing: the door
	# must reverse before the moving leaves can continue into the player's space.
	player.global_position = Vector3(0.0, 0.0, 20.0)
	player.reset_physics_interpolation()
	await physics_frame
	if not bool(factory.call("_request_entrance_door_close")) or not bool(factory.get("entrance_door_closing")):
		_fail("A clear entrance must accept a close request before the obstruction-reopen test.")
		return
	player.global_position = Vector3(0.0, 0.0, 16.22)
	player.reset_physics_interpolation()
	await physics_frame
	factory.call("_update_entrance_door_safety", 1.0 / 60.0)
	if not bool(factory.get("entrance_door_open")) or bool(factory.get("entrance_door_closing")) or int(factory.get("entrance_door_obstruction_reopen_count")) < 1:
		_fail("The entrance leaves must reverse to open as soon as a person enters their closing path.")
		return
	await create_timer(0.50).timeout
	player.global_position = Vector3(0.0, 0.0, 20.0)
	player.reset_physics_interpolation()
	await physics_frame
	factory.call("_update_entrance_door_safety", 4.1)
	await create_timer(0.50).timeout
	if bool(factory.get("entrance_door_open")) or bool(factory.get("entrance_door_closing")):
		_fail("After the obstruction clears, the entrance door must resume its automatic close cycle.")
		return
	player.global_position = Vector3(0.0, 0.0, 16.22)
	player.reset_physics_interpolation()
	factory.call("_update_camera")
	var first_window_record: Dictionary = window_catalogue[0]
	var first_window_right_axis: Vector3 = first_window_record["base_basis"].x.normalized()
	var first_window_center: Vector3 = first_window_record["pane_center"]
	nearby_test_player.global_position = building.to_global(
		first_window_center - first_window_right_axis * 0.55 - Vector3.UP * 1.0
	)
	var window_interaction_area := building.find_child("OpenableWindowInteractionArea", true, false) as Area3D
	var window_interaction_shapes: Array = factory.get("window_interaction_shapes")
	if window_interaction_area == null or window_interaction_shapes.size() != 181 or int(window_interaction_area.collision_layer) != 8:
		_fail("Every openable window must have a direct-hit target separate from its physical pane collider.")
		return
	if not bool(factory.call("_handle_world_component_interaction", window_interaction_area, 0)):
		_fail("Tapping a window sash or handle must open the selected window directly.")
		return
	if not bool(factory.get("window_open_states").get(0, false)) or not factory.get("window_collision_exclusions").has(0):
		_fail("Opening a window must animate its selected sash and immediately reduce collision to the covered half.")
		return
	if str(factory.call("_get_world_interaction_action", window_interaction_area, 0)) != "Close":
		_fail("An open window must show the short Close action.")
		return
	if int(factory.get("window_moving_panel_indices").get(0, -1)) != 0:
		_fail("Standing on the left half must select the left glass panel to slide right and expose the left opening.")
		return
	factory.call("_set_window_visual_progress", 1.0, 0)
	var left_fixed_transform: Transform3D = factory.call("_get_fixed_window_panel_transform", 0)
	var left_fixed_center_before := left_fixed_transform.origin
	var left_closed_transform: Transform3D = factory.call("_get_window_panel_transform", 0, 0.0)
	var recorded_open_progress := float(factory.get("window_progress").get(0, 0.0))
	if not is_equal_approx(recorded_open_progress, 1.0):
		_fail("The window opening animation must reach its exact fully-open progress target.")
		return
	var left_open_transform: Transform3D = factory.call("_get_window_panel_transform", 0, recorded_open_progress)
	var left_slide_direction: Vector3 = factory.get("window_slide_directions")[0]
	var left_displacement: Vector3 = left_open_transform.origin - left_closed_transform.origin
	var left_slide_distance := left_displacement.dot(left_slide_direction)
	var left_non_sliding_displacement := left_displacement - left_slide_direction * left_slide_distance
	var expected_slide_distance := float(first_window_record["sliding_panel_width"])
	if not is_equal_approx(left_slide_distance, expected_slide_distance) or left_non_sliding_displacement.length() > 0.001:
		_fail("When approached from the left, the left sash must slide right by exactly half the glazed width.")
		return
	if not left_open_transform.basis.x.is_equal_approx(left_closed_transform.basis.x) or not left_open_transform.basis.y.is_equal_approx(left_closed_transform.basis.y):
		_fail("A horizontal sliding window must preserve its panel orientation throughout the opening movement.")
		return
	var left_fixed_transform_after_open: Transform3D = factory.call("_get_fixed_window_panel_transform", 0)
	if not left_fixed_transform_after_open.origin.is_equal_approx(left_fixed_center_before):
		_fail("The right panel must remain stationary when the player opens the left half.")
		return
	var left_closed_panel_collision: CollisionShape3D = window_collision_shapes[0] as CollisionShape3D
	var left_open_collision_center: Vector3 = left_closed_panel_collision.transform.origin
	if not left_open_collision_center.is_equal_approx(left_fixed_transform_after_open.origin):
		_fail("The open window collider must remain on the stationary right-hand pane, leaving the player's left side open.")
		return
	var window_animation_source_start := factory_source.find("func _set_window_visual_progress(")
	var window_animation_source_end := factory_source.find("\n\nfunc _finish_window_close(", window_animation_source_start)
	if window_animation_source_start < 0 or window_animation_source_end <= window_animation_source_start:
		_fail("The window animation update method could not be verified.")
		return
	var window_animation_source := factory_source.substr(window_animation_source_start, window_animation_source_end - window_animation_source_start)
	if not window_animation_source.contains("window_index * 2 + fixed_panel_index") or not window_animation_source.contains("window_index * 2 + moving_panel_index"):
		_fail("The selected moving and stationary window halves must both be updated in the shared window MultiMesh.")
		return
	var window_open_source_start := factory_source.find("func _set_window_open(")
	var window_open_source_end := factory_source.find("\n\nfunc _set_window_visual_progress(", window_open_source_start)
	if window_open_source_start < 0 or window_open_source_end <= window_open_source_start:
		_fail("The window opening and closing tween method could not be verified.")
		return
	var window_open_source := factory_source.substr(window_open_source_start, window_open_source_end - window_open_source_start)
	if not window_open_source.contains("player_window_local") or not window_open_source.contains("window_moving_panel_indices[window_index]") or not window_open_source.contains("tween.tween_method") or not window_open_source.contains("WINDOW_TRANSITION_SECONDS") or not window_open_source.contains("tween.finished.connect(_finish_window_close.bind(window_index))"):
		_fail("Window direction must be selected from the player's position and retain the animated open/close transition.")
		return
	if not bool(factory.call("_handle_world_component_interaction", window_interaction_area, 0)):
		_fail("Tapping the open window again must start its closing transition.")
		return
	if bool(factory.get("window_open_states").get(0, true)):
		_fail("The same window component must switch the open window back to closing.")
		return
	if str(factory.call("_get_world_interaction_action", window_interaction_area, 0)) != "Open":
		_fail("A closed window must show the short Open action.")
		return
	factory.call("_set_window_visual_progress", 0.0, 0)
	factory.call("_finish_window_close", 0)
	if factory.get("window_collision_exclusions").has(0):
		_fail("Closing a window must restore its full-width pane collision after the sash reaches the closed position.")
		return
	var recorded_closed_progress := float(factory.get("window_progress").get(0, -1.0))
	if not is_equal_approx(recorded_closed_progress, 0.0):
		_fail("The window closing animation must return to its exact closed progress target.")
		return
	var closed_left_again: Transform3D = factory.call("_get_window_panel_transform", 0, recorded_closed_progress)
	if not closed_left_again.basis.x.is_equal_approx(left_closed_transform.basis.x) or not closed_left_again.origin.is_equal_approx(left_closed_transform.origin):
		_fail("A left-selected window sash must return to its original aligned position when closed.")
		return
	var closed_window_collision: CollisionShape3D = window_collision_shapes[0] as CollisionShape3D
	var closed_window_box: BoxShape3D = closed_window_collision.shape as BoxShape3D
	if closed_window_box == null or not is_equal_approx(closed_window_box.size.x, float(window_catalogue[0]["glass_width"])):
		_fail("Closing a window must restore the full-width pane collision on its shared building body.")
		return

	# Repeat from the right side: the right sash must slide left and leave the
	# right half open, while the left pane remains physically in place.
	nearby_test_player.global_position = building.to_global(
		first_window_center + first_window_right_axis * 0.55 - Vector3.UP * 1.0
	)
	factory.call("_set_window_open", 0, true)
	if int(factory.get("window_moving_panel_indices").get(0, -1)) != 1:
		_fail("Standing on the right half must select the right glass panel to slide left and expose the right opening.")
		return
	factory.call("_set_window_visual_progress", 1.0, 0)
	var right_closed_transform: Transform3D = factory.call("_get_window_panel_transform", 0, 0.0)
	var right_open_transform: Transform3D = factory.call("_get_window_panel_transform", 0, 1.0)
	var right_slide_direction: Vector3 = factory.get("window_slide_directions")[0]
	var right_displacement: Vector3 = right_open_transform.origin - right_closed_transform.origin
	if not is_equal_approx(right_displacement.dot(right_slide_direction), expected_slide_distance) or not right_slide_direction.is_equal_approx(-first_window_right_axis):
		_fail("When approached from the right, the right sash must slide left by exactly half the glazed width.")
		return
	var right_fixed_transform: Transform3D = factory.call("_get_fixed_window_panel_transform", 0)
	var left_panel_closed_center := first_window_center - first_window_right_axis * expected_slide_distance * 0.5
	if not right_fixed_transform.origin.is_equal_approx(left_panel_closed_center):
		_fail("The left panel must remain stationary when the player opens the right half.")
		return
	factory.call("_set_window_open", 0, false)
	factory.call("_set_window_visual_progress", 0.0, 0)
	factory.call("_finish_window_close", 0)
	if factory.get("window_collision_exclusions").has(0) or not is_equal_approx(
		(window_collision_shapes[0].shape as BoxShape3D).size.x, float(window_catalogue[0]["glass_width"])
	):
		_fail("Closing the right-selected window must restore its complete closed-pane collision.")
		return
	print("TFSMOKE_STAGE: WINDOWS_CHECKED")
	if factory.find_child("GodViewCamera", true, false) != null:
		_fail("The test must remain a first-person scene.")
		return

	# Contextual interactions use the visible button, not screen-world taps.
	# Keep the right-side drag area available for first-person camera look.
	factory.call("_update_camera")
	var yaw_before_drag := float(factory.get("camera_yaw"))

	# The left movement finger and right camera finger must be tracked independently.
	var left_touch := InputEventScreenTouch.new()
	left_touch.index = 90
	left_touch.position = Vector2(120.0, 330.0)
	left_touch.pressed = true
	factory.call("_unhandled_input", left_touch)
	var right_touch := InputEventScreenTouch.new()
	right_touch.index = 91
	right_touch.position = Vector2(900.0, 330.0)
	right_touch.pressed = true
	factory.call("_unhandled_input", right_touch)
	if int(factory.get("world_touch_index")) != 90 or int(factory.get("camera_touch_index")) != 91:
		_fail("Left-side interaction and right-side camera touch must have independent pointer tracking.")
		return
	var right_drag := InputEventScreenDrag.new()
	right_drag.index = 91
	right_drag.position = Vector2(930.0, 330.0)
	right_drag.relative = Vector2(30.0, 0.0)
	factory.call("_unhandled_input", right_drag)
	if float(factory.get("camera_yaw")) <= yaw_before_drag:
		_fail("Dragging the right-side finger must continue to rotate the first-person camera while the left finger is active.")
		return
	right_touch.pressed = false
	factory.call("_unhandled_input", right_touch)
	left_touch.pressed = false
	factory.call("_unhandled_input", left_touch)

	print("TFSMOKE_STAGE: TOUCH_CAMERA_GESTURES_CHECKED")
	factory.call("_rotate_camera", Vector2(0.0, -10000.0))
	if not is_equal_approx(float(factory.get("camera_pitch")), -1.42):
		_fail("First-person camera pitch control is not functioning.")
		return

	# Automatic roof and vertical-access eligibility boundaries.
	var one_floor_result := bool(factory.call("apply_building_configuration", {"floor_count": 1}))
	if not one_floor_result:
		_fail("The Test Factory must successfully rebuild as a single-floor building.")
		return
	await process_frame
	var one_floor_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if one_floor_building == null or one_floor_building.find_child("AutomaticHipRoof", true, false) == null:
		_fail("Every 1–4-floor building must automatically receive the generated hip roof.")
		return
	if factory.find_child("TestFactoryElevatorSystem", true, false) != null or bool(factory.get_meta("elevator_system_enabled", true)) or bool(factory.get_meta("elevator_shaft_enabled", true)):
		_fail("A one-floor building must not contain an elevator or elevator shaft.")
	if int(one_floor_building.get_meta("elevator_facade_door_opening_count", -1)) != 0 or not bool(one_floor_building.get_meta("elevator_facade_openings_covered", false)):
		_fail("A one-floor building must close both reserved elevator-door bays with continuous side-elevation wall geometry.")
		return
	if int(one_floor_building.get_meta("stair_railing_flight_count", -1)) != 0 or int(one_floor_building.get_meta("stair_railing_render_batch_count", -1)) != 0:
		_fail("A one-floor building must not generate staircase flights or railings.")
		return
	var two_floor_result := bool(factory.call("apply_building_configuration", {"floor_count": 2}))
	if not two_floor_result:
		_fail("The Test Factory must successfully rebuild as a two-floor building.")
		return
	await process_frame
	var two_floor_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if two_floor_building == null or two_floor_building.find_child("AutomaticHipRoof", true, false) == null or factory.find_child("TestFactoryElevatorSystem", true, false) == null or factory.get("elevator_selection_overlay") == null:
		_fail("A two-floor building must automatically have a roof, staircase, elevator and restored floor selector.")
		return
	var four_floor_result := bool(factory.call("apply_building_configuration", {"floor_count": 4}))
	if not four_floor_result:
		_fail("The Test Factory must successfully rebuild at the four-floor roof eligibility limit.")
		return
	await process_frame
	var four_floor_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if four_floor_building == null or four_floor_building.find_child("AutomaticHipRoof", true, false) == null:
		_fail("The four-floor upper boundary must still receive the automatic hip roof.")
		return
	var five_floor_result := bool(factory.call("apply_building_configuration", {"floor_count": 5}))
	if not five_floor_result:
		_fail("The Test Factory must successfully rebuild as a five-floor building.")
		return
	await process_frame
	var five_floor_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if five_floor_building == null or five_floor_building.find_child("AutomaticHipRoof", true, false) != null or bool(five_floor_building.get_meta("roof_generated", true)):
		_fail("Buildings with five or more floors must retain a roofless skyscraper-style top.")
		return
	if factory.find_child("TestFactoryElevatorSystem", true, false) == null:
		_fail("Buildings with five or more floors must retain the elevator system.")
		return

	# Minimum legal square footprint: 10 × 10 m, one floor, two automatically sized rooms.
	var minimum_single_floor_result := bool(factory.call("apply_building_configuration", {
		"floor_count": 1,
		"rooms_per_floor": 2,
		"building_width_metres": 10,
		"building_depth_metres": 10
	}))
	if not minimum_single_floor_result:
		_fail("The minimum legal 10 × 10 m square footprint must generate successfully as a one-floor building.")
		return
	await process_frame
	var minimum_single_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if minimum_single_building == null or not is_equal_approx(float(minimum_single_building.get_meta("footprint_metres", Vector2.ZERO).x), 10.0) or not is_equal_approx(float(minimum_single_building.get_meta("footprint_metres", Vector2.ZERO).y), 10.0):
		_fail("The rebuilt minimum square building must retain its exact 10 × 10 m footprint.")
		return
	if not bool(minimum_single_building.get_meta("window_room_coverage_complete", false)) or int(minimum_single_building.get_meta("window_room_owner_count", -1)) != 2 or int(minimum_single_building.get_meta("window_opening_count", -1)) != 5:
		_fail("The 10 × 10 m building must keep the entrance clear, omit lobby-side windows that cannot fit, and preserve valid room-owned end-wall glazing. Diagnostics: " + str({
			"coverage_complete": minimum_single_building.get_meta("window_room_coverage_complete", false),
			"window_room_owner_count": minimum_single_building.get_meta("window_room_owner_count", -1),
			"window_opening_count": minimum_single_building.get_meta("window_opening_count", -1),
			"window_room_minimum_windows_per_room": minimum_single_building.get_meta("window_room_minimum_windows_per_room", -1),
			"window_room_missing_windows": minimum_single_building.get_meta("window_room_missing_windows", []),
			"room_window_counts": minimum_single_building.get_meta("room_window_counts", {}),
			"front_entry_width": factory.call("_get_front_entry_door_width"),
			"front_room_layout": factory.call("_get_room_layout_for_floor", 0, true),
			"front_window_centres": factory.call("_get_room_window_centers_for_floor", 0, true),
			"rear_window_centres": factory.call("_get_room_window_centers_for_floor", 0, false),
			"short_elevation_window_centres": factory.call("_get_short_elevation_window_centers"),
			"window_records": factory.get("window_data")
		}))
		return

	var compact_single_identity := minimum_single_building.find_child("TestBuildingRoomIdentityArchitecture", true, false) as MeshInstance3D
	if compact_single_identity == null:
		_fail("The 10 × 10 m building must still generate its room identity architecture system.")
		return
	var compact_single_layouts: Array = compact_single_identity.get_meta("room_panel_layouts", []) + compact_single_identity.get_meta("lobby_wall_panel_layouts", [])
	for compact_single_variant in compact_single_layouts:
		var compact_single_layout: Dictionary = compact_single_variant
		if not bool(compact_single_layout.get("wall_support_verified", false)) or not bool(compact_single_layout.get("window_clearance_verified", false)) or not bool(factory.call("_room_identity_panel_clear_of_windows", compact_single_layout)):
			_fail("On the minimum 10 × 10 m footprint, every room board must remain on a verified solid wall and clear of every window.")
			return
	var compact_single_interior := minimum_single_building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	if compact_single_interior == null or compact_single_interior.mesh == null or compact_single_interior.mesh.get_surface_count() != 3 or not bool(compact_single_interior.get_meta("wall_ceiling_merged_mesh", false)):
		_fail("The minimum 10 × 10 m building must still have one merged wall and flat-ceiling mesh.")
		return
	if (
		minimum_single_building.find_child("AutomaticHipRoof", true, false) == null
		or factory.find_child("TestFactoryElevatorSystem", true, false) != null
		or minimum_single_building.find_child("StairwellRoomCore", true, false) != null
		or bool(minimum_single_building.get_meta("stairwell_room_enabled", true))
		or int(minimum_single_building.get_meta("stairwell_room_count", -1)) != 0
		or not Vector2(minimum_single_building.get_meta("stairwell_room_fixed_dimensions_metres", Vector2.ONE)).is_zero_approx()
		or not Rect2(minimum_single_building.get_meta("stair_opening_clearance_rect_xz", Rect2(Vector2.ONE, Vector2.ONE))).size.is_zero_approx()
		or int(minimum_single_building.get_meta("stair_railing_flight_count", -1)) != 0
	):
		_fail("The 10 × 10 m single-floor building must have its automatic roof and no staircase room, stair openings, stairs or elevator.")
		return
	if not is_equal_approx(float(minimum_single_building.get_meta("calculated_room_depth_metres", 0.0)), 3.2):
		_fail("The minimum-depth rooms must derive their 3.2 m depth from the 10 m building depth and the corridor clearance.")

	# Multi-floor core clearance: a 10 × 16 m request widens to the first legal
	# even-width footprint so the dedicated lift and stair rooms remain inside.
	var minimum_multi_floor_result := bool(factory.call("apply_building_configuration", {
		"floor_count": 2,
		"rooms_per_floor": 2,
		"building_width_metres": 10,
		"building_depth_metres": 16,
		"elevators_enabled": true,
		"elevator_count": 1,
		"stairs_enabled": true,
		"staircase_count": 1
	}))
	if not minimum_multi_floor_result:
		_fail("A compact multi-floor request must safely expand for its dedicated internal lift and stair cores.")
		return
	await process_frame
	var minimum_multi_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var minimum_multi_elevator := factory.find_child("TestFactoryElevatorSystem", true, false) as Node3D
	if minimum_multi_building == null or minimum_multi_elevator == null or not bool(minimum_multi_building.get_meta("window_room_coverage_complete", false)) or int(minimum_multi_building.get_meta("window_room_owner_count", -1)) != 4:
		_fail("The two-floor building must rebuild all four normal rooms and create one elevator plus a dedicated internal staircase room.")
		return

	var compact_multi_identity := minimum_multi_building.find_child("TestBuildingRoomIdentityArchitecture", true, false) as MeshInstance3D
	if compact_multi_identity == null:
		_fail("The adjusted 16 × 16 m building must generate its room identity architecture system.")
		return
	var compact_multi_layouts: Array = compact_multi_identity.get_meta("room_panel_layouts", []) + compact_multi_identity.get_meta("lobby_wall_panel_layouts", [])
	for compact_multi_variant in compact_multi_layouts:
		var compact_multi_layout: Dictionary = compact_multi_variant
		if not bool(compact_multi_layout.get("wall_support_verified", false)) or not bool(compact_multi_layout.get("window_clearance_verified", false)) or not bool(factory.call("_room_identity_panel_clear_of_windows", compact_multi_layout)):
			_fail("On the adjusted 16 × 16 m footprint, every room board must remain on a verified solid wall and clear of every window.")
			return
	var compact_stairwell_core := minimum_multi_building.find_child("StairwellRoomCore", true, false) as Node3D
	var compact_stair_root := minimum_multi_building.find_child("InternalStaircaseSystem_01", true, false) as Node3D
	var compact_stairwell_bounds: Rect2 = minimum_multi_building.get_meta("stairwell_room_bounds_xz", Rect2())
	if (
		compact_stairwell_core == null
		or compact_stair_root == null
		or not is_equal_approx(float(minimum_multi_building.get_meta("stairwell_room_width_metres", 0.0)), 6.8)
		or not is_equal_approx(float(minimum_multi_building.get_meta("stairwell_room_depth_metres", 0.0)), 5.4)
		or not is_equal_approx(float(minimum_multi_building.get_meta("footprint_metres", Vector2.ZERO).x), 16.0)
		or not is_equal_approx(float(minimum_multi_building.get_meta("footprint_metres", Vector2.ZERO).y), 16.0)
		or compact_stairwell_core.get_parent() != compact_stair_root
		or not bool(compact_stair_root.get_meta("is_internal_staircase_room", false))
		or bool(minimum_multi_building.get_meta("stairwell_room_attached_externally", true))
		or str(minimum_multi_building.get_meta("stairwell_room_attachment_side", "")) != "inside_rear_core"
		or compact_stairwell_bounds.position.x < -8.0 - 0.01
		or compact_stairwell_bounds.end.x > 8.0 + 0.01
	):
		_fail("The compact multi-floor build must reserve a dedicated staircase room inside its adjusted 16 × 16 m footprint.")
		return
	var compact_rear_layout: Array = factory.call("_get_room_layout_for_floor", 0, false)
	for compact_rear_room in compact_rear_layout:
		if (
			float(compact_rear_room["left_x"]) < compact_stairwell_bounds.end.x - 0.01
			and float(compact_rear_room["right_x"]) > compact_stairwell_bounds.position.x + 0.01
		):
			_fail("The compact rear-room plan must leave the full fixed stairwell footprint unoccupied.")
			return
	if int(minimum_multi_elevator.get_meta("elevator_count", -1)) != 1 or not is_equal_approx(float(minimum_multi_elevator.get_meta("building_width_metres", 0.0)), 16.0) or not is_equal_approx(float(minimum_multi_elevator.get_meta("building_half_length_metres", 0.0)), 8.0):
		_fail("The single east elevator must align with the adjusted 16 m building width without extending outside the interior floorplan.")
		return
	var compact_stair_void: Rect2 = minimum_multi_building.get_meta("stair_opening_clearance_rect_xz", Rect2())
	var compact_multi_interior := minimum_multi_building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	if not compact_stair_void.size.is_zero_approx() or compact_multi_interior == null or compact_multi_interior.mesh == null or compact_multi_interior.mesh.get_surface_count() != 3 or not bool(compact_multi_interior.get_meta("wall_ceiling_merged_mesh", false)):
		_fail("The compact multi-floor building must generate the same shared flat ceiling and full-height wall mesh.")
		return

	print("TEST_FACTORY_SMOKE_TEST: PASS")
	quit(0)


func _are_facade_piers_clear_of_windows(
	pier_positions: Array,
	window_centers: Array,
	minimum_clearance: float
) -> bool:
	for pier_x_value in pier_positions:
		for window_x_value in window_centers:
			if absf(float(pier_x_value) - float(window_x_value)) <= minimum_clearance:
				return false
	return true


func _surface_has_downward_horizontal_faces(mesh: ArrayMesh, surface_index: int) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays: Array = mesh.surface_get_arrays(surface_index)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var triangle_count := indices.size() if not indices.is_empty() else vertices.size()
	for triangle_start in range(0, triangle_count, 3):
		var index_a := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var index_b := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var index_c := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		if index_a >= vertices.size() or index_b >= vertices.size() or index_c >= vertices.size():
			continue
		var a := vertices[index_a]
		var b := vertices[index_b]
		var c := vertices[index_c]
		if absf(a.y - b.y) > 0.0001 or absf(b.y - c.y) > 0.0001:
			continue
		var face_normal := (b - a).cross(c - a).normalized()
		if face_normal.y < -0.99:
			return true
	return false


func _has_complete_planar_uvs(mesh: ArrayMesh) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		print("UV_DIAGNOSTIC: mesh is null or has no surfaces")
		return false
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv_coordinates: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		if vertices.is_empty() or uv_coordinates.size() != vertices.size():
			print("UV_DIAGNOSTIC: surface=%d vertices=%d uvs=%d" % [surface_index, vertices.size(), uv_coordinates.size()])
			return false
		var has_uv_variation := false
		for uv in uv_coordinates:
			if not is_finite(uv.x) or not is_finite(uv.y):
				print("UV_DIAGNOSTIC: surface=%d contains non-finite UV" % surface_index)
				return false
			if absf(uv.x) > 0.001 or absf(uv.y) > 0.001:
				has_uv_variation = true
		if not has_uv_variation:
			print("UV_DIAGNOSTIC: surface=%d has only zero UVs (vertices=%d)" % [surface_index, vertices.size()])
			return false
	return true


func _fail(message: String) -> void:
	push_error("[TestFactorySmoke] " + message)
	print("TEST_FACTORY_SMOKE_TEST: FAIL")
	quit(1)


func _selector_matches_live_floor(panel: Node3D, expected_floor: int) -> bool:
	if panel == null or int(panel.get_meta("live_display_floor_index", -1)) != expected_floor:
		return false
	var status := panel.find_child("ElevatorFloorStatus3D", true, false) as Label3D
	if status == null or not status.text.begins_with("CURRENT FLOOR  ") or not status.text.contains("%s" % ("G" if expected_floor == 0 else "%02d" % (expected_floor + 1))):
		return false
	for floor_index in range(10):
		var button_name := "ElevatorDestinationButton_%02d" % (floor_index + 1)
		var button := panel.find_child(button_name, true, false) as Node3D
		var face := button.find_child("ElevatorDestinationButtonFace", true, false) as MeshInstance3D if button != null else null
		var material := face.material_override as StandardMaterial3D if face != null else null
		var expected_highlight := floor_index == expected_floor
		if material == null or material.albedo_color.is_equal_approx(Color("#28745F")) != expected_highlight:
			return false
		if bool(face.get_meta("live_current_floor_highlighted", false)) != expected_highlight:
			return false
	return true
