extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
const SkyscraperFacadeBuilderScript = preload("res://scripts/world/skyscraper_facade_builder.gd")


func _initialize() -> void:
	call_deferred("_run_skyscraper_facade_panel_material_test")


func _run_skyscraper_facade_panel_material_test() -> void:
	print("SKYSCRAPER_FACADE_PANEL_MATERIAL_SMOKE_TEST: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	if not bool(factory.call("apply_building_configuration", {
		"floor_count": 10,
		"building_body_type": "Skyscraper Body"
	})):
		_fail("The Test Factory could not rebuild as a ten-floor Skyscraper Body.")
		return
	await process_frame

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	var facade := building.find_child("TestBuildingCurtainWallGlass", true, false) as MeshInstance3D if building != null else null
	var operable_panels := building.find_child("TestBuildingSkyscraperAwningWindows", true, false) as MultiMeshInstance3D if building != null else null
	if building == null or facade == null or facade.mesh == null or operable_panels == null or operable_panels.multimesh == null:
		_fail("The skyscraper curtain wall and its real operable window-panel system must both be generated.")
		return
	if (
		int(building.get_meta("front_entry_solid_side_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_fixed_glass_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_upper_body_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_body_panel_count", -1)) != 0
		or int(building.get_meta("front_entry_standalone_body_component_count", -1)) != 0
		or not bool(building.get_meta("front_entry_building_body_side_regions_are_continuous", false))
		or not bool(building.get_meta("front_entry_building_body_above_door_is_continuous", false))
		or not bool(building.get_meta("front_entry_standard_curtainwall_grid_continues_across_door_reveals", false))
		or int(facade.get_meta("entrance_body_panel_count", -1)) != 0
		or not bool(facade.get_meta("entrance_body_is_continuous_across_sides_and_header", false))
	):
		_fail("The skyscraper entrance must be a real opening in the standard continuous curtain wall, not three facade infill panels.")
		return
	var footprint: Vector2 = building.get_meta("footprint_metres", Vector2.ZERO)
	var facade_plane_z := footprint.y * 0.5 + SkyscraperFacadeBuilderScript.GLAZING_FACE_OFFSET_METRES
	var entry_leaf_width := float(building.get_meta("front_entry_door_leaf_width_metres", 0.0))
	var entry_door_bottom := float(building.get_meta("front_entry_door_leaf_bottom_metres", 0.0))
	var entry_door_top := float(building.get_meta("front_entry_door_leaf_top_metres", 0.0))
	if (
		not _mesh_contains_facade_vertex(facade.mesh as ArrayMesh, facade_plane_z, -entry_leaf_width, entry_door_bottom)
		or not _mesh_contains_facade_vertex(facade.mesh as ArrayMesh, facade_plane_z, entry_leaf_width, entry_door_bottom)
		or not _mesh_contains_facade_vertex(facade.mesh as ArrayMesh, facade_plane_z, -entry_leaf_width, entry_door_top)
		or not _mesh_contains_facade_vertex(facade.mesh as ArrayMesh, facade_plane_z, entry_leaf_width, entry_door_top)
		or not is_equal_approx(float(building.get_meta("front_entry_physical_opening_width_metres", 0.0)), entry_leaf_width * 2.0)
		or not is_equal_approx(float(building.get_meta("front_entry_physical_opening_height_metres", 0.0)), entry_door_top - entry_door_bottom)
	):
		_fail("The continuous curtain wall must carry the original facade plane and UV mapping right up to both door reveals and across the door header.")
		return
	if int(building.get_meta("front_entry_side_panel_grid_member_count", -1)) != 0:
		_fail("The entrance must not generate any special-case side-panel grid; the main curtain-wall builder owns the entire grid.")
		return
	if not is_equal_approx(float(building.get_meta("skyscraper_awning_window_max_open_angle_degrees", 0.0)), 30.0):
		_fail("Operable skyscraper awning windows must open to thirty degrees.")
		return
	var short_elevation_openings: Array = factory.call("_get_skyscraper_full_height_openings", 1, false)
	if not short_elevation_openings.is_empty():
		_fail("Skyscraper end elevations must remain continuously glazed; obsolete lift landing cut-outs are not allowed at corridor ends.")
		return

	var facade_material := facade.material_override as ShaderMaterial
	var building_visual := building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var black_frame_material := building_visual.get_surface_override_material(1) as StandardMaterial3D if building_visual != null else null
	var blue_skyscraper_material := SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
	if (
		facade_material == null
		or facade_material != blue_skyscraper_material
		or SkyscraperFacadeBuilderScript.create_vision_glass_material() != blue_skyscraper_material
		or SkyscraperFacadeBuilderScript.create_glass_material() != blue_skyscraper_material
	):
		_fail("The curtain wall, conventional vision-glass entry point and compatibility glass entry point must all resolve to one shared blue architectural-glass resource.")
		return
	if operable_panels.material_override != facade_material:
		_fail("Operable window panels must use the exact same material resource as the surrounding fixed facade panels.")
		return

	var black_frame_debug := "missing"
	if black_frame_material != null:
		black_frame_debug = "albedo=%s metallic=%.3f roughness=%.3f" % [black_frame_material.albedo_color.to_html(false).to_upper(), black_frame_material.metallic, black_frame_material.roughness]
	else:
		black_frame_debug = "material missing; building_visual=%s; building_body_type=%s" % [str(building_visual != null), str(building.get_meta("building_body_type", ""))]
	if black_frame_material == null or black_frame_material.albedo_color != Color("#000000") or not is_equal_approx(black_frame_material.roughness, 0.54) or not is_equal_approx(black_frame_material.metallic, 0.24):
		_fail("The surrounding skyscraper graphite structure must retain the solid black / 0.24 metallic / 0.54 roughness finish. Actual: %s" % black_frame_debug)
		return
	if facade_material.shader == null or not facade_material.shader.code.contains("ALPHA =") or facade_material.shader.code.contains("depth_draw_opaque") or not is_equal_approx(float(facade_material.get_shader_parameter("base_tint").a), 0.24) or not facade_material.shader.code.contains("CLEARCOAT = 0.0;"):
		_fail("The shared facade glass must remain transparent while preserving its restrained reflection response.")
		return
	var architectural_glass_shader_code: String = facade_material.shader.code
	if (
		not architectural_glass_shader_code.contains("depth_draw_never")
		or not architectural_glass_shader_code.contains("cull_disabled")
		or not architectural_glass_shader_code.contains("abs(dot(reflection_normal, normalize(VIEW)))")
		or not architectural_glass_shader_code.contains("float viewing_side_opacity = FRONT_FACING ? exterior_view_opacity : interior_view_opacity;")
		or not architectural_glass_shader_code.contains("ALPHA = mix(viewing_side_opacity, 0.92, reflection_amount);")
	):
		_fail("Architectural glass must transmit and reflect from both faces, with angle-dependent reflection rather than one-way mirror behaviour.")
		return
	if (
		not facade_material.shader.code.contains("MODEL_MATRIX[2].xyz")
		or not facade_material.shader.code.contains("mat3(VIEW_MATRIX) * awning_world_normal")
	):
		_fail("Operable facade modules must evaluate reflections using their own transformed outward normals.")
		return
	if (
		facade_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24)
		or not is_equal_approx(float(facade_material.get_shader_parameter("exterior_view_opacity")), 0.94)
		or not is_equal_approx(float(facade_material.get_shader_parameter("interior_view_opacity")), 0.24)
		or not is_equal_approx(float(facade_material.get_shader_parameter("surface_roughness")), 0.22)
		or not is_equal_approx(float(facade_material.get_shader_parameter("surface_metallic")), 0.16)
		or not is_equal_approx(float(facade_material.get_shader_parameter("specular_strength")), 0.72)
		or not is_equal_approx(float(facade_material.get_shader_parameter("fresnel_strength")), 0.82)
		or facade_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94")
		or black_frame_material.albedo_color == facade_material.get_shader_parameter("base_tint")
		or not is_equal_approx(black_frame_material.roughness, 0.54)
		or not is_equal_approx(black_frame_material.metallic, 0.24)
	):
		_fail("Skyscraper window panels must retain the shared facade colour and broad controlled reflection response.")
		return
	if (
		bool(facade_material.get_shader_parameter("module_grid_enabled"))
		or not is_zero_approx(float(facade_material.get_shader_parameter("panel_tint_variation")))
		or bool(building.get_meta("curtainwall_square_grid_enabled", true))
	):
		_fail("The facade must not visually outline window cells with a separate square grid or panel tint variation.")
		return

	var window_count := int(building.get_meta("skyscraper_awning_window_count", 0))
	var window_container := building.find_child("TestBuildingSkyscraperAwningWindowSystem", true, false) as Node3D
	var interaction_area := building.find_child("SkyscraperAwningWindowInteractionArea", true, false) as Area3D
	if (
		window_count <= 0
		or operable_panels.multimesh.instance_count != window_count
		or window_container == null
		or interaction_area == null
		or not bool(window_container.get_meta("static_glass_replacement", false))
		or not bool(window_container.get_meta("interior_hardware_only", false))
		or str(window_container.get_meta("closed_exterior_visibility", "")) != "same_shared_facade_panel_material_color_reflection_and_plane_no_window_signature"
		or not bool(operable_panels.get_meta("same_shared_facade_panel_material", false))
		or not bool(operable_panels.get_meta("closed_panel_finish_matches_fixed_facade", false))
	):
		_fail("Real room-linked operable window panels must remain functional while closed panes carry no separate exterior window signature.")
		return

	if (
		str(facade.get_meta("module_grid_rendering", "")) != "disabled_shared_uniform_facade_panel_finish"
		or not bool(facade.get_meta("window_panels_use_same_facade_panel_material", false))
		or bool(facade.get_meta("window_panels_have_distinct_exterior_finish", true))
	):
		_fail("The generated facade must explicitly record the shared panel material policy.")
		return

	print("SKYSCRAPER_FACADE_PANEL_MATERIAL_SMOKE_TEST: PASS")
	quit(0)


func _mesh_contains_facade_vertex(
	mesh: ArrayMesh,
	plane_z: float,
	expected_x: float,
	expected_y: float
) -> bool:
	if mesh == null or mesh.get_surface_count() != 1:
		return false
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if vertices.is_empty() or vertices.size() != uvs.size():
		return false
	var expected := Vector3(expected_x, expected_y, plane_z)
	for index in range(vertices.size()):
		if vertices[index].distance_to(expected) <= 0.002 and uvs[index].distance_to(Vector2(expected.x, expected.y)) <= 0.002:
			return true
	return false


func _fail(message: String) -> void:
	push_error("[SkyscraperFacadePanelMaterial] " + message)
	print("SKYSCRAPER_FACADE_PANEL_MATERIAL_SMOKE_TEST: FAIL")
	quit(1)
