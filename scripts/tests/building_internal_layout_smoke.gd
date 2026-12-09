extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")
const BuildingInternalLayoutScript = preload("res://scripts/world/building_internal_layout.gd")


func _initialize() -> void:
	call_deferred("_run_internal_layout_smoke")


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("[BUILDING_INTERNAL_LAYOUT_SMOKE_TEST] " + message)
	quit(1)
	return false


func _apply_configuration(
	engine: RefCounted,
	factory: Node,
	settings: Dictionary
) -> Dictionary:
	var result: Dictionary = engine.call("apply_configuration", factory, settings)
	await process_frame
	await physics_frame
	await process_frame
	return result


func _get_array_property(target: Object, property_name: String) -> Array:
	var value: Variant = target.get(property_name)
	return value if value is Array else []


func _side_facades_have_closed_legacy_access_bays(building: Node3D, visual: MeshInstance3D) -> bool:
	if building == null or visual == null or visual.mesh == null or visual.mesh.get_surface_count() < 1:
		return false
	var footprint: Vector2 = building.get_meta("footprint_metres", Vector2(48.0, 32.0))
	var half_width := footprint.x * 0.5
	var arrays: Array = visual.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.is_empty() or indices.is_empty():
		return false
	var west_filled := false
	var east_filled := false
	for triangle_start in range(0, indices.size(), 3):
		var a: Vector3 = vertices[indices[triangle_start]]
		var b: Vector3 = vertices[indices[triangle_start + 1]]
		var c: Vector3 = vertices[indices[triangle_start + 2]]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() <= 0.000001:
			continue
		normal = normal.normalized()
		var center := (a + b + c) / 3.0
		if absf(normal.x) < 0.999 or absf(absf(center.x) - half_width) > 0.20 or absf(center.z) > 1.10 or center.y < 0.10 or center.y > 2.40:
			continue
		if center.x < 0.0:
			west_filled = true
		else:
			east_filled = true
	return west_filled and east_filled


