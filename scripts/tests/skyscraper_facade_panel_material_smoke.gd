extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")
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
	if int(building.get_meta("front_entry_solid_side_panel_count", -1)) != 2 or str(building.get_meta("front_entry_solid_side_panel_finish_profile", "")) != "opaque_skyscraper_graphite_body_panel_infill" or int(building.get_meta("front_entry_fixed_glass_panel_count", -1)) != 1:
		_fail("The skyscraper entrance must replace both side-glass panes with opaque panels matching its graphite body structure, leaving only the top transom.")
		return
	var short_elevation_openings: Array = factory.call("_get_skyscraper_full_height_openings", 1, false)
	if not short_elevation_openings.is_empty():
		_fail("Skyscraper end elevations must remain continuously glazed; obsolete lift landing cut-outs are not allowed at corridor ends.")
		return

	var facade_material := facade.material_override as ShaderMaterial
	var building_visual := building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var graphite_facade_material := building_visual.get_surface_override_material(2) as StandardMaterial3D if building_visual != null else null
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

	var graphite_material_debug := "missing"
	if graphite_facade_material != null:
		graphite_material_debug = "albedo=%s metallic=%.3f roughness=%.3f" % [graphite_facade_material.albedo_color.to_html(false).to_upper(), graphite_facade_material.metallic, graphite_facade_material.roughness]
	else:
		graphite_material_debug = "material missing; building_visual=%s; building_body_type=%s" % [str(building_visual != null), str(building.get_meta("building_body_type", ""))]
	if graphite_facade_material == null or graphite_facade_material.albedo_color != Color("#0A1B2B") or not is_equal_approx(graphite_facade_material.roughness, 0.54) or not is_equal_approx(graphite_facade_material.metallic, 0.24):
		_fail("The surrounding skyscraper graphite structure must retain the approved #0A1B2B / 0.24 metallic / 0.54 roughness finish. Actual: %s" % graphite_material_debug)
		return
	if facade_material.shader == null or not facade_material.shader.code.contains("depth_draw_opaque") or not facade_material.shader.code.contains("CLEARCOAT = 0.0;"):
		_fail("The shared facade panel material must remain opaque and must not add a separate clearcoat finish.")
		return
	if (
		not facade_material.shader.code.contains("MODEL_MATRIX[2].xyz")
		or not facade_material.shader.code.contains("mat3(VIEW_MATRIX) * awning_world_normal")
	):
		_fail("Operable facade modules must evaluate reflections using their own transformed outward normals.")
		return
	if (
		facade_material.get_shader_parameter("base_tint") != Color("#4F91B2")
		or not is_equal_approx(float(facade_material.get_shader_parameter("surface_roughness")), 0.22)
		or not is_equal_approx(float(facade_material.get_shader_parameter("surface_metallic")), 0.16)
		or not is_equal_approx(float(facade_material.get_shader_parameter("specular_strength")), 0.72)
		or not is_equal_approx(float(facade_material.get_shader_parameter("fresnel_strength")), 0.30)
		or facade_material.get_shader_parameter("reflected_sky_tint") != Color("#A8CFE2")
		or graphite_facade_material.albedo_color == facade_material.get_shader_parameter("base_tint")
		or not is_equal_approx(graphite_facade_material.roughness, 0.54)
		or not is_equal_approx(graphite_facade_material.metallic, 0.24)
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


func _fail(message: String) -> void:
	push_error("[SkyscraperFacadePanelMaterial] " + message)
	print("SKYSCRAPER_FACADE_PANEL_MATERIAL_SMOKE_TEST: FAIL")
	quit(1)
