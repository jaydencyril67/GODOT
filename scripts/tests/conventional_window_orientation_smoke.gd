extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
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
	# The factory deliberately seeds both render batches on a deferred tick
	# after entering the active tree. Wait for that authored initialization
	# before inspecting the GPU-backed MultiMesh instance transforms.
	await process_frame
	await process_frame
	await process_frame

	var window_records: Array = factory.get("window_data")
	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	if building == null:
		_fail("The conventional test building could not be found.")
		return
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
		var expected_exterior_normal := -expected_interior_normal
		var transformed_glass_normal := (panel_basis * Vector3.FORWARD).normalized()
		if transformed_glass_normal.dot(expected_exterior_normal) < 0.999:
			_fail("%s glass coating is not oriented toward the exterior after its MultiMesh transform." % window_id)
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

	# Each end-wall opening must match the same floor/elevation's glass records.
	var footprint: Vector2 = building.get_meta("footprint_metres", Vector2(48.0, 32.0))
	for floor_index in range(int(factory.get("floor_count"))):
		for fixed_position in [-footprint.x * 0.5, footprint.x * 0.5]:
			var expected_centres: Array = factory.call(
				"_get_short_elevation_window_centers_for_floor", floor_index, fixed_position
			)
			var actual_centres: Array[float] = []
			for record_value in window_records:
				var record: Dictionary = record_value
				if int(record.get("axis", -1)) != 1 or int(record.get("floor_index", -1)) != floor_index:
					continue
				if not is_equal_approx(float(record.get("fixed_wall_position", 0.0)), fixed_position):
					continue
				actual_centres.append(float(record.get("center_along_wall", 0.0)))
			expected_centres.sort()
			actual_centres.sort()
			if expected_centres != actual_centres:
				_fail("Floor %d end elevation at X=%.2f has wall/window coverage mismatch: expected %s, actual records %s." % [
					floor_index + 1, fixed_position, str(expected_centres), str(actual_centres)
				])
				return

	# Inspect actual rendered mesh triangles and material resources, not metadata alone.
	var shared_glass := SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
	var window_glass := factory.get("window_glass_multimesh") as MultiMeshInstance3D
	var window_glass_mesh := window_glass.multimesh.mesh as ArrayMesh if window_glass != null and window_glass.multimesh != null else null
	if (
		window_glass == null
		or window_glass.multimesh == null
		or window_glass.multimesh.instance_count != window_records.size() * 2
		or window_glass_mesh == null
		or window_glass.material_override != shared_glass
		or not _mesh_surface_is_xy_planar(window_glass_mesh, 0)
		or not _mesh_surface_has_outward_front_winding(window_glass_mesh, 0, Vector3.FORWARD)
	):
		_fail("Every room-owned conventional window must create its fixed and sliding glass leaves using the exact shared skyscraper material.")
		return

	# Check the actual rendered MultiMesh instances, not just window metadata.
	# Each room-owned opening must contain two panes at the expected window
	# positions, and those glass panes must exactly overlay the two sash leaves.
	var window_sashes := factory.get("window_panel_multimesh") as MultiMeshInstance3D
	if (
		not bool(window_glass.get_meta("initial_transforms_applied_deferred", false))
		or not bool(window_sashes.get_meta("initial_transforms_applied_deferred", false))
	):
		_fail("All fixed/sliding pane transforms must be applied after the window batches enter the active scene tree.")
		return
	if (
		window_sashes == null
		or window_sashes.multimesh == null
		or window_sashes.multimesh.instance_count != window_records.size() * 2
	):
		_fail("Every room-owned window must have two matching aluminium sash leaves.")
		return
	for window_index in range(window_records.size()):
		var window_record: Dictionary = window_records[window_index]
		var window_id := str(window_record.get("window_id", "unknown"))
		var expected_fixed: Transform3D = factory.call("_get_fixed_window_panel_transform", window_index)
		var expected_sliding: Transform3D = factory.call("_get_window_panel_transform", window_index, 0.0)
		# The initial instances are supplied as one packed MultiMesh buffer. Read
		# that authoritative draw buffer directly: get_instance_transform() may
		# report its separate per-instance cache as identity after set_buffer().
		var glass_a := _get_multimesh_buffer_origin(window_glass.multimesh, window_index * 2)
		var glass_b := _get_multimesh_buffer_origin(window_glass.multimesh, window_index * 2 + 1)
		var sash_a := _get_multimesh_buffer_origin(window_sashes.multimesh, window_index * 2)
		var sash_b := _get_multimesh_buffer_origin(window_sashes.multimesh, window_index * 2 + 1)
		var expected_pair_matches := (
			glass_a.origin.is_equal_approx(expected_fixed.origin)
			and glass_b.origin.is_equal_approx(expected_sliding.origin)
		) or (
			glass_a.origin.is_equal_approx(expected_sliding.origin)
			and glass_b.origin.is_equal_approx(expected_fixed.origin)
		)
		var glass_matches_sashes := (
			glass_a.origin.is_equal_approx(sash_a.origin)
			and glass_b.origin.is_equal_approx(sash_b.origin)
		)
		if not expected_pair_matches or not glass_matches_sashes:
			var glass_buffer: PackedFloat32Array = window_glass.multimesh.buffer
			var sash_buffer: PackedFloat32Array = window_sashes.multimesh.buffer
			var glass_buffer_origins := [
				Vector3(glass_buffer[3], glass_buffer[7], glass_buffer[11]),
				Vector3(glass_buffer[15], glass_buffer[19], glass_buffer[23])
			] if glass_buffer.size() >= 24 else []
			var sash_buffer_origins := [
				Vector3(sash_buffer[3], sash_buffer[7], sash_buffer[11]),
				Vector3(sash_buffer[15], sash_buffer[19], sash_buffer[23])
			] if sash_buffer.size() >= 24 else []
			_fail("%s glass alignment failed. expected_fixed=%s expected_sliding=%s glass_a=%s glass_b=%s sash_a=%s sash_b=%s moving_index=%d formats=%d/%d buffers=%d/%d expected_pair=%s glass_sash_pair=%s deferred_readback=%s/%s buffer_origins=%s/%s." % [
				window_id, str(expected_fixed.origin), str(expected_sliding.origin),
				str(glass_a.origin), str(glass_b.origin), str(sash_a.origin), str(sash_b.origin),
				int(factory.get("window_moving_panel_indices").get(window_index, 1)),
				window_glass.multimesh.transform_format, window_sashes.multimesh.transform_format,
				glass_buffer.size(), sash_buffer.size(),
				str(expected_pair_matches), str(glass_matches_sashes),
				str(window_glass.get_meta("initial_transform_readback", [])),
				str(window_sashes.get_meta("initial_transform_readback", [])),
				str(glass_buffer_origins), str(sash_buffer_origins)
			])
			return

	# Conventional balconies use iron balusters, not glass. Skyscraper
	# balconies retain the shared unitised blue facade-glass panel construction.
	factory.set("floor_count", maxi(2, int(factory.get("floor_count"))))
	factory.set("balcony_enabled", true)
	var test_balcony_records: Array = factory.call("_create_balcony_layout")
	if test_balcony_records.is_empty():
		_fail("The balcony railing test could not produce a valid raised-floor balcony record.")
		return
	var expected_balcony_floor_indices: Array = factory.call("_get_balcony_floor_indices")
	if expected_balcony_floor_indices.size() != int(factory.get("floor_count")) - 1 or int(expected_balcony_floor_indices[0]) != 1:
		_fail("Balcony decks and access doors must begin on the first upper floor, never on the ground floor.")
		return
	for balcony_record_value in test_balcony_records:
		var balcony_record: Dictionary = balcony_record_value
		if int(balcony_record.get("floor_index", -1)) <= 0:
			_fail("The conventional and skyscraper balcony catalogue must never create a ground-floor balcony door.")
			return
	factory.set("balcony_data", test_balcony_records)
	factory.set("building_body_type", "Conventional Body")
	var deck_tool := SurfaceTool.new()
	var metal_tool := SurfaceTool.new()
	var glass_tool := SurfaceTool.new()
	var collision_tool := SurfaceTool.new()
	for geometry_tool in [deck_tool, metal_tool, glass_tool, collision_tool]:
		geometry_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	factory.call("_append_balcony_visuals", deck_tool, metal_tool, glass_tool, collision_tool, unit_box)
	metal_tool.generate_normals()
	metal_tool.index()
	var conventional_balcony_metal_mesh := metal_tool.commit() as ArrayMesh
	var conventional_balcony_glass_mesh := glass_tool.commit() as ArrayMesh
	var conventional_baluster_count := int(factory.get("balcony_iron_baluster_count"))
	if (
		conventional_balcony_metal_mesh == null
		or conventional_balcony_metal_mesh.get_surface_count() != 1
		or conventional_baluster_count <= 0
		or (conventional_balcony_glass_mesh != null and conventional_balcony_glass_mesh.get_surface_count() > 0)
	):
		_fail("Conventional balcony guards must be a single ironwork batch with vertical balusters and no glass guard panels.")
		return

	var expected_guard_normals: Array[Vector3] = []
	var test_footprint: Vector2 = factory.get("building_size")
	var balcony_depth := 1.85
	var outer_half_width := test_footprint.x * 0.5 + balcony_depth
	var outer_half_depth := test_footprint.y * 0.5 + balcony_depth
	var front_rear_panel_count := ceili(
		(outer_half_width * 2.0) / SkyscraperFacadeBuilderScript.TILE_PITCH_METRES
	)
	var side_panel_count := ceili(
		(outer_half_depth * 2.0) / SkyscraperFacadeBuilderScript.TILE_PITCH_METRES
	)
	for _floor_index in range(1, int(factory.get("floor_count"))):
		for _panel_index in range(front_rear_panel_count):
			expected_guard_normals.append(Vector3.BACK)
		for _panel_index in range(front_rear_panel_count):
			expected_guard_normals.append(Vector3.FORWARD)
		for _panel_index in range(side_panel_count):
			expected_guard_normals.append(Vector3.RIGHT)
		for _panel_index in range(side_panel_count):
			expected_guard_normals.append(Vector3.LEFT)

	factory.set("building_body_type", "Skyscraper Body")
	var skyscraper_balcony_records: Array = factory.call("_create_balcony_layout")
	if skyscraper_balcony_records.size() != test_balcony_records.size():
		_fail("Skyscraper balconies must use the same upper-floor-only access catalogue as conventional balconies.")
		return
	for skyscraper_balcony_record_value in skyscraper_balcony_records:
		var skyscraper_balcony_record: Dictionary = skyscraper_balcony_record_value
		if int(skyscraper_balcony_record.get("floor_index", -1)) <= 0:
			_fail("Skyscraper buildings must not create ground-floor balcony doors.")
			return
	var skyscraper_deck_tool := SurfaceTool.new()
	var skyscraper_metal_tool := SurfaceTool.new()
	var skyscraper_glass_tool := SurfaceTool.new()
	var skyscraper_collision_tool := SurfaceTool.new()
	for geometry_tool in [skyscraper_deck_tool, skyscraper_metal_tool, skyscraper_glass_tool, skyscraper_collision_tool]:
		geometry_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	factory.call("_append_balcony_visuals", skyscraper_deck_tool, skyscraper_metal_tool, skyscraper_glass_tool, skyscraper_collision_tool, unit_box)
	var expected_guard_joint_count := (
		2 * (front_rear_panel_count - 1) + 2 * (side_panel_count - 1)
	) * (int(factory.get("floor_count")) - 1)
	if int(factory.get("balcony_guard_panel_joint_count")) != expected_guard_joint_count:
		_fail("Skyscraper balcony guard panes must receive one physical graphite mullion at each internal shared-body panel joint.")
		return
	skyscraper_glass_tool.index()
	var balcony_glass_mesh := skyscraper_glass_tool.commit() as ArrayMesh
	var balcony_glass_index_count := 0
	var downward_glass_normal_count := 0
	if balcony_glass_mesh != null and balcony_glass_mesh.get_surface_count() == 1:
		var balcony_glass_arrays := balcony_glass_mesh.surface_get_arrays(0)
		if not balcony_glass_arrays.is_empty():
			var balcony_glass_indices: PackedInt32Array = balcony_glass_arrays[Mesh.ARRAY_INDEX]
			var balcony_glass_normals: PackedVector3Array = balcony_glass_arrays[Mesh.ARRAY_NORMAL]
			balcony_glass_index_count = balcony_glass_indices.size()
			for balcony_glass_normal in balcony_glass_normals:
				if balcony_glass_normal.y < -0.99:
					downward_glass_normal_count += 1
	var floor_panel_count := int(factory.get("balcony_glass_floor_panel_count"))
	var soffit_panel_count := int(factory.get("balcony_glass_soffit_panel_count"))
	var expected_balcony_glass_index_count := (expected_guard_normals.size() + floor_panel_count + soffit_panel_count) * 6
	if (
		balcony_glass_mesh == null
		or balcony_glass_mesh.get_surface_count() != 1
		or floor_panel_count <= 0
		or soffit_panel_count <= 0
		or balcony_glass_index_count != expected_balcony_glass_index_count
		or downward_glass_normal_count != soffit_panel_count * 4
		or not _mesh_surface_has_vertical_and_horizontal_panels(balcony_glass_mesh, 0)
		or not _mesh_surface_has_outward_panel_front_winding(balcony_glass_mesh, 0, expected_guard_normals)
	):
		_fail("Skyscraper balcony guards, floor tiles and underside tiles must share one glass batch with correct vertical, upward and downward panel faces. Expected %d indices, received %d; top panels=%d; underside panels=%d; downward normals=%d." % [expected_balcony_glass_index_count, balcony_glass_index_count, floor_panel_count, soffit_panel_count, downward_glass_normal_count])
		return

	var balcony_door_mesh := factory.call("_create_balcony_door_panel_mesh") as ArrayMesh
	if (
		balcony_door_mesh == null
		or balcony_door_mesh.get_surface_count() != 2
		or balcony_door_mesh.surface_get_material(0) != shared_glass
		or not is_equal_approx(balcony_door_mesh.get_aabb().size.x, 1.4)
		or not _mesh_surface_is_xy_planar(balcony_door_mesh, 0)
		or not _mesh_surface_has_outward_front_winding(balcony_door_mesh, 0, Vector3.BACK)
	):
		_fail("The single balcony sliding-door leaf must be 1.4 m wide and retain a separate outward-facing planar glass surface and frame surface.")
		return
	for balcony_index in range(test_balcony_records.size()):
		var balcony_record: Dictionary = test_balcony_records[balcony_index]
		var outward_sign := signf(float(balcony_record.get("fixed_wall_position", 0.0)))
		var expected_door_outward := Vector3(0.0, 0.0, outward_sign)
		var door_transform: Transform3D = factory.call("_get_balcony_door_leaf_transform", balcony_index, 0, 0.0)
		if is_zero_approx(outward_sign) or (door_transform.basis * Vector3.BACK).normalized().dot(expected_door_outward) < 0.999:
			_fail("Balcony door %d must orient its reflective glass face toward the outside on its own elevation." % balcony_index)
			return

	# The skyscraper's fixed curtain wall must face outward on all four elevations.
	var facade_glass_tool := SurfaceTool.new()
	var facade_frame_tool := SurfaceTool.new()
	facade_glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	facade_frame_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var facade_unit_box := BoxMesh.new()
	facade_unit_box.size = Vector3.ONE
	var facade_size := Vector2(20.0, 16.0)
	var facade_elevations: Array[Dictionary] = [
		{"axis": 0, "fixed_position": -8.0, "start": -10.0, "finish": 10.0, "openings": []},
		{"axis": 0, "fixed_position": 8.0, "start": -10.0, "finish": 10.0, "openings": []},
		{"axis": 1, "fixed_position": -10.0, "start": -8.0, "finish": 8.0, "openings": []},
		{"axis": 1, "fixed_position": 10.0, "start": -8.0, "finish": 8.0, "openings": []}
	]
	SkyscraperFacadeBuilderScript.append_facade(
		facade_glass_tool, facade_frame_tool, facade_unit_box, facade_size, 30.0, facade_elevations
	)
	facade_glass_tool.index()
	var facade_glass_mesh := facade_glass_tool.commit() as ArrayMesh
	if facade_glass_mesh == null or not _mesh_surface_faces_box_outward(facade_glass_mesh, 10.0, 8.0):
		_fail("Skyscraper curtain-wall glass winding must face outward on front, rear, left and right elevations.")
		return
	var awning_pane_mesh := factory.call("_create_skyscraper_awning_window_pane_mesh", 2.4, 1.8) as ArrayMesh
	if awning_pane_mesh == null or not _mesh_surface_has_outward_front_winding(awning_pane_mesh, 0, Vector3.BACK):
		_fail("Skyscraper operable awning glass must retain an outward-facing local front surface.")
		return
	for outward_normal in [Vector3.BACK, Vector3.FORWARD]:
		var tangent_axis := Vector3.RIGHT if outward_normal.z > 0.0 else Vector3.LEFT
		var awning_basis := Basis(tangent_axis, Vector3.UP, outward_normal)
		if (awning_basis * Vector3.BACK).normalized().dot(outward_normal) < 0.999:
			_fail("Skyscraper front/rear awning glass transforms must keep their reflective face outside.")
			return

	# Outward-facing geometry defines the privacy direction: exterior views are
	# strongly obscured while interior views retain a much clearer view outside.
	var glass_shader_code := shared_glass.shader.code if shared_glass.shader != null else ""
	if (
		not glass_shader_code.contains("FRONT_FACING")
		or not glass_shader_code.contains("float viewing_side_opacity = FRONT_FACING ? exterior_view_opacity : interior_view_opacity;")
		or not glass_shader_code.contains("cull_disabled")
		or not glass_shader_code.contains("abs(dot(reflection_normal, normalize(VIEW)))")
		or not glass_shader_code.contains("METALLIC = surface_metallic;")
		or not glass_shader_code.contains("SPECULAR = specular_strength;")
		or not glass_shader_code.contains("ALPHA = mix(viewing_side_opacity, 0.92, reflection_amount);")
		or not is_equal_approx(float(shared_glass.get_shader_parameter("exterior_view_opacity")), 0.94)
		or not is_equal_approx(float(shared_glass.get_shader_parameter("interior_view_opacity")), 0.24)
	):
		_fail("Architectural glass must strongly obscure the interior from outside while preserving clearer outward visibility from inside.")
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




