extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const PopCeilingBuilder = preload("res://scripts/world/pop_ceiling_builder.gd")


func _initialize() -> void:
	call_deferred("_run_pop_ceiling_test")


func _run_pop_ceiling_test() -> void:
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame
	await process_frame

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	if building == null:
		_fail("The generated Test Factory building is missing.")
		return
	var floor_visual := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	if floor_visual == null or floor_visual.mesh == null:
		_fail("The combined floor and POP mesh is missing.")
		return
	if floor_visual.mesh.get_surface_count() != 7 or int(floor_visual.get_meta("ceiling_surface_index", -1)) != 5:
		_fail("POP must remain surface 5 of the existing seven-surface floor mesh.")
		return
	if (
		building.find_child("TestBuildingInteriorCeilings", true, false) != null
		or building.find_child("TestBuildingPopCeilingDetails", true, false) != null
		or int(floor_visual.get_meta("render_batch_count", -1)) != 1
	):
		_fail("POP must not create a separate ceiling node or render batch.")
		return
	if (
		str(floor_visual.get_meta("pop_ceiling_construction_version", "")) != "5.0_suspended_gypsum_mouldings"
		or str(floor_visual.get_meta("pop_geometry_mode", "")) != "suspended_pop_ceiling_below_structural_slab_shared_batch"
		or not bool(floor_visual.get_meta("suspended_ceiling_enabled", false))
		or not bool(floor_visual.get_meta("physical_moulding_geometry_enabled", false))
		or int(floor_visual.get_meta("physical_moulding_zone_count", 0)) <= 0
	):
		_fail("The live ceiling is not using the physical gypsum moulding system.")
		return
	if (
		str(floor_visual.get_meta("pop_ceiling_color", "")) != "#FFFFFF"
		or str(floor_visual.get_meta("finish_profile", "")) != "pure_white_matte_gypsum_with_extruded_architectural_mouldings"
	):
		_fail("The live POP finish must be pure white matte gypsum.")
		return
	var pop_material := floor_visual.get_surface_override_material(5) as StandardMaterial3D
	if pop_material == null or pop_material.albedo_color != Color("#FFFFFF") or not is_equal_approx(pop_material.roughness, 0.94):
		_fail("The visible POP surface must use pure white matte plaster.")
		return
	if (
		not is_equal_approx(float(floor_visual.get_meta("pop_surface_inset_metres", 0.0)), 0.012)
		or not is_equal_approx(float(floor_visual.get_meta("pop_minimum_slab_clearance_metres", 0.0)), 0.192)
		or not is_equal_approx(float(floor_visual.get_meta("pop_suspended_drop_metres", 0.0)), 0.18)
		or not is_equal_approx(float(floor_visual.get_meta("pop_total_clearance_to_slab_metres", 0.0)), 0.192)
	):
		_fail("The suspended POP finish must preserve the specified 192 mm structural-slab clearance.")
		return

	var pop_arrays: Array = floor_visual.mesh.surface_get_arrays(5)
	var pop_vertices: PackedVector3Array = pop_arrays[Mesh.ARRAY_VERTEX]
	var pop_normals: PackedVector3Array = pop_arrays[Mesh.ARRAY_NORMAL]
	var pop_indices: PackedInt32Array = pop_arrays[Mesh.ARRAY_INDEX]
	if pop_vertices.is_empty() or pop_normals.size() != pop_vertices.size():
		_fail("The combined POP mesh must have complete geometry and vertex normals.")
		return
	if pop_vertices.size() > 280000 or pop_indices.size() > 1600000:
		_fail("The POP mesh exceeded its mobile vertex or index budget.")
		return

	var pop_max_y := -INF
	var first_floor_profile_min_y := INF
	var first_floor_profile_max_y := -INF
	var downward_vertex_count := 0
	for index in range(pop_vertices.size()):
		var pop_vertex_y := pop_vertices[index].y
		pop_max_y = maxf(pop_max_y, pop_vertex_y)
		# Inspect only the ground-floor ceiling band; the full mesh spans ten
		# floors and its overall AABB is not a valid measure of POP step depth.
		if pop_vertex_y >= 2.8 and pop_vertex_y <= 3.4:
			first_floor_profile_min_y = minf(first_floor_profile_min_y, pop_vertex_y)
			first_floor_profile_max_y = maxf(first_floor_profile_max_y, pop_vertex_y)
		if pop_normals[index].y < -0.45:
			downward_vertex_count += 1
	var slab_underside_y := float(floor_visual.get_meta("ceiling_floor_count", 0)) * 3.6 - 0.20
	var slab_clearance := slab_underside_y - pop_max_y
	var minimum_expected_clearance := float(floor_visual.get_meta("pop_total_clearance_to_slab_metres", 0.0))
	var maximum_expected_clearance := minimum_expected_clearance + float(floor_visual.get_meta("pop_profile_edge_drop_metres", 0.0))
	var first_floor_profile_depth := first_floor_profile_max_y - first_floor_profile_min_y
	if slab_clearance < minimum_expected_clearance - 0.001 or slab_clearance > maximum_expected_clearance + 0.001 or first_floor_profile_depth < 0.20:
		_fail("The suspended POP underside clearance/profile check failed. Measured slab clearance %.4f m, allowed %.4f–%.4f m, first-floor profile depth %.4f m." % [slab_clearance, minimum_expected_clearance, maximum_expected_clearance, first_floor_profile_depth])
		return
	if float(downward_vertex_count) / float(pop_normals.size()) < 0.15:
		_fail("The combined POP mesh must retain its downward-facing room-side plaster surface.")
		return

	# A clean base-skin sample is tested independently. That keeps strict
	# orientation checks separate from the vertical faces of physical mouldings.
	var base_tool := SurfaceTool.new()
	base_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	PopCeilingBuilder.append_room_ceiling_base_surface(
		base_tool, "Double-Step Cove Tray",
		Rect2(Vector2(-2.0, -7.0), Vector2(4.0, 14.0)), 10.0
	)
	base_tool.generate_normals()
	base_tool.index()
	var base_arrays: Array = base_tool.commit_to_arrays()
	var base_vertices: PackedVector3Array = base_arrays[Mesh.ARRAY_VERTEX]
	var base_normals: PackedVector3Array = base_arrays[Mesh.ARRAY_NORMAL]
	var _base_indices: PackedInt32Array = base_arrays[Mesh.ARRAY_INDEX]
	if base_vertices.is_empty() or base_normals.size() != base_vertices.size():
		_fail("A standalone POP gypsum base skin could not be generated.")
		return
	var base_downward_normals := 0
	for normal in base_normals:
		if normal.y < -0.45:
			base_downward_normals += 1
	if base_downward_normals < int(base_normals.size() * 0.95):
		_fail("The underlying gypsum base skin must face down into the occupied room.")
		return

	var design_names := [
		"Double-Step Cove Tray",
		"Modern Coffered Grid",
		"Circular Medallion Feature"
	]
	var profile_names: Array[String] = []
	for design_name in design_names:
		var design_tool := SurfaceTool.new()
		design_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		PopCeilingBuilder.append_room_ceiling_surface(
			design_tool, design_name,
			Rect2(Vector2(-3.0, -7.0), Vector2(6.0, 14.0)), 10.0
		)
		design_tool.generate_normals()
		design_tool.index()
		var design_arrays: Array = design_tool.commit_to_arrays()
		var design_vertices: PackedVector3Array = design_arrays[Mesh.ARRAY_VERTEX]
		if design_vertices.is_empty():
			_fail("A POP catalogue design generated no physical ceiling geometry: " + design_name)
			return
		var profile_name := PopCeilingBuilder.get_profile_name(design_name)
		if profile_name.is_empty() or profile_names.has(profile_name):
			_fail("Every POP catalogue design must have its own construction profile: " + design_name)
			return
		profile_names.append(profile_name)
	if profile_names.size() != 3:
		_fail("All three realistic POP ceiling profiles must be available.")
		return

	print("TEST_FACTORY_POP_CEILING: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("[PopCeilingSmoke] " + message)
	print("TEST_FACTORY_POP_CEILING: FAIL")
	quit(1)
