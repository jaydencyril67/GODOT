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
		str(floor_visual.get_meta("pop_ceiling_construction_version", "")) != "4.0_physical_gypsum_mouldings"
		or str(floor_visual.get_meta("pop_geometry_mode", "")) != "integrated_slab_underside_with_extruded_gypsum_mouldings"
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
		or not is_equal_approx(float(floor_visual.get_meta("pop_minimum_slab_clearance_metres", 0.0)), 0.012)
	):
		_fail("The POP finish must preserve the specified 12 mm minimum slab clearance.")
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

	var pop_min_y := INF
	var pop_max_y := -INF
	var downward_vertex_count := 0
	for index in range(pop_vertices.size()):
		pop_min_y = minf(pop_min_y, pop_vertices[index].y)
		pop_max_y = maxf(pop_max_y, pop_vertices[index].y)
		if pop_normals[index].y < -0.45:
			downward_vertex_count += 1
	var slab_underside_y := float(floor_visual.get_meta("ceiling_floor_count", 0)) * 3.6 - 0.20
	var slab_clearance := slab_underside_y - pop_max_y
	if slab_clearance < 0.011 or slab_clearance > 0.30 or pop_max_y - pop_min_y < 0.20:
		_fail("The POP underside must keep at least 12 mm slab clearance and form a visible stepped profile.")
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
	var base_indices: PackedInt32Array = base_arrays[Mesh.ARRAY_INDEX]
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
	var base_face_count := base_indices.size() if not base_indices.is_empty() else base_vertices.size()
	var base_downward_faces := 0
	for face_start in range(0, base_face_count, 3):
		var a_index := int(base_indices[face_start]) if not base_indices.is_empty() else face_start
		var b_index := int(base_indices[face_start + 1]) if not base_indices.is_empty() else face_start + 1
		var c_index := int(base_indices[face_start + 2]) if not base_indices.is_empty() else face_start + 2
		var a := base_vertices[a_index]
		var b := base_vertices[b_index]
		var c := base_vertices[c_index]
		if (c - a).cross(b - a).normalized().y < -0.45:
			base_downward_faces += 1
	if base_downward_faces < int(float(base_face_count) * 0.70):
		_fail("The underlying gypsum base skin must use room-facing Godot triangle winding.")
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
