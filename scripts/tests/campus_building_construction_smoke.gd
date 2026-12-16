extends SceneTree

const BuildingConstructionScheduleScript = preload("res://scripts/world/building_construction_schedule.gd")
const CampusBuildingConstructionManagerScript = preload("res://scripts/world/campus_building_construction_manager.gd")

const START_DATE_UNIX := 1577836800.0


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	if not is_equal_approx(BuildingConstructionScheduleScript.get_duration_days(15000), 30.0):
		_fail("$15,000 must equal exactly 30 in-game construction days.")
		return
	if not is_equal_approx(BuildingConstructionScheduleScript.get_duration_days(30000), 60.0):
		_fail("$30,000 must equal exactly 60 in-game construction days.")
		return
	if not is_equal_approx(BuildingConstructionScheduleScript.get_duration_days(700000), 1400.0):
		_fail("$700,000 must equal exactly 1,400 in-game construction days.")
		return
	if not is_equal_approx(BuildingConstructionScheduleScript.get_duration_days(1000000), 2000.0):
		_fail("$1,000,000 must equal exactly 2,000 in-game construction days.")
		return
	if not is_equal_approx(
		BuildingConstructionScheduleScript.get_progress(START_DATE_UNIX, 30.0, START_DATE_UNIX + 15.0 * 86400.0),
		0.5
	):
		_fail("The schedule must use elapsed in-game calendar days to calculate construction progress.")
		return

	var world := Node3D.new()
	world.name = "CampusBuildingConstructionSmokeWorld"
	root.add_child(world)
	var manager = CampusBuildingConstructionManagerScript.new() as Node3D
	manager.name = "CampusBuildingConstructionManager"
	world.add_child(manager)
	manager.call("configure", world)

	var configuration := {
		"floor_count": 1,
		"rooms_per_floor": 4,
		"building_width_metres": 24,
		"building_depth_metres": 20,
		"door_type": "Push/Pull",
		"door_design": "Metal",
		"building_body_type": "Conventional Body",
		"balcony_enabled": false,
		"stairs_enabled": false,
		"elevators_enabled": false,
		"staircase_count": 0,
		"elevator_count": 0,
		"exterior_paint_color": "#C4C1B8",
		"interior_paint_color": "#E5E1D8",
		"exterior_paint_gradient_enabled": false,
		"exterior_paint_gradient_color": "#536DFE",
		"exterior_paint_gradient_direction": 0,
		"interior_paint_gradient_enabled": false,
		"interior_paint_gradient_color": "#536DFE",
		"interior_paint_gradient_direction": 0,
		"floor_design": "Square Grid",
		"floor_color": "#C9C6BD",
		"construction_worker_count": 2
	}
	var test_width_axis := Vector3(sin(0.65), 0.0, -cos(0.65))
	var test_depth_axis := Vector3(-cos(0.65), 0.0, -sin(0.65))
	var test_footprint_c0 := Vector3(17.0, 0.0, -9.0) - test_width_axis * 12.0 - test_depth_axis * 10.0
	var pinned_test_corners: Array[Dictionary] = [
		{"x": test_footprint_c0.x, "y": test_footprint_c0.y, "z": test_footprint_c0.z},
		{"x": test_footprint_c0.x + test_width_axis.x * 24.0, "y": test_footprint_c0.y, "z": test_footprint_c0.z + test_width_axis.z * 24.0},
		{"x": test_footprint_c0.x + test_depth_axis.x * 20.0, "y": test_footprint_c0.y, "z": test_footprint_c0.z + test_depth_axis.z * 20.0},
		{"x": test_footprint_c0.x + test_width_axis.x * 24.0 + test_depth_axis.x * 20.0, "y": test_footprint_c0.y, "z": test_footprint_c0.z + test_width_axis.z * 24.0 + test_depth_axis.z * 20.0}
	]
	var project := {
		"building_id": "SMOKE-001",
		"payment_id": "SMOKE-001",
		"plot_id": "LAND-01",
		"configuration": configuration,
		"total_building_cost": 15000,
		"duration_days": 30.0,
		"status": "construction_in_progress",
		"construction_progress_percent": 0.0,
		"started_at_game_date_unix": START_DATE_UNIX,
		"completes_at_game_date_unix": START_DATE_UNIX + 30.0 * 86400.0,
		"campus_position_x": 17.0,
		"campus_position_y": 0.0,
		"campus_position_z": -9.0,
		"orientation_yaw": 0.65,
		"depth_direction_sign": -1.0,
		"pinned_footprint_corners": pinned_test_corners
	}
	manager.call("defer_project_start", "SMOKE-001")
	manager.call("sync_projects", [project], START_DATE_UNIX)
	if is_instance_valid(manager.call("get_active_construction_root", "SMOKE-001")):
		_fail("A building must wait for the commencement alert to close before its crew is deployed.")
		return
	manager.call("release_project_start", "SMOKE-001")
	manager.call("sync_projects", [project], START_DATE_UNIX)

	var skeleton_root := manager.call("get_active_construction_root", "SMOKE-001") as Node3D
	if not is_instance_valid(skeleton_root):
		_fail("A confirmed in-progress project must create a campus construction skeleton.")
		return
	var expected_frame_yaw := PI * 0.5 - 0.65
	if skeleton_root.position.distance_to(Vector3(17.0, 0.0, -9.0)) > 0.001 or not is_equal_approx(skeleton_root.rotation.y, expected_frame_yaw):
		_fail("The skeleton must map local geometry onto the exact width/depth axes of the four pinned flags.")
		return
	if not bool(skeleton_root.get_meta("pinned_flag_footprint_alignment", false)):
		_fail("Campus construction must explicitly mark its geometry as aligned to the pinned flag footprint.")
		return
	if not is_equal_approx(skeleton_root.scale.z, -1.0):
		_fail("The construction skeleton must preserve the selected mirrored depth direction from the pinned flags.")
		return
	if int(skeleton_root.get_meta("configured_worker_count", 0)) != 2:
		_fail("The campus building must use the two-person crew selected in its Worksite configuration.")
		return
	if float(skeleton_root.get_meta("configured_width_metres", 0.0)) != 24.0 or float(skeleton_root.get_meta("configured_depth_metres", 0.0)) != 20.0 or int(skeleton_root.get_meta("configured_floor_count", 0)) != 1:
		_fail("The skeleton must follow the saved Worksite width, depth and floor count exactly.")
		return
	var skeleton_engine := skeleton_root.get_node_or_null("ConstructionSkeletonEngine")
	if not is_instance_valid(skeleton_engine):
		_fail("The campus construction root is missing its independent skeleton engine.")
		return
	var workers_ready_signal := Signal(skeleton_engine, "workers_ready")
	var initial_snapshot: Dictionary = skeleton_engine.call("get_snapshot")
	if bool(initial_snapshot.get("worker_loading", false)):
		await workers_ready_signal
	await process_frame
	var worker_snapshot: Dictionary = skeleton_engine.call("get_snapshot")
	var expected_project_worker_count := int(skeleton_root.get_meta("configured_worker_count", 0))
	if int(worker_snapshot.get("worker_count", 0)) != expected_project_worker_count or str(worker_snapshot.get("worker_asset_status", "")) != "ready":
		_fail("Every confirmed campus building project must spawn its complete realistic construction crew; worker snapshot: %s" % str(worker_snapshot))
		return
	if not bool(skeleton_root.get_meta("construction_worker_load_complete", false)) or str(skeleton_root.get_meta("construction_worker_status", "")) != "ready":
		_fail("The campus manager must receive and publish each project's worker-ready result.")
		return
	if int(worker_snapshot.get("worker_visible_count", 0)) != expected_project_worker_count or int(worker_snapshot.get("worker_model_visible_count", 0)) != expected_project_worker_count:
		_fail("Every campus project's spawned construction crew and imported human models must be visible; worker snapshot: %s" % str(worker_snapshot))
		return
	var worker_footprint_audit: Dictionary = skeleton_engine.call("get_footprint_containment_report")
	if not bool(worker_footprint_audit.get("inside", false)) or int(worker_footprint_audit.get("audited_worker_count", 0)) != expected_project_worker_count:
		_fail("Every campus construction worker must remain inside the four pinned plot flags.")
		return
	var footprint_audit: Dictionary = skeleton_engine.call("get_footprint_containment_report")
	if not bool(footprint_audit.get("inside", false)):
		_fail("Campus construction geometry must remain completely within the four pinned flags.")
		return
	if not bool(initial_snapshot.get("configured", false)) or not bool(initial_snapshot.get("temporary_geometry_only", false)):
		_fail("The campus skeleton engine did not enter its temporary support-first physics state.")
		return
	if not bool(initial_snapshot.get("physics_enabled", false)):
		_fail("Campus construction must create real static collision bodies for the temporary skeleton.")
		return
	if not is_equal_approx(float(initial_snapshot.get("progress", -1.0)), 0.0):
		_fail("Construction must begin at zero progress after the final pin confirmation.")
		return
	var second_project: Dictionary = project.duplicate(true)
	second_project["building_id"] = "SMOKE-002"
	second_project["payment_id"] = "SMOKE-002"
	second_project["duration_days"] = 60.0
	second_project["completes_at_game_date_unix"] = START_DATE_UNIX + 60.0 * 86400.0
	second_project["campus_position_x"] = -17.0
	second_project["campus_position_z"] = 9.0
	var second_configuration: Dictionary = configuration.duplicate(true)
	second_configuration["construction_worker_count"] = 1
	second_project["configuration"] = second_configuration
	manager.call("sync_projects", [project, second_project], START_DATE_UNIX)
	var second_skeleton := manager.call("get_active_construction_root", "SMOKE-002") as Node3D
	var second_engine := second_skeleton.get_node_or_null("ConstructionSkeletonEngine") if is_instance_valid(second_skeleton) else null
	if not is_instance_valid(second_engine):
		_fail("A second active campus project must own its independent construction engine and crew.")
		return
	var second_workers_ready_signal := Signal(second_engine, "workers_ready")
	var second_worker_initial_snapshot: Dictionary = second_engine.call("get_snapshot")
	if bool(second_worker_initial_snapshot.get("worker_loading", false)):
		await second_workers_ready_signal
	await process_frame
	var second_worker_snapshot: Dictionary = second_engine.call("get_snapshot")
	var second_expected_worker_count := int(second_skeleton.get_meta("configured_worker_count", 0))
	if int(second_worker_snapshot.get("worker_count", 0)) != second_expected_worker_count or str(second_worker_snapshot.get("worker_asset_status", "")) != "ready":
		_fail("Simultaneous campus projects must each spawn a complete independent realistic crew; second crew: %s" % str(second_worker_snapshot))
		return
	if not bool(second_skeleton.get_meta("construction_worker_load_complete", false)) or int(second_skeleton.get_meta("construction_worker_visible_count", 0)) != second_expected_worker_count or int(second_skeleton.get_meta("construction_worker_model_visible_count", 0)) != second_expected_worker_count:
		_fail("Every simultaneous campus project must independently publish a complete, visible worker crew.")
		return
	if not is_instance_valid(manager.call("get_active_construction_root", "SMOKE-001")) or not is_instance_valid(manager.call("get_active_construction_root", "SMOKE-002")) or int(manager.get_meta("active_construction_count", 0)) != 2:
		_fail("Two separate campus buildings must run their own construction crews at the same time.")
		return
	if manager.call("get_completed_building_root", "SMOKE-001") != null:
		_fail("The finished building must remain hidden while the skeleton is under construction.")
		return

	manager.call("sync_projects", [project, second_project], START_DATE_UNIX + 15.0 * 86400.0)
	var halfway_snapshot: Dictionary = skeleton_engine.call("get_snapshot")
	if not is_equal_approx(float(halfway_snapshot.get("progress", 0.0)), 0.5):
		_fail("The skeleton progress must follow the elapsed 15 of 30 in-game days.")
		return

	project["status"] = "completed"
	project["construction_progress_percent"] = 100.0
	manager.call("sync_projects", [project, second_project], START_DATE_UNIX + 30.0 * 86400.0)
	await process_frame
	var completed_root := manager.call("get_completed_building_root", "SMOKE-001") as Node3D
	if not is_instance_valid(completed_root):
		_fail("At 100 percent, the existing Building Engine output must replace the temporary skeleton.")
		return
	if is_instance_valid(manager.call("get_active_construction_root", "SMOKE-001")):
		_fail("The temporary skeleton must be removed after the finished building is generated.")
		return
	if not is_instance_valid(manager.call("get_active_construction_root", "SMOKE-002")):
		_fail("Finishing one building must not remove or pause the other project's independent skeleton.")
		return
	var finished_mesh := completed_root.find_child("TestBuilding01", true, false) as Node3D
	if not is_instance_valid(finished_mesh):
		_fail("The final campus building must be generated by the existing Test Factory building system.")
		return
	if int(completed_root.get_meta("building_engine_floor_count", 0)) != 1:
		_fail("The finished building must retain the configured floor count.")
		return
	if completed_root.position.distance_to(Vector3(17.0, 0.0, -9.0)) > 0.001 or not is_equal_approx(completed_root.rotation.y, expected_frame_yaw):
		_fail("The finished building must keep the same exact pinned-flag alignment as its construction skeleton.")
		return
	if not bool(completed_root.get_meta("pinned_flag_footprint_alignment", false)):
		_fail("The finished building must retain the confirmed four-flag footprint alignment.")
		return
	if not is_equal_approx(completed_root.scale.z, -1.0):
		_fail("The finished building must retain the same mirrored depth orientation as its pinned construction skeleton.")
		return
	if not bool(completed_root.get_meta("finished_building_visible_after_construction", false)):
		_fail("The completed building must be marked as revealed only after construction.")
		return
	if not bool(completed_root.call("is_building_runtime_ready")) or not bool(completed_root.get_meta("building_runtime_collision_enabled", false)):
		_fail("Campus completion must install the production building runtime with physical collision enabled.")
		return
	if not bool(completed_root.get_meta("environment_generation_disabled", false)) or not bool(completed_root.get_meta("separate_player_generation_disabled", false)) or not bool(completed_root.get_meta("separate_camera_generation_disabled", false)):
		_fail("A completed campus building must reuse the campus environment, player and camera instead of generating a second world.")
		return
	if completed_root.find_child("PlayerCharacter", true, false) != null or completed_root.find_child("CharacterViewCamera", true, false) != null or completed_root.find_child("TestFactoryWorksiteFloor", true, false) != null or completed_root.find_child("TestFactoryGroundCollider", true, false) != null:
		_fail("The campus building runtime must not create its own test environment, player, camera or ground plane.")
		return
	var building_collision := finished_mesh.find_child("TestBuildingCollision", true, false) as StaticBody3D
	var building_collision_shape := building_collision.find_child("TestBuildingCollisionShape", true, false) as CollisionShape3D if building_collision != null else null
	var floor_visual := finished_mesh.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	var entrance_system := finished_mesh.find_child("EntranceDoorSystem", true, false) as Node3D
	var entrance_left := finished_mesh.find_child("EntranceDoorLeafLeft", true, false) as AnimatableBody3D
	var interior_shell := finished_mesh.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	if building_collision == null or building_collision_shape == null or building_collision_shape.shape == null:
		_fail("The completed campus building must retain the same complete shell and walkable-floor collision as the designed building.")
		return
	if floor_visual == null or floor_visual.mesh == null or floor_visual.mesh.get_surface_count() < 4:
		_fail("The completed campus building must contain its own generated interior room and corridor floor finishes.")
		return
	var campus_floor_offset := float(finished_mesh.get_meta("floor_finish_surface_offset_metres", -1.0))
	if not is_equal_approx(campus_floor_offset, 0.025):
		_fail("Campus building floor finishes must sit 5 mm above the plot grass plane.")
		return
	var campus_room_floor_arrays: Array = floor_visual.mesh.surface_get_arrays(2)
	var campus_room_floor_vertices: PackedVector3Array = campus_room_floor_arrays[Mesh.ARRAY_VERTEX]
	var campus_room_floor_min_y := INF
	for floor_vertex in campus_room_floor_vertices:
		campus_room_floor_min_y = minf(campus_room_floor_min_y, floor_vertex.y)
	if campus_room_floor_vertices.is_empty() or not is_equal_approx(campus_room_floor_min_y, 0.025):
		_fail("The campus building's own patterned ground-floor tiles must render above the raised plot grass surface.")
		return
	var ground_floor_collision_found := false
	for collision_child in building_collision.get_children():
		if collision_child is CollisionShape3D and collision_child.name.begins_with("FloorPlateCollision_Floor01") and collision_child.shape is BoxShape3D:
			var floor_box := collision_child.shape as BoxShape3D
			var collision_top_y: float = collision_child.position.y + floor_box.size.y * 0.5
			if not is_equal_approx(collision_top_y, 0.025):
				_fail("The campus ground-floor walkable collision must align with the raised building tile surface.")
				return
			ground_floor_collision_found = true
	if not ground_floor_collision_found:
		_fail("The campus building must retain dedicated ground-floor walkable collision aligned to its own tile finish.")
		return
	if entrance_system == null or entrance_left == null or not entrance_left.sync_to_physics:
		_fail("The completed campus building must retain the physical, animated entrance-door system.")
		return
	if interior_shell == null or not bool(interior_shell.get_meta("wall_ceiling_merged_mesh", false)):
		_fail("The campus building must retain the designed merged interior wall and ceiling geometry.")
		return
	if not bool(finished_mesh.get_meta("roof_generated", false)):
		_fail("The campus building must retain the Test Factory roof policy and generated roof design.")
		return
	if int(completed_root.get_meta("building_total_cost", 0)) != 15000 or not is_equal_approx(float(completed_root.get_meta("building_duration_days", 0.0)), 30.0):
		_fail("Campus completion must preserve the project cost and construction duration.")
		return

	print("CAMPUS_BUILDING_CONSTRUCTION_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("CAMPUS_BUILDING_CONSTRUCTION_SMOKE_TEST: FAIL — " + message)
	quit(1)
