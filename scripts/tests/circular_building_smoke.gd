extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")
const BuildingShapeProfiles = preload("res://scripts/world/building_shape_profiles.gd")


func _initialize() -> void:
	call_deferred("_run_circular_building_smoke")


func _run_circular_building_smoke() -> void:
	print("CIRCULAR_BUILDING_SMOKE_TEST: START")
	if BuildingShapeProfiles.SHAPES != ["Square", "Circle"]:
		_fail("The building shape profile must expose exactly Square and Circle.")
		return

	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	var engine := BuildingEngineScript.new()
	var circle_result: Dictionary = engine.apply_configuration(factory, {
		"building_shape": "Circle",
		"floor_count": 3,
		"rooms_per_floor": 6,
		"building_width_metres": 48,
		"building_depth_metres": 32,
		"stairs_enabled": true,
		"elevators_enabled": true,
		"staircase_count": 1,
		"elevator_count": 2,
		"corridor_layout": "Straight"
	})
	if not bool(circle_result.get("ok", false)):
		_fail("The live building generator rejected Circle: %s" % str(circle_result.get("error", "No diagnostic was returned.")))
		return
	await process_frame

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	if building == null:
		_fail("Circle selection did not produce a replacement building.")
		return
	if str(building.get_meta("building_shape", "")) != "Circle":
		_fail("The generated building did not retain its Circle shape selection.")
		return
	if not bool(factory.get_meta("circular_building_geometry_generated", false)):
		_fail("The Test Factory did not report successful circular geometry generation.")
		return
	if not bool(building.get_meta("circular_footprint_enabled", false)):
		_fail("The generated building is missing its circular footprint profile.")
		return
	if bool(building.get_meta("circular_central_void", true)) or not bool(building.get_meta("circular_floor_surface_is_solid", false)):
		_fail("Circle must have solid usable floors and no central donut hole.")
		return
	var expected_shell_radius := Vector2(24.0, 16.0).length()
	if not is_equal_approx(float(building.get_meta("circular_radius_metres", 0.0)), expected_shell_radius):
		_fail("The circular shell must wrap the full 48 x 32 m orthogonal interior plan.")
		return
	if not is_equal_approx(float(building.get_meta("circular_diameter_metres", 0.0)), expected_shell_radius * 2.0):
		_fail("The circular shell diameter must be derived from the rectangular plan's diagonal.")
		return
	if not bool(building.get_meta("circular_shell_outer_face_curved", false)) or not bool(building.get_meta("circular_shell_inner_face_curved", false)):
		_fail("Both the exterior-facing and room-facing shell surfaces must follow the circular perimeter.")
		return
	if bool(building.get_meta("circular_room_and_corridor_geometry_warped", true)) or not bool(building.get_meta("circular_internal_partition_geometry_preserved", false)) or not bool(building.get_meta("circular_room_doors_preserved", false)):
		_fail("Circle must preserve the original orthogonal room, corridor and room-door geometry.")
		return

	var exterior_visual := building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var interior_floor_visual := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	var interior_wall_visual := building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	var window_detail_visual := building.find_child("TestBuildingWindowDetails", true, false) as MeshInstance3D
	var collision_visual := building.find_child("TestBuildingCollisionShape", true, false) as CollisionShape3D
	var interior_collision_visual := building.find_child("TestBuildingInteriorCollisionShape", true, false) as CollisionShape3D
	if exterior_visual == null or exterior_visual.mesh == null or exterior_visual.mesh.get_surface_count() < 4:
		_fail("The circular exterior shell must include a separate curved room-facing surface.")
		return
	if interior_wall_visual == null or interior_wall_visual.mesh == null or not bool(interior_wall_visual.get_meta("orthogonal_partition_geometry_only", false)) or not interior_wall_visual.transform.is_equal_approx(Transform3D.IDENTITY):
		_fail("Internal room partitions must remain in their original straight, unwarped coordinate system.")
		return
	if window_detail_visual == null or window_detail_visual.mesh == null or not bool(window_detail_visual.get_meta("curved_perimeter_window_detail_geometry", false)):
		_fail("Window tracks and seals must follow the curved perimeter instead of remaining on a flat wall.")
		return
	if interior_floor_visual == null or interior_floor_visual.mesh == null or interior_floor_visual.mesh.get_surface_count() == 0:
		_fail("The circular building is missing its interior floor geometry.")
		return
	if collision_visual == null or not collision_visual.shape is ConcavePolygonShape3D or interior_collision_visual == null or not interior_collision_visual.shape is ConcavePolygonShape3D:
		_fail("The curved perimeter and unchanged interior collision meshes must both be generated.")
		return
	if (collision_visual.shape as ConcavePolygonShape3D).get_faces().size() < 30 or (interior_collision_visual.shape as ConcavePolygonShape3D).get_faces().size() < 30:
		_fail("The split shell/interior collision meshes contain too few faces.")
		return

	# Wait for the rebuilt static bodies to enter the physics space before ray testing.
	await physics_frame
	await physics_frame
	if not _verify_circular_entry_ground_support(factory, building, expected_shell_radius):
		return

	var maximum_exterior_radius := 0.0
	var exterior_vertex_count := 0
	for surface_index in range(exterior_visual.mesh.get_surface_count()):
		var arrays := exterior_visual.mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var building_point := building.to_local(exterior_visual.to_global(vertex))
			maximum_exterior_radius = maxf(maximum_exterior_radius, Vector2(building_point.x, building_point.z).length())
			exterior_vertex_count += 1
	if exterior_vertex_count == 0 or absf(maximum_exterior_radius - expected_shell_radius) > 1.0:
		_fail("The exterior and inner shell surfaces do not occupy the expected circumscribed radius %.2f m (measured %.2f m)." % [expected_shell_radius, maximum_exterior_radius])
		return

	var circular_room_door_records: Array = factory.get("room_door_data")
	circular_room_door_records = circular_room_door_records.duplicate(true)
	var perimeter_window_records: Array = factory.get("window_data")
	if perimeter_window_records.is_empty():
		_fail("The curved perimeter lost its room-owned window catalogue.")
		return
	for window_record in perimeter_window_records:
		if not window_record is Dictionary:
			continue
		var window_position: Vector3 = window_record.get("frame_center", Vector3.ZERO)
		if absf(Vector2(window_position.x, window_position.z).length() - expected_shell_radius) > 0.6:
			_fail("A room-owned window is no longer aligned with the curved perimeter shell.")
			return

	var centre_floor_triangle_found := false
	for surface_index in range(interior_floor_visual.mesh.get_surface_count()):
		var arrays := interior_floor_visual.mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex_index in range(0, vertices.size() - 2, 3):
			var a := building.to_local(interior_floor_visual.to_global(vertices[vertex_index]))
			var b := building.to_local(interior_floor_visual.to_global(vertices[vertex_index + 1]))
			var c := building.to_local(interior_floor_visual.to_global(vertices[vertex_index + 2]))
			if absf((a.y + b.y + c.y) / 3.0) < 0.35 and _point_in_triangle_xz(Vector2.ZERO, a, b, c):
				centre_floor_triangle_found = true
				break
		if centre_floor_triangle_found:
			break
	if not centre_floor_triangle_found:
		_fail("The first-floor centre has no walkable floor triangle; Circle must not become a hollow ring.")
		return
	var maximum_floor_radius := 0.0
	for surface_index in range(interior_floor_visual.mesh.get_surface_count()):
		var floor_arrays := interior_floor_visual.mesh.surface_get_arrays(surface_index)
		var floor_vertices: PackedVector3Array = floor_arrays[Mesh.ARRAY_VERTEX]
		for vertex in floor_vertices:
			var floor_point := building.to_local(interior_floor_visual.to_global(vertex))
			maximum_floor_radius = maxf(maximum_floor_radius, Vector2(floor_point.x, floor_point.z).length())
	if maximum_floor_radius < expected_shell_radius - 1.0:
		_fail("The perimeter rooms' walkable floor extensions do not reach the curved shell.")
		return

	var square_result: Dictionary = engine.apply_configuration(factory, {"building_shape": "Square"})
	if not bool(square_result.get("ok", false)):
		_fail("The original Square generator could not be restored after a circular build.")
		return
	await process_frame
	var square_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if square_building == null or str(square_building.get_meta("building_shape", "")) != "Square":
		_fail("Switching back to Square did not rebuild the original structural shape.")
		return
	if bool(square_building.get_meta("circular_footprint_enabled", true)) or bool(factory.get_meta("circular_building_geometry_generated", true)):
		_fail("Square must restore the unwarped square generator rather than retaining circular geometry.")
		return
	var square_room_door_records: Array = factory.get("room_door_data")
	if circular_room_door_records.size() != square_room_door_records.size():
		_fail("Circle must preserve the same internal room-door catalogue as Square.")
		return
	for door_index in range(circular_room_door_records.size()):
		var circular_door: Dictionary = circular_room_door_records[door_index]
		var square_door: Dictionary = square_room_door_records[door_index]
		for position_key in ["position", "left_hinge_position", "right_hinge_position"]:
			if circular_door.has(position_key) != square_door.has(position_key):
				_fail("Circle and Square room-door records must retain the same hinge/position fields.")
				return
			if circular_door.has(position_key):
				var circular_position: Vector3 = circular_door[position_key]
				var square_position: Vector3 = square_door[position_key]
				if (circular_position - square_position).length() > 0.0001:
					_fail("An internal room door moved when Circle applied its perimeter-only shell curve.")
					return
		if absf(float(circular_door.get("base_rotation_y", 0.0)) - float(square_door.get("base_rotation_y", 0.0))) > 0.0001:
			_fail("An internal room door rotation changed when Circle applied its perimeter-only shell curve.")
			return

	factory.queue_free()
	print("CIRCULAR_BUILDING_SMOKE_TEST: PASS")
	quit(0)


