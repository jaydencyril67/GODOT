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
	if not is_equal_approx(float(building.get_meta("circular_diameter_metres", 0.0)), 32.0):
		_fail("The circle must use the smaller footprint dimension as its diameter.")
		return

	var exterior_visual := building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var interior_floor_visual := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	var collision_visual := building.find_child("TestBuildingCollisionShape", true, false) as CollisionShape3D
	if exterior_visual == null or exterior_visual.mesh == null or exterior_visual.mesh.get_surface_count() == 0:
		_fail("The circular exterior shell mesh was not generated.")
		return
	if interior_floor_visual == null or interior_floor_visual.mesh == null or interior_floor_visual.mesh.get_surface_count() == 0:
		_fail("The circular building is missing its interior floor geometry.")
		return
	if collision_visual == null or not collision_visual.shape is ConcavePolygonShape3D:
		_fail("The circular exterior and interior collision shell was not generated.")
		return
	if (collision_visual.shape as ConcavePolygonShape3D).get_faces().size() < 30:
		_fail("The circular building collision mesh contains too few faces.")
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
	if exterior_vertex_count == 0 or maximum_exterior_radius < 15.0 or maximum_exterior_radius > 19.0:
		_fail("The exterior mesh does not occupy the expected 16 m circular radius (measured %.2f m)." % maximum_exterior_radius)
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

	factory.queue_free()
	print("CIRCULAR_BUILDING_SMOKE_TEST: PASS")
	quit(0)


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