func _mesh_surface_has_outward_front_winding(mesh: ArrayMesh, surface_index: int, expected_normal: Vector3) -> bool:
	# Godot uses clockwise triangle winding for front faces. The right-hand
	# cross product therefore points opposite the intended outward normal.
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := indices.size() if not indices.is_empty() else vertices.size()
	if count < 3 or count % 3 != 0:
		return false
	for start in range(0, count, 3):
		var ia := int(indices[start]) if not indices.is_empty() else start
		var ib := int(indices[start + 1]) if not indices.is_empty() else start + 1
		var ic := int(indices[start + 2]) if not indices.is_empty() else start + 2
		var normal := (vertices[ib] - vertices[ia]).cross(vertices[ic] - vertices[ia]).normalized()
		if normal.length_squared() < 0.99 or normal.dot(expected_normal.normalized()) > -0.999:
			return false
	return true


func _mesh_surface_has_outward_panel_front_winding(mesh: ArrayMesh, surface_index: int, expected_normals: Array[Vector3]) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := indices.size() if not indices.is_empty() else vertices.size()
	if count < expected_normals.size() * 6 or count % 3 != 0:
		return false
	var actual_guard_normals: Array[Vector3] = []
	for triangle_start in range(0, count, 3):
		var ia := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var ib := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var ic := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var normal := (vertices[ib] - vertices[ia]).cross(vertices[ic] - vertices[ia]).normalized()
		if normal.length_squared() < 0.99:
			return false
		if absf(normal.y) > 0.999:
			# The clockwise mesh winding is opposite the supplied normal. Both
			# upper glass floor tiles and downward-facing underside tiles exist.
			if normal.dot(Vector3.UP) > -0.999 and normal.dot(Vector3.DOWN) > -0.999:
				return false
			continue
		actual_guard_normals.append(normal)
	if actual_guard_normals.size() != expected_normals.size() * 2:
		return false
	for panel_index in range(expected_normals.size()):
		var expected := expected_normals[panel_index].normalized()
		for triangle_in_panel in range(2):
			if actual_guard_normals[panel_index * 2 + triangle_in_panel].dot(expected) > -0.999:
				return false
	return true