func _run_internal_layout_smoke() -> void:
	print("BUILDING_INTERNAL_LAYOUT_SMOKE_TEST: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if not _check(factory != null, "The Test Factory scene must instantiate."):
		return
	root.add_child(factory)
	await process_frame
	await physics_frame
	await process_frame

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	if not _check(building != null, "The default Test Factory building must exist."):
		return
	var elevator_systems: Array = _get_array_property(factory, "elevator_systems")
	var stair_systems: Array = _get_array_property(factory, "internal_stair_systems")
	if not _check(elevator_systems.size() == 2 and stair_systems.size() == 1, "The default multi-floor building must contain two individual internal elevator systems and one internal staircase room."):
		return
	if not _check(int(factory.get_meta("regular_room_count_per_floor", -1)) == 12 and int(factory.get_meta("internal_elevator_shaft_room_count", -1)) == 2 and int(factory.get_meta("internal_staircase_room_count", -1)) == 1 and int(factory.get_meta("total_internal_room_count_per_floor", -1)) == 15, "Core rooms must be additional to the twelve user-selected rooms."):
		return
	if not _check(int(building.get_meta("regular_room_count_per_floor", -1)) == 12 and int(building.get_meta("internal_core_room_count_per_floor", -1)) == 3 and int(building.get_meta("total_internal_room_count_per_floor", -1)) == 15, "The generated floor plan must report regular and core room counts separately."):
		return
	if not _check(not bool(building.get_meta("stairwell_room_attached_externally", true)) and not bool(building.get_meta("external_staircase_enabled", true)) and bool(building.get_meta("internal_core_rooms_excluded_from_user_room_count", false)), "The staircase and elevator shafts must be internal and excluded from the user room count."):
		return
	if not _check(factory.find_child("ElevatorShaftRoom_01", true, false) != null and factory.find_child("ElevatorShaftRoom_02", true, false) != null and factory.find_child("InternalStaircaseSystem_01", true, false) != null, "Each elevator shaft and the staircase must have a distinct internal room node."):
		return
	var elevator_root := factory.find_child("TestFactoryElevatorSystem", true, false) as Node3D
	var elevator_wall_panels := elevator_root.find_child("ElevatorShaftOpaqueWallPanels", true, false) as MeshInstance3D if elevator_root != null else null
	var elevator_wall_material := elevator_wall_panels.material_override as StandardMaterial3D if elevator_wall_panels != null else null
	if not _check(elevator_wall_panels != null and factory.find_child("ElevatorShaftSkyscraperMatchedGlazing", true, false) == null and elevator_wall_material != null and elevator_wall_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and elevator_wall_material.albedo_color == Color("#E5E1D8") and str(elevator_wall_panels.get_meta("shaft_wall_finish_profile", "")) == "matte_painted_interior_plaster", "Internal elevator shafts must use opaque painted wall panels instead of glass."):
		return
	var elevator_room := factory.find_child("ElevatorShaftRoom_01", true, false) as Node3D
	var first_landing_target := elevator_root.find_child("ElevatorLandingDoorInteraction_1_F01", true, false) as Area3D if elevator_root != null else null
	var first_cabin := elevator_root.find_child("ElevatorCabinBody_West", true, false) as AnimatableBody3D if elevator_root != null else null
	var expected_room_bounds: Rect2 = BuildingInternalLayoutScript.get_core_room_layout(48.0, 2, 1)[0]["bounds_xz"]
	if not _check(
		elevator_room != null
		and elevator_root.get_parent() == elevator_room
		and elevator_room.position.is_equal_approx(Vector3(expected_room_bounds.get_center().x, 0.0, expected_room_bounds.get_center().y))
		and is_equal_approx(elevator_root.rotation.y, -PI * 0.5)
		and is_equal_approx(float(elevator_root.call("_get_shaft_portal_x", -1.0)), 1.575)
		and first_landing_target != null and first_landing_target.position.x > 1.575
		and first_cabin != null and first_cabin.position.is_zero_approx(),
		"The lift must sit inside its reserved shaft, face the corridor through its local +X opening, and keep its cabin inside the shaft."
	):
		return
	var initial_stair_root := factory.find_child("InternalStaircaseSystem_01", true, false) as Node3D
	var initial_stair_collision := initial_stair_root.find_child("InternalStairCollision", true, false) as StaticBody3D if initial_stair_root != null else null
	var initial_stair_wall_collision_count := 0
	if initial_stair_collision != null:
		for collision_child in initial_stair_collision.get_children():
			if collision_child is CollisionShape3D and str(collision_child.name).begins_with("StairwellRoomWallCollision_"):
				initial_stair_wall_collision_count += 1
				var wall_shape := collision_child.shape as BoxShape3D
				var wall_floor_number := int(str(collision_child.name).get_slice("_Floor", 1).get_slice("_", 0))
				var expected_wall_top_y := float(wall_floor_number) * float(building.get_meta("floor_to_floor_height_metres", 3.6)) - float(building.get_meta("floor_slab_thickness_metres", 0.20))
				var actual_wall_top_y := building.to_local(collision_child.global_position).y + wall_shape.size.y * 0.5 if wall_shape != null else -INF
				if not _check(wall_shape != null and wall_floor_number > 0 and absf(actual_wall_top_y - expected_wall_top_y) <= 0.001, "Stairwell wall collision %s must meet the flat ceiling at the slab underside without a vertical gap." % str(collision_child.name)):
					return
	if not _check(initial_stair_wall_collision_count == 30 and bool(initial_stair_root.get_meta("stairwell_room_walls_physically_blocked", false)), "Every floor of the internal staircase room must have three matching physical wall blockers."):
		return

	# Upper core floor plates are cut away around the stairwell. The visible
	# entry-lobby slab on each upper level therefore needs its own physical box.
	var expected_stair_lobby_floor_collisions := int(factory.get("floor_count")) - 1
	var actual_stair_lobby_floor_collisions := 0
	var lobby_depth := float(initial_stair_root.get_meta("stairwell_room_lobby_floor_collision_depth_metres", 0.0))
	var lobby_center_z := float(initial_stair_root.get_meta("stairwell_room_lobby_floor_collision_center_z_metres", 0.0))
	var stair_room_width := float(initial_stair_root.get_meta("stairwell_room_width_metres", 0.0))
	if not _check(
		bool(initial_stair_root.get_meta("stairwell_room_lobby_floor_collision_enabled", false))
		and int(initial_stair_root.get_meta("stairwell_room_lobby_floor_collision_count", -1)) == expected_stair_lobby_floor_collisions
		and lobby_depth > 0.1 and stair_room_width > 0.1,
		"Every upper staircase-room entry lobby must own a separate walkable floor collider."
	):
		return
	for floor_index in range(1, int(factory.get("floor_count"))):
		var floor_number := floor_index + 1
		var lobby_floor_shape := initial_stair_collision.find_child(
			"StairwellRoomLobbyFloorCollision_Floor%02d" % floor_number, false, false
		) as CollisionShape3D
		var lobby_floor_box := lobby_floor_shape.shape as BoxShape3D if lobby_floor_shape != null else null
		var floor_y := float(floor_index) * 3.6
		if not _check(
			lobby_floor_box != null
			and is_equal_approx(lobby_floor_box.size.x, stair_room_width)
			and is_equal_approx(lobby_floor_box.size.z, lobby_depth)
			and lobby_floor_box.size.y > 0.05 and lobby_floor_box.size.y < 0.30
			and is_equal_approx(lobby_floor_shape.position.y, floor_y - lobby_floor_box.size.y * 0.5)
			and is_equal_approx(lobby_floor_shape.position.z, lobby_center_z),
			"Staircase entry-lobby floor %d must have a box collider matching its visible slab at the exact floor height." % floor_number
		):
			return
		actual_stair_lobby_floor_collisions += 1
		var ray_from := initial_stair_root.to_global(Vector3(0.0, floor_y + 0.35, lobby_center_z))
		var ray_to := initial_stair_root.to_global(Vector3(0.0, floor_y - 0.15, lobby_center_z))
		var lobby_query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
		var lobby_hit := factory.get_world_3d().direct_space_state.intersect_ray(lobby_query)
		var lobby_hit_position: Vector3 = lobby_hit.get("position", Vector3.ZERO)
		if not _check(
			not lobby_hit.is_empty()
			and lobby_hit.get("collider") == initial_stair_collision
			and absf(lobby_hit_position.y - initial_stair_root.to_global(Vector3(0.0, floor_y, lobby_center_z)).y) < 0.04,
			"The player must have a physical floor beneath the staircase-room lobby on upper floor %d; the old version allowed falling through." % floor_number
		):
			return
	if not _check(actual_stair_lobby_floor_collisions == expected_stair_lobby_floor_collisions, "All upper staircase-room lobby floors must be included in the collision batch."):
		return
	var initial_building_visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	if not _check(int(building.get_meta("elevator_facade_door_opening_count", -1)) == 0 and int(building.get_meta("staircase_facade_door_opening_count", -1)) == 0 and bool(building.get_meta("elevator_facade_openings_covered", false)) and bool(building.get_meta("side_facade_legacy_vertical_access_openings_removed", false)) and _side_facades_have_closed_legacy_access_bays(building, initial_building_visual), "Both short side elevations must have continuous building-body wall geometry through the former exterior elevator and staircase door bays."):
		return
	var expected_door_header_height := float(building.get_meta("interior_partition_height_metres", 0.0)) - float(building.get_meta("interior_partition_door_opening_height_metres", 0.0))
	if not _check(bool(building.get_meta("perimeter_wall_top_merges_with_upper_slab", false)) and is_zero_approx(float(building.get_meta("perimeter_wall_top_clearance_to_upper_slab_metres", -1.0))) and bool(building.get_meta("interior_partition_door_headers_enabled", false)) and expected_door_header_height > 0.5 and is_equal_approx(float(building.get_meta("interior_partition_door_header_height_metres", 0.0)), expected_door_header_height) and int(building.get_meta("interior_partition_door_header_count", -1)) == 150, "Perimeter walls must meet the upper slab and every room doorway must retain a solid header up to the flat ceiling."):
		return

	# Door glass has a dedicated black reflective material; it must not recolour
	# the shared blue glazing used by windows, curtain walls or balcony doors.
	var original_door_design := str(factory.get("door_design"))
	factory.set("door_design", "Glass")
	var glass_door_profile: Dictionary = factory.call("_get_door_design_profile")
	var black_door_glass := factory.call("_create_black_door_glass_material") as ShaderMaterial
	var shared_window_glass := factory.call("_create_conventional_vision_glass_material") as ShaderMaterial
	var glass_entrance_mesh := factory.call("_create_entrance_door_leaf_mesh", 1.10, 2.50) as ArrayMesh
	var glass_room_mesh := factory.call("_create_room_door_leaf_mesh") as ArrayMesh
	if not _check(
		black_door_glass != null
		and shared_window_glass != null
		and black_door_glass != shared_window_glass
		and black_door_glass.get_shader_parameter("base_tint") == Color("#11161C")
		and black_door_glass.get_shader_parameter("reflected_sky_tint") == Color("#59636E")
		and is_equal_approx(float(black_door_glass.get_shader_parameter("surface_roughness")), 0.16)
		and is_equal_approx(float(black_door_glass.get_shader_parameter("surface_metallic")), 0.24)
		and is_equal_approx(float(black_door_glass.get_shader_parameter("specular_strength")), 0.88)
		and is_equal_approx(float(black_door_glass.get_shader_parameter("fresnel_strength")), 0.42)
		and str(black_door_glass.get_meta("door_glass_material_profile", "")) == "black_reflective_opaque_architectural_door_glass"
		and glass_door_profile.get("panel_color", Color.TRANSPARENT) == Color("#11161C")
		and glass_door_profile.get("entrance_panel_color", Color.TRANSPARENT) == Color("#11161C")
		and glass_entrance_mesh != null and glass_entrance_mesh.get_surface_count() == 2
		and glass_room_mesh != null and glass_room_mesh.get_surface_count() == 2,
		"Glass-mode entrance and room doors must use dedicated black reflective panes on separate surfaces while shared building glazing remains blue."
	):
		return
	factory.set("door_design", original_door_design)

	var door_header_tool := SurfaceTool.new()
	door_header_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var header_door_openings: Array[Vector2] = [Vector2(-1.1, 1.1)]
	var no_passage_openings: Array[Vector2] = []
	factory.call("_append_partition_with_door_and_passage_openings", door_header_tool, unit_box, 0, 0.0, -2.0, 2.0, header_door_openings, no_passage_openings, 3.0, 2.4, 0.18)
	door_header_tool.generate_normals()
	door_header_tool.index()
	var generated_door_header_mesh := door_header_tool.commit()
	var generated_door_header_triangles := 0
	if generated_door_header_mesh != null and generated_door_header_mesh.get_surface_count() > 0:
		var header_arrays := generated_door_header_mesh.surface_get_arrays(0)
		var header_vertices: PackedVector3Array = header_arrays[Mesh.ARRAY_VERTEX]
		var header_indices: PackedInt32Array = header_arrays[Mesh.ARRAY_INDEX]
		for triangle_index in range(0, header_indices.size(), 3):
			var triangle_center := (
				header_vertices[header_indices[triangle_index]]
				+ header_vertices[header_indices[triangle_index + 1]]
				+ header_vertices[header_indices[triangle_index + 2]]
			) / 3.0
			if absf(triangle_center.x) <= 1.1 and triangle_center.y >= 2.4 and triangle_center.y <= 3.0:
				generated_door_header_triangles += 1
	if not _check(generated_door_header_triangles > 0, "Door openings must generate wall geometry above the door leaf instead of a full-height hole."):
		return

	var core_layout := BuildingInternalLayoutScript.get_core_room_layout(48.0, 2, 1)
	if not _check(core_layout.size() == 3 and str(core_layout[0]["kind"]) == "elevator" and str(core_layout[1]["kind"]) == "elevator" and str(core_layout[2]["kind"]) == "staircase", "The shared core planner must return two elevator shaft rooms and one staircase room."):
		return
	if not _check(
		float(core_layout[0]["center_x"]) < float(core_layout[2]["center_x"])
		and float(core_layout[2]["center_x"]) < float(core_layout[1]["center_x"])
		and is_zero_approx(float(core_layout[2]["center_x"])),
		"The two lifts must be separated by the centred staircase, not placed together at one corridor end."
	):
		return
	var corridor_expectations := {
		"Straight": 0,
		"L-shaped": 1,
		"T-shaped": 1
	}
	var corridor_door_expectations := {
		"Straight": 0,
		"L-shaped": 1,
		"T-shaped": 2
	}
	for layout_name in BuildingInternalLayoutScript.VALID_CORRIDOR_LAYOUTS:
		var branch_rectangles := BuildingInternalLayoutScript.get_corridor_branch_rectangles(layout_name, 48.0, 32.0)
		var capacity := BuildingInternalLayoutScript.get_max_supported_rooms_per_floor(48.0, 32.0, 2, 1, layout_name)
		if not _check(branch_rectangles.size() == int(corridor_expectations[layout_name]), "%s corridor must generate the expected branch count." % layout_name):
			return
		if not _check(capacity >= 7, "%s corridor must retain capacity for seven regular rooms." % layout_name):
			return

	var engine := BuildingEngineScript.new()
	var common_settings := {
		"floor_count": 10,
		"rooms_per_floor": 7,
		"building_width_metres": 48,
		"building_depth_metres": 32,
		"building_shape": "Square",
		"stairs_enabled": true,
		"elevators_enabled": true,
		"staircase_count": 1,
		"elevator_count": 2,
		"corridor_layout": "Straight"
	}
	var both_disabled := common_settings.duplicate(true)
	both_disabled["stairs_enabled"] = false
	both_disabled["elevators_enabled"] = false
	both_disabled["staircase_count"] = 0
	both_disabled["elevator_count"] = 0
	var invalid_both_disabled: Dictionary = engine.call("apply_configuration", factory, both_disabled)
	if not _check(not bool(invalid_both_disabled.get("ok", true)) and str(invalid_both_disabled.get("stage", "")) == "vertical_access_validation", "A multi-floor building must reject disabling both elevators and stairs."):
		return

	var seven_room_configuration: Dictionary = await _apply_configuration(engine, factory, common_settings)
	if not _check(bool(seven_room_configuration.get("ok", false)), "The 7-room + 2 elevator + 1 staircase configuration must build successfully. Failure: %s" % str(seven_room_configuration.get("message", ""))):
		return
	building = factory.find_child("TestBuilding01", true, false) as Node3D
	elevator_systems = _get_array_property(factory, "elevator_systems")
	stair_systems = _get_array_property(factory, "internal_stair_systems")
	if not _check(elevator_systems.size() == 2 and stair_systems.size() == 1 and int(factory.get("rooms_per_floor")) == 7 and int(factory.get("total_room_count")) == 70, "Seven user rooms per floor must remain seventy ordinary rooms across ten floors."):
		return
	if not _check(int(building.get_meta("total_room_shells", -1)) == 70 and int(building.get_meta("room_door_count", -1)) == 70 and int(building.get_meta("total_internal_room_count_per_floor", -1)) == 10, "The two lifts and one staircase must not add room shells or ordinary room doors."):
		return
	if not _check(int(building.get_meta("internal_core_room_count_per_floor", -1)) == 3 and int(building.get_meta("regular_room_count_per_floor", -1)) == 7, "The 7 + 2 + 1 plan must expose seven regular rooms and three additional core rooms."):
		return

	for layout_name in BuildingInternalLayoutScript.VALID_CORRIDOR_LAYOUTS:
		var layout_settings := common_settings.duplicate(true)
		layout_settings["corridor_layout"] = layout_name
		var layout_result: Dictionary = await _apply_configuration(engine, factory, layout_settings)
		if not _check(bool(layout_result.get("ok", false)), "%s corridor layout must build. Failure: %s" % [layout_name, str(layout_result.get("message", ""))]):
			return
		building = factory.find_child("TestBuilding01", true, false) as Node3D
		var expected_branches := int(corridor_expectations[layout_name])
		var expected_branch_rectangles: Array[Rect2] = BuildingInternalLayoutScript.get_corridor_branch_rectangles(layout_name, 48.0, 32.0)
		if not _check(str(building.get_meta("corridor_layout", "")) == layout_name and int(building.get_meta("corridor_branch_count", -1)) == expected_branches, "%s corridor metadata must match its generated floor plan." % layout_name):
			return
		var flat_ceiling_visual := building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
		if not _check(
			flat_ceiling_visual != null and flat_ceiling_visual.mesh != null
			and flat_ceiling_visual.mesh.get_surface_count() == 2
			and bool(flat_ceiling_visual.get_meta("wall_ceiling_merged_mesh", false))
			and int(flat_ceiling_visual.get_meta("ceiling_floor_count", -1)) == int(building.get_meta("floor_count", 0)),
			"%s must keep the flat ceiling merged with full-height walls across every floor." % layout_name
		):
			return
		if expected_branches > 0:
			var flat_ceiling_arrays: Array = flat_ceiling_visual.mesh.surface_get_arrays(1)
			var flat_ceiling_vertices: PackedVector3Array = flat_ceiling_arrays[Mesh.ARRAY_VERTEX]
			for branch_rect_value in expected_branch_rectangles:
				var branch_rect: Rect2 = branch_rect_value
				var branch_vertex_count := 0
				for ceiling_vertex in flat_ceiling_vertices:
					if absf(ceiling_vertex.y - 3.4) > 0.01:
						continue
					if (
						ceiling_vertex.x < branch_rect.position.x - 0.02
						or ceiling_vertex.x > branch_rect.end.x + 0.02
						or ceiling_vertex.z < branch_rect.position.y - 0.02
						or ceiling_vertex.z > branch_rect.end.y + 0.02
					):
						continue
					branch_vertex_count += 1
				var branch_vertices_at_any_height := 0
				var branch_x_only_vertex_count := 0
				var branch_z_only_vertex_count := 0
				var branch_y_levels: Dictionary = {}
				var minimum_mesh_x := INF
				var maximum_mesh_x := -INF
				var minimum_mesh_z := INF
				var maximum_mesh_z := -INF
				for ceiling_vertex in flat_ceiling_vertices:
					minimum_mesh_x = minf(minimum_mesh_x, ceiling_vertex.x)
					maximum_mesh_x = maxf(maximum_mesh_x, ceiling_vertex.x)
					minimum_mesh_z = minf(minimum_mesh_z, ceiling_vertex.z)
					maximum_mesh_z = maxf(maximum_mesh_z, ceiling_vertex.z)
					var inside_branch_x := (
						ceiling_vertex.x >= branch_rect.position.x - 0.02
						and ceiling_vertex.x <= branch_rect.end.x + 0.02
					)
					var inside_branch_z := (
						ceiling_vertex.z >= branch_rect.position.y - 0.02
						and ceiling_vertex.z <= branch_rect.end.y + 0.02
					)
					if inside_branch_x:
						branch_x_only_vertex_count += 1
					if inside_branch_z:
						branch_z_only_vertex_count += 1
					if inside_branch_x and inside_branch_z:
						branch_vertices_at_any_height += 1
						branch_y_levels[snappedf(ceiling_vertex.y, 0.01)] = true
				var diagnostic_branch_bounds: Rect2 = factory.call("_get_flat_corridor_branch_ceiling_bounds", branch_rect)
				var diagnostic_tool := SurfaceTool.new()
					diagnostic_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
					factory.call("_append_flat_ceiling_rect", diagnostic_tool, diagnostic_branch_bounds, 3.4)
					diagnostic_tool.generate_normals()
					diagnostic_tool.index()
				var diagnostic_mesh := diagnostic_tool.commit()
				var diagnostic_vertex_count := 0
				if diagnostic_mesh != null and diagnostic_mesh.get_surface_count() > 0:
					var diagnostic_arrays: Array = diagnostic_mesh.surface_get_arrays(0)
					var diagnostic_vertices: PackedVector3Array = diagnostic_arrays[Mesh.ARRAY_VERTEX]
					diagnostic_vertex_count = diagnostic_vertices.size()
			if not _check(
				branch_vertex_count >= 4,
				"%s branch ceiling missing. Bounds: %s; soffit vertices: %d; any-height vertices: %d; X-only: %d; Z-only: %d; Y levels: %s; mesh X %.2f..%.2f Z %.2f..%.2f; helper mesh vertices: %d; production bounds: %s." % [
					layout_name, str(branch_rect), branch_vertex_count,
					branch_vertices_at_any_height, branch_x_only_vertex_count, branch_z_only_vertex_count,
					str(branch_y_levels.keys()), minimum_mesh_x, maximum_mesh_x,
					minimum_mesh_z, maximum_mesh_z, diagnostic_vertex_count,
					str(factory.get_meta("flat_ceiling_branch_generation_debug", []))
				]
			):
				return
		if not _check(int(factory.get("rooms_per_floor")) == 7 and int(building.get_meta("total_room_shells", -1)) == 70, "%s corridor must preserve all seven rooms per floor." % layout_name):
			return
		var branch_door_counts_by_floor: Dictionary = {}
		var expected_branch_center_z := 0.0
		if not expected_branch_rectangles.is_empty():
			var branch_rect: Rect2 = expected_branch_rectangles[0]
			expected_branch_center_z = branch_rect.position.y + branch_rect.size.y * 0.5
		for door_record_value in _get_array_property(factory, "room_door_data"):
			var door_record: Dictionary = door_record_value
			if not bool(door_record.get("corridor_branch_entry", false)):
				continue
			var door_floor := int(door_record.get("floor_index", -1))
			branch_door_counts_by_floor[door_floor] = int(branch_door_counts_by_floor.get(door_floor, 0)) + 1
			var entry_side := str(door_record.get("corridor_entry_side", ""))
			var expected_rotation := PI * 0.5 if entry_side in ["L-branch", "T-right-branch"] else -PI * 0.5
			var door_position: Vector3 = door_record.get("position", Vector3.ZERO)
			if not _check(is_equal_approx(float(door_record.get("base_rotation_y", 0.0)), expected_rotation) and is_equal_approx(door_position.z, expected_branch_center_z) and float(door_record.get("swing_angle", 0.0)) < 0.0 and str(door_record.get("swing_into", "")) == "branch_adjacent_room", "%s branch-facing doors must align with their wall opening, face into the adjacent room and swing into it." % layout_name):
				return
		for floor_key in range(10):
			if not _check(int(branch_door_counts_by_floor.get(floor_key, 0)) == int(corridor_door_expectations[layout_name]), "%s must place its expected branch-facing room doors on floor %d." % [layout_name, floor_key + 1]):
				return

	var elevators_only := common_settings.duplicate(true)
	elevators_only["stairs_enabled"] = false
	elevators_only["staircase_count"] = 0
	elevators_only["elevators_enabled"] = true
	elevators_only["elevator_count"] = 1
	var elevators_only_result: Dictionary = await _apply_configuration(engine, factory, elevators_only)
	if not _check(bool(elevators_only_result.get("ok", false)) and _get_array_property(factory, "elevator_systems").size() == 1 and _get_array_property(factory, "internal_stair_systems").is_empty(), "A building must work with one elevator and no staircase when elevators remain enabled."):
		return

	var stairs_only := common_settings.duplicate(true)
	stairs_only["stairs_enabled"] = true
	stairs_only["staircase_count"] = 3
	stairs_only["elevators_enabled"] = false
	stairs_only["elevator_count"] = 0
	var stairs_only_result: Dictionary = await _apply_configuration(engine, factory, stairs_only)
	if not _check(bool(stairs_only_result.get("ok", false)) and _get_array_property(factory, "elevator_systems").is_empty() and _get_array_property(factory, "internal_stair_systems").size() == 3, "A building must work with three internal staircase rooms and no elevators when stairs remain enabled."):
		return

	var max_core_settings := common_settings.duplicate(true)
	max_core_settings["staircase_count"] = 3
	max_core_settings["elevator_count"] = 3
	var max_core_result: Dictionary = await _apply_configuration(engine, factory, max_core_settings)
	if not _check(bool(max_core_result.get("ok", false)) and _get_array_property(factory, "elevator_systems").size() == 3 and _get_array_property(factory, "internal_stair_systems").size() == 3, "Both core types must support up to three separate rooms each."):
		return
	building = factory.find_child("TestBuilding01", true, false) as Node3D
	if not _check(int(building.get_meta("internal_core_room_count_per_floor", -1)) == 6 and int(building.get_meta("total_internal_room_count_per_floor", -1)) == 13, "Three elevator shafts and three staircase rooms must remain additional to seven regular rooms."):
		return

	var single_floor_settings := common_settings.duplicate(true)
	single_floor_settings["floor_count"] = 1
	single_floor_settings["stairs_enabled"] = true
	single_floor_settings["elevators_enabled"] = true
	single_floor_settings["staircase_count"] = 3
	single_floor_settings["elevator_count"] = 3
	var single_floor_result: Dictionary = await _apply_configuration(engine, factory, single_floor_settings)
	if not _check(bool(single_floor_result.get("ok", false)) and _get_array_property(factory, "elevator_systems").is_empty() and _get_array_property(factory, "internal_stair_systems").is_empty(), "A single-floor building must omit both vertical-access systems and their core rooms."):
		return

	var restored_result: Dictionary = await _apply_configuration(engine, factory, common_settings)
	if not _check(bool(restored_result.get("ok", false)), "The multi-floor building must be rebuildable after a single-floor configuration."):
		return

	var navigation_button := factory.find_child("TestFactoryBuildingWorksiteButton", true, false) as Button
	if not _check(navigation_button != null, "The Test Factory Worksite navigation button must exist."):
		return
	navigation_button.pressed.emit()
	await process_frame
	var worksite := factory.find_child("BuildingWorksite", true, false) as CanvasLayer
	if not _check(worksite != null, "The Building Worksite must open from the Test Factory."):
		return
	var configuration_grid := worksite.find_child("BuildingConfigurationGrid", true, false) as GridContainer
	var vertical_button := worksite.find_child("BuildingVerticalAccessButton", true, false) as Button
	var corridor_button := worksite.find_child("BuildingCorridorLayoutButton", true, false) as Button
	if not _check(configuration_grid != null and configuration_grid.columns >= 3 and configuration_grid.get_child_count() == 13 and vertical_button != null and corridor_button != null and vertical_button.get_parent() == configuration_grid and corridor_button.get_parent() == configuration_grid, "All thirteen remaining Worksite settings, including Vertical Access and Corridor Layout, must be available together in one multi-column grid."):
		return
	if not _check(vertical_button.text.contains("VERTICAL ACCESS") and corridor_button.text.contains("CORRIDOR LAYOUT"), "Both new Worksite tiles must show their selected configuration."):
		return

	vertical_button.pressed.emit()
	await process_frame
	var modal := factory.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if modal == null:
		modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	var elevator_count_picker := modal.find_child("BuildingElevatorShaftCount", true, false) as HSlider if modal != null else null
	var stair_count_picker := modal.find_child("BuildingStaircaseRoomCount", true, false) as HSlider if modal != null else null
	var elevator_count_value := modal.find_child("BuildingElevatorShaftCountValue", true, false) as Label if modal != null else null
	var stair_count_value := modal.find_child("BuildingStaircaseRoomCountValue", true, false) as Label if modal != null else null
	if not _check(modal != null and elevator_count_picker != null and stair_count_picker != null and is_equal_approx(elevator_count_picker.min_value, 1.0) and is_equal_approx(elevator_count_picker.max_value, 3.0) and is_equal_approx(elevator_count_picker.step, 1.0) and is_equal_approx(stair_count_picker.min_value, 1.0) and is_equal_approx(stair_count_picker.max_value, 3.0) and is_equal_approx(stair_count_picker.step, 1.0) and bool(elevator_count_picker.get_meta("custom_worksite_slider", false)) and bool(stair_count_picker.get_meta("custom_worksite_slider", false)) and elevator_count_value != null and stair_count_value != null, "Vertical Access must provide independent styled 1–3 elevator and staircase sliders with live count labels."):
		return
	elevator_count_picker.value = 3
	stair_count_picker.value = 2
	if not _check(elevator_count_value.text == "3 SHAFTS" and stair_count_value.text == "2 ROOMS", "Both vertical-access slider labels must update immediately as the sliders move."):
		return
	modal.call("_confirm")
	await process_frame
	if not _check(int(worksite.get_meta("selected_elevator_count", -1)) == 3 and int(worksite.get_meta("selected_staircase_count", -1)) == 2, "The Worksite must apply elevator and staircase counts independently."):
		return

	corridor_button.pressed.emit()
	await process_frame
	var cross_option := modal.find_child("BuildingCorridorLayoutOption_Crossshaped", true, false) as Button
	if not _check(cross_option == null, "Cross-shaped must be absent from the corridor layout picker."):
		return
	if not _check(BuildingInternalLayoutScript.normalise_corridor_layout("Cross-shaped") == "Straight", "Legacy Cross-shaped settings must safely normalize to Straight."):
		return

	factory.queue_free()
	await process_frame
	await physics_frame
	print("BUILDING_INTERNAL_LAYOUT_SMOKE_TEST: PASS")
	quit(0)
