extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const SkyscraperFacadeBuilderScript = preload("res://scripts/world/skyscraper_facade_builder.gd")
const EXPECTED_CONVENTIONAL_WINDOW_COUNT := 181


func _initialize() -> void:
	call_deferred("_run_window_orientation_test")


func _run_window_orientation_test() -> void:
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return

	root.add_child(factory)
	await process_frame

	var window_records: Array = factory.get("window_data")
	if window_records.size() != EXPECTED_CONVENTIONAL_WINDOW_COUNT:
		_fail("Expected %d conventional windows, found %d." % [EXPECTED_CONVENTIONAL_WINDOW_COUNT, window_records.size()])
		return

	var elevation_counts: Dictionary = {
		"front": 0,
		"rear": 0,
		"left": 0,
		"right": 0
	}

	for record_value in window_records:
		var record: Dictionary = record_value
		var window_id := str(record.get("window_id", ""))
		var axis := int(record.get("axis", -1))
		var wall_position := float(record.get("fixed_wall_position", 0.0))
		var wall_normal := signf(wall_position)
		if window_id.is_empty() or axis < 0 or axis > 1 or is_zero_approx(wall_normal):
			_fail("A conventional window record is missing its wall orientation data.")
			return

		# The reusable recessed handle is authored on the sash mesh's local +Z
		# face. That face must point into the room on every building elevation.
		var expected_interior_normal := (
			Vector3(0.0, 0.0, -wall_normal)
			if axis == 0
			else Vector3(-wall_normal, 0.0, 0.0)
		)
		var panel_basis: Basis = record.get("base_basis", Basis.IDENTITY)
		if panel_basis.z.normalized().dot(expected_interior_normal) < 0.999:
			_fail("%s points its handle away from the room interior." % window_id)
			return

		var elevation := str(record.get("elevation", ""))
		if not elevation_counts.has(elevation):
			_fail("%s has an unknown elevation: %s." % [window_id, elevation])
			return
		elevation_counts[elevation] = int(elevation_counts[elevation]) + 1

	for elevation_name in ["front", "rear", "left", "right"]:
		if int(elevation_counts[elevation_name]) == 0:
			_fail("The orientation test did not find any windows on the %s elevation." % elevation_name)
			return

	# Inspect actual rendered mesh triangles and material resources, not metadata alone.
	var shared_glass := SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
	var window_glass := factory.find_child("TestBuildingOpenableWindowGlass", true, false) as MultiMeshInstance3D
	var window_glass_mesh := window_glass.multimesh.mesh as ArrayMesh if window_glass != null and window_glass.multimesh != null else null
	if (
		window_glass == null
		or window_glass_mesh == null
		or window_glass.material_override != shared_glass
		or not _mesh_surface_is_xy_planar(window_glass_mesh, 0)
	):
		_fail("All conventional operable window panes must be planar glass sheets using the exact skyscraper material.")
		return

	var entrance_glazing := factory.find_child("TestBuildingGlazing", true, false) as MeshInstance3D
	if (
		entrance_glazing == null
		or entrance_glazing.mesh == null
		or entrance_glazing.material_override != shared_glass
		or not _mesh_surface_is_xy_planar(entrance_glazing.mesh as ArrayMesh, 0)
		or not bool(entrance_glazing.get_meta("glazing_collision_retains_original_panel_depth", false))
	):
		_fail("Fixed entrance side lights and transom must render as planar skyscraper-style glass while retaining their original collision depth.")
		return

	# Generate the balcony guard glass with the same production helper while leaving
	# the building's actual deck, posts, rails and supports untouched.
	factory.set("balcony_enabled", true)
	factory.set("balcony_density", "Low")
	var test_balcony_records: Array = factory.call("_create_balcony_layout")
	if test_balcony_records.is_empty():
		_fail("The planar balcony glass test could not produce a valid balcony record.")
		return
	factory.set("balcony_data", test_balcony_records)
	var deck_tool := SurfaceTool.new()
	var metal_tool := SurfaceTool.new()
	var glass_tool := SurfaceTool.new()
	var collision_tool := SurfaceTool.new()
	for geometry_tool in [deck_tool, metal_tool, glass_tool, collision_tool]:
		geometry_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	factory.call("_append_balcony_visuals", deck_tool, metal_tool, glass_tool, collision_tool, unit_box)
	glass_tool.index()
	var balcony_glass_mesh := glass_tool.commit() as ArrayMesh
	if balcony_glass_mesh == null or balcony_glass_mesh.get_surface_count() != 1 or not _mesh_surface_is_vertical_planar(balcony_glass_mesh, 0):
		_fail("Balcony front and side glass guards must be planar architectural sheets; the separate box collision geometry remains intact.")
		return

	var balcony_door_mesh := factory.call("_create_balcony_door_panel_mesh") as ArrayMesh
	if (
		balcony_door_mesh == null
		or balcony_door_mesh.get_surface_count() != 2
		or balcony_door_mesh.surface_get_material(0) != shared_glass
		or not _mesh_surface_is_xy_planar(balcony_door_mesh, 0)
	):
		_fail("Balcony sliding-door glass must be a planar sheet on its own surface, with the existing frame on surface 1.")
		return

	# The selectable Glass entrance and room-door finishes use the same flat pane geometry too.
	var original_door_design := str(factory.get("door_design"))
	factory.set("door_design", "Glass")
	var glass_entrance_door := factory.call("_create_entrance_door_leaf_mesh", 1.10, 2.50) as ArrayMesh
	var glass_room_door := factory.call("_create_room_door_leaf_mesh") as ArrayMesh
	if (
		glass_entrance_door == null
		or glass_entrance_door.get_surface_count() != 2
		or glass_entrance_door.surface_get_material(1) != null
		or not _mesh_surface_is_xy_planar(glass_entrance_door, 1)
		or glass_room_door == null
		or glass_room_door.get_surface_count() != 2
		or not _mesh_surface_is_xy_planar(glass_room_door, 1)
	):
		_fail("Selectable Glass entrance and room doors must retain separate frames and use planar glass pane surfaces.")
		return
	factory.set("door_design", original_door_design)

	print("CONVENTIONAL_WINDOW_ORIENTATION_SMOKE_TEST: PASS | PLANAR_GLASS: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("[ConventionalWindowOrientationSmoke] " + message)
	print("CONVENTIONAL_WINDOW_ORIENTATION_SMOKE_TEST: FAIL")
	quit(1)



func _mesh_surface_is_xy_planar(mesh: ArrayMesh, surface_index: int) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.size() < 3:
		return false
	var triangle_vertex_count := indices.size() if not indices.is_empty() else vertices.size()
	if triangle_vertex_count < 3 or triangle_vertex_count % 3 != 0:
		return false
	for triangle_start in range(0, triangle_vertex_count, 3):
		var index_a := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var index_b := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var index_c := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var a := vertices[index_a]
		var b := vertices[index_b]
		var c := vertices[index_c]
		if absf(a.z - b.z) > 0.0001 or absf(a.z - c.z) > 0.0001:
			return false
	return true


func _mesh_surface_is_vertical_planar(mesh: ArrayMesh, surface_index: int) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.size() < 3:
		return false
	var triangle_vertex_count := indices.size() if not indices.is_empty() else vertices.size()
	if triangle_vertex_count < 3 or triangle_vertex_count % 3 != 0:
		return false
	for triangle_start in range(0, triangle_vertex_count, 3):
		var index_a := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var index_b := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var index_c := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var a := vertices[index_a]
		var b := vertices[index_b]
		var c := vertices[index_c]
		var face_normal := (b - a).cross(c - a)
		if face_normal.length_squared() <= 0.0000001:
			return false
		face_normal = face_normal.normalized()
		if absf(face_normal.y) > 0.001 or maxf(absf(face_normal.x), absf(face_normal.z)) < 0.999:
			return false
	return true