func _verify_circular_entry_ground_support(factory: Node3D, building: Node3D, shell_radius: float) -> bool:
	var ground_body := factory.find_child("TestFactoryGroundCollider", true, false) as StaticBody3D
	var player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	if ground_body == null or player == null:
		_fail("The circular building is missing its worksite ground collider or player controller.")
		return false
	if not is_equal_approx(float(building.get_meta("circular_radius_metres", 0.0)), shell_radius):
		_fail("The circular building radius metadata does not match its measured footprint.")
		return false

	var ground_dimensions: Vector2 = ground_body.get_meta("ground_map_dimensions_metres", Vector2.ZERO)
	var required_half_extent := shell_radius + 10.0
	if ground_dimensions.x * 0.5 < required_half_extent - 0.01 or ground_dimensions.y * 0.5 < required_half_extent - 0.01:
		_fail("The circular worksite ground does not extend beyond the complete entry approach.")
		return false

	var expected_spawn_z := shell_radius + 6.0
	if absf(player.global_position.z - expected_spawn_z) > 0.05:
		_fail("The circular player spawn is not aligned with the entrance approach.")
		return false
	if not player.is_on_floor():
		_fail("The player controller is not grounded at the circular entrance spawn.")
		return false

	var excluded_colliders: Array[RID] = [player.get_rid()]
	# Closed entrance leaves and the perimeter shell may sit above the ground.
	# Exclude them so these downward rays measure the ground collider itself.
	for obstacle_name in ["TestBuildingCollision", "EntranceDoorLeafLeft", "EntranceDoorLeafRight"]:
		var obstacle := building.find_child(obstacle_name, true, false) as CollisionObject3D
		if is_instance_valid(obstacle):
			excluded_colliders.append(obstacle.get_rid())

	var world_3d := factory.get_world_3d()
	if world_3d == null:
		_fail("The circular entry physics world is unavailable.")
		return false
	var space_state := world_3d.direct_space_state
	var approach_offsets: Array[float] = [0.25, 2.0, 4.0, 6.0, 7.9]
	for offset in approach_offsets:
		var sample_z := shell_radius + offset
		# Offset from the player's centre line so the ray tests the ground, not its capsule.
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(1.0, 3.0, sample_z),
			Vector3(1.0, -2.0, sample_z),
			1
		)
		query.exclude = excluded_colliders
		var hit := space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") != ground_body:
			_fail("The circular entrance approach has no solid ground collision at %.2f m from the centre." % sample_z)
			return false
	return true


func _point_in_triangle_xz(point: Vector2, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var c2 := Vector2(c.x, c.z)
	var v0 := c2 - a2
	var v1 := b2 - a2
	var v2 := point - a2
	var dot00 := v0.dot(v0)
	var dot01 := v0.dot(v1)
	var dot02 := v0.dot(v2)
	var dot11 := v1.dot(v1)
	var dot12 := v1.dot(v2)
	var denominator := dot00 * dot11 - dot01 * dot01
	if absf(denominator) <= 0.000001:
		return false
	var inverse := 1.0 / denominator
	var u := (dot11 * dot02 - dot01 * dot12) * inverse
	var v := (dot00 * dot12 - dot01 * dot02) * inverse
	return u >= -0.001 and v >= -0.001 and u + v <= 1.001


func _fail(message: String) -> void:
	printerr("CIRCULAR_BUILDING_SMOKE_TEST: FAIL: " + message)
	quit(1)