func _mesh_surface_has_vertical_and_horizontal_panels(mesh: ArrayMesh, surface_index: int) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := indices.size() if not indices.is_empty() else vertices.size()
	if count < 6 or count % 3 != 0:
		return false
	var vertical_triangle_count := 0
	var upward_floor_triangle_count := 0
	var downward_soffit_triangle_count := 0
	for triangle_start in range(0, count, 3):
		var ia := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var ib := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var ic := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var a := vertices[ia]
		var b := vertices[ib]
		var c := vertices[ic]
		var normal := (b - a).cross(c - a).normalized()
		if normal.length_squared() < 0.99:
			return false
		if absf(normal.y) > 0.999:
			if not (is_equal_approx(a.y, b.y) and is_equal_approx(b.y, c.y)):
				return false
			if normal.dot(Vector3.DOWN) > 0.999:
				upward_floor_triangle_count += 1
			elif normal.dot(Vector3.UP) > 0.999:
				downward_soffit_triangle_count += 1
			else:
				return false
		else:
			var same_x := is_equal_approx(a.x, b.x) and is_equal_approx(b.x, c.x)
			var same_z := is_equal_approx(a.z, b.z) and is_equal_approx(b.z, c.z)
			if not same_x and not same_z:
				return false
			vertical_triangle_count += 1
	return vertical_triangle_count > 0 and upward_floor_triangle_count > 0 and downward_soffit_triangle_count > 0


func _mesh_surface_faces_box_outward(mesh: ArrayMesh, half_width: float, half_depth: float) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var arrays := mesh.surface_get_arrays(0)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := indices.size() if not indices.is_empty() else vertices.size()
	if count < 3 or count % 3 != 0:
		return false
	for start in range(0, count, 3):
		var ia := int(indices[start]) if not indices.is_empty() else start
		var ib := int(indices[start + 1]) if not indices.is_empty() else start + 1
		var ic := int(indices[start + 2]) if not indices.is_empty() else start + 2
		var a := vertices[ia]
		var b := vertices[ib]
		var c := vertices[ic]
		var normal := (b - a).cross(c - a).normalized()
		var expected := Vector3.ZERO
		if absf(a.x - b.x) < 0.0001 and absf(a.x - c.x) < 0.0001 and absf(absf(a.x) - (half_width + 0.035)) < 0.001:
			expected = Vector3(signf(a.x), 0.0, 0.0)
		elif absf(a.z - b.z) < 0.0001 and absf(a.z - c.z) < 0.0001 and absf(absf(a.z) - (half_depth + 0.035)) < 0.001:
			expected = Vector3(0.0, 0.0, signf(a.z))
		else:
			return false
		if normal.length_squared() < 0.99 or normal.dot(expected) > -0.999:
			return false
	return true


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


func _get_multimesh_buffer_origin(multimesh: MultiMesh, instance_index: int) -> Transform3D:
	if multimesh == null or multimesh.transform_format != MultiMesh.TRANSFORM_3D or instance_index < 0:
		return Transform3D.IDENTITY
	var packed_buffer: PackedFloat32Array = multimesh.buffer
	var buffer_offset := instance_index * 12
	if packed_buffer.size() < buffer_offset + 12:
		return Transform3D.IDENTITY
	var basis_x := Vector3(
		packed_buffer[buffer_offset], packed_buffer[buffer_offset + 4], packed_buffer[buffer_offset + 8]
	)
	var basis_y := Vector3(
		packed_buffer[buffer_offset + 1], packed_buffer[buffer_offset + 5], packed_buffer[buffer_offset + 9]
	)
	var basis_z := Vector3(
		packed_buffer[buffer_offset + 2], packed_buffer[buffer_offset + 6], packed_buffer[buffer_offset + 10]
	)
	var origin := Vector3(
		packed_buffer[buffer_offset + 3],
		packed_buffer[buffer_offset + 7],
		packed_buffer[buffer_offset + 11]
	)
	return Transform3D(Basis(basis_x, basis_y, basis_z), origin)
