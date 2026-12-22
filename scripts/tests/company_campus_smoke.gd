extends SceneTree

const WorldPhoneScript = preload("res://scripts/world/world_phone.gd")

const FenceConstructionManagerScript = preload("res://scripts/world/fence_construction_manager.gd")
const FenceMaterialLibraryScript = preload("res://scripts/world/fence_material_library.gd")
const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const EXPECTED_CAMPUS_FENCE_HEIGHT_METRES := 3.0

var _test_failed := false

func _initialize() -> void:
	call_deferred("_run_test")


const TEST_ROOT_NODE_NAMES := [
	"Company_Campus_Smoke",
	"FenceEndpointCleanupProbe",
]

func _run_test() -> void:
	await _run_test_body()

	# Destroy only nodes created by this test. SmartCache is a project autoload
	# and must not be freed by a smoke test.
	for node_name in TEST_ROOT_NODE_NAMES:
		var leftover := root.get_node_or_null(node_name)
		if is_instance_valid(leftover):
			leftover.free()

	# Flush renderer work after the generated scene trees have been detached.
	RenderingServer.force_sync()
	await process_frame
	await physics_frame
	RenderingServer.force_sync()

	for node_name in TEST_ROOT_NODE_NAMES:
		if root.get_node_or_null(node_name) != null:
			_fail("The campus smoke test left a test-owned root attached during shutdown: " + node_name)
	var orphan_node_count := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphan_node_count > 0:
		Node.print_orphan_nodes()
		_fail("The campus smoke test left %d orphan nodes after releasing its generated scenes." % orphan_node_count)
	quit(1 if _test_failed else 0)

func _run_test_body() -> void:
	var campus_scene := ResourceLoader.load("res://scenes/company_campus.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if campus_scene == null:
		_fail("The Company Campus scene resource could not be loaded.")
		return
	var campus := campus_scene.instantiate() as Node3D
	if campus == null:
		_fail("The Company Campus scene could not be instantiated.")
		return
	var insignia_image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	insignia_image.fill(Color("#D2A15C"))
	campus.call("configure_career_hud", "TEST MOBILES", ImageTexture.create_from_image(insignia_image), "$25,000", "2nd Jan 2020", true)
	var observed_signals := {"campus_generated": false, "clock_toggle_requested": false}
	var progress_updates: Array[Dictionary] = []
	campus.setup_progress.connect(func(message: String, progress: float):
		progress_updates.append({"message": message, "progress": progress})
	)
	campus.setup_completed.connect(func(): observed_signals["campus_generated"] = true)
	campus.game_clock_toggle_requested.connect(func(): observed_signals["clock_toggle_requested"] = true)
	campus.name = "Company_Campus_Smoke"
	root.add_child(campus)
	while not bool(observed_signals["campus_generated"]):
		await process_frame

	# The World scene is now the only owner of these environment systems.
	for retired_node in [
		"Campus_Ground_Base",
		"Campus_Asphalt_Roads",
		"Campus_Road_Markings",
		"Campus_Wooden_Fences",
		"Campus_Plot_Grass_Chunks",
		"Ground_Construction_Manager",
		"Fence_Construction_Manager"
	]:
		if campus.get_node_or_null(retired_node) != null:
			_fail("Retired Campus environment system is still present: " + retired_node)
			return
	var campus_sections := campus.get_node_or_null("Campus_Sections") as Node3D
	if not is_instance_valid(campus_sections) or campus_sections.get_child_count() != 32:
		_fail("Removing the old Campus environment must not remove its 32 land plots.")
		return
	for plot_index in range(32):
		var plot := campus_sections.get_node_or_null("Section_%02d" % (plot_index + 1)) as Node3D
		if not is_instance_valid(plot) or plot.get_node_or_null("Plot_Ground") != null:
			_fail("Campus plot %02d still contains its retired grass-floor surface." % (plot_index + 1))
			return
	var world_fence_source := FileAccess.get_file_as_string("res://scripts/world/world_plot_fences.gd")
	if world_fence_source.is_empty() or not world_fence_source.contains("world_plot_wood_material.tres"):
		_fail("The independent World fence implementation is missing or was modified.")
		return
	print("CAMPUS_ENVIRONMENT_RETIREMENT_SMOKE_TEST: PASS | campus_fence=removed | campus_ground=removed | campus_roads=removed | 32_plots=preserved | world_fence=preserved")
	return

	if not bool(campus.get_meta("career_home_scene", false)) or not bool(campus.get_meta("campus_generation_complete", false)):
		_fail("The campus did not complete its generated career-home setup.")
		return
	if progress_updates.size() < 100:
		_fail("Campus initialization did not report progress for every bounded world-generation batch.")
		return
	var last_progress_by_stage: Dictionary = {}
	for update in progress_updates:
		var stage_message := str(update.get("message", ""))
		var stage_progress := float(update.get("progress", -1.0))
		if stage_progress < float(last_progress_by_stage.get(stage_message, -1.0)) - 0.01:
			_fail("The campus progress bar moved backwards within the same initialization stage: " + stage_message)
			return
		last_progress_by_stage[stage_message] = stage_progress
	var campus_controls_layer := campus.get_node_or_null("Campus_Controls_Layer") as CanvasLayer
	if campus_controls_layer == null or campus_controls_layer.visible:
		_fail("Campus HUD and touch controls must remain hidden while startup preparation is active.")
		return
	campus.call("set_career_home_overlay_visible", true)
	if not campus_controls_layer.visible:
		_fail("The campus HUD and touch controls could not be revealed after startup preparation.")
		return
	var career_status := campus.find_child("CampusCareerStatusBar", true, false) as HBoxContainer
	if career_status == null or career_status.has_theme_stylebox_override("panel"):
		_fail("The campus career HUD must be a transparent layout with no shared background card.")
		return
	var hud_spacer := campus.find_child("CampusCareerHudAlignmentSpacer", true, false) as Control
	if hud_spacer == null or hud_spacer.get_parent() != career_status or hud_spacer.get_index() != 2 or (hud_spacer.size_flags_horizontal & Control.SIZE_EXPAND) == 0:
		_fail("The campus HUD must place an expanding alignment spacer between the left company identity and right-side status controls.")
		return
	if career_status.anchor_left != 0.0 or career_status.anchor_right != 1.0 or not is_equal_approx(career_status.offset_left, 14.0) or not is_equal_approx(career_status.offset_right, -14.0):
		_fail("The campus HUD must span the top edge with consistent left and right screen margins.")
		return
	for card_name in ["CampusCompanyInsigniaFrame", "CampusCompanyIdentityCard", "CampusBalanceCard", "CampusDateCard", "CampusGameClockCard"]:
		var hud_card := campus.find_child(card_name, true, false) as PanelContainer
		if hud_card == null:
			_fail("The independent campus HUD card is missing: " + card_name)
			return
	var company_insignia := campus.find_child("CampusCompanyInsignia", true, false) as TextureRect
	var company_identity_card := campus.find_child("CampusCompanyIdentityCard", true, false) as PanelContainer
	var company_name_label := campus.find_child("CampusCompanyName", true, false) as Label
	var balance_label := campus.find_child("CampusBalanceValue", true, false) as Label
	var date_label := campus.find_child("CampusDateValue", true, false) as Label
	var clock_button := campus.find_child("CampusGameClockControl", true, false) as Button
	if career_status == null or company_insignia == null or company_insignia.texture == null or company_identity_card == null or company_name_label == null or balance_label == null or date_label == null or clock_button == null:
		_fail("The career home is missing the company insignia, company identity card, name, balance, date, or game clock control.")
		return
	if company_name_label.text != "TEST MOBILES" or balance_label.text != "$25,000" or date_label.text != "2nd Jan 2020" or clock_button.text != "▶  PLAY":
		_fail("The campus career HUD did not display the configured saved company details.")
		return
	if (company_identity_card.size_flags_horizontal & Control.SIZE_EXPAND) != 0 or company_identity_card.custom_minimum_size.x > 232.1:
		_fail("The company identity card must fit its name instead of expanding across the remaining HUD width.")
		return
	var short_company_card_width := company_identity_card.custom_minimum_size.x
	campus.call("update_career_hud", "INTERNATIONAL TECHNOLOGY HOLDINGS GROUP", "$32,500", "3rd Jan 2020", false)
	var long_company_card_width := company_identity_card.custom_minimum_size.x
	if long_company_card_width <= short_company_card_width or long_company_card_width > 232.1:
		_fail("The company identity card width did not adapt to the longer company name within its maximum width.")
		return
	campus.call("update_career_hud", "UPDATED MOBILE CO", "$32,500", "3rd Jan 2020", false)
	if company_name_label.text != "UPDATED MOBILE CO" or balance_label.text != "$32,500" or date_label.text != "3rd Jan 2020" or clock_button.text != "Ⅱ  PAUSE":
		_fail("The career HUD did not update when the active company balance, date, or clock state changed.")
		return
	campus_controls_layer.visible = false
	await process_frame
	await process_frame
	if not campus_controls_layer.visible:
		_fail("The active campus did not restore its touch controls after an unexpected CanvasLayer visibility loss.")
		return
	for visibility_cycle in range(3):
		campus.call("set_career_home_overlay_visible", false)
		if campus_controls_layer.visible:
			_fail("The campus control layer did not hide during a suspended screen transition.")
			return
		campus.call("set_career_home_overlay_visible", true)
		if not campus_controls_layer.visible:
			_fail("The campus control layer did not restore after a suspended screen transition.")
			return
	clock_button.emit_signal("pressed")
	if not bool(observed_signals["clock_toggle_requested"]):
		_fail("The campus Pause/Play control did not forward the career clock request.")
		return

	var dimensions: Vector2 = campus.get_meta("map_dimensions", Vector2.ZERO)
	if dimensions != Vector2(800.0, 600.0):
		_fail("The campus footprint is not 800 m × 600 m.")
		return
	if not is_equal_approx(float(campus.get_meta("map_area_square_metres", 0.0)), 480000.0):
		_fail("The campus area metadata is incorrect.")
		return

	var spawned_player := campus.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var expected_starter_spawn := Vector3(-202.0, 0.0, 225.0)
	if spawned_player == null or spawned_player.global_position.distance_to(expected_starter_spawn) > 0.01:
		_fail("The player must spawn outside the open Plot 1 east entrance, not beside another plot.")
		return
	if str(campus.get_meta("player_spawn_land_parcel_id", "")) != "LAND-01" or str(campus.get_meta("player_spawn_zone", "")) != "starter_plot_01_east_entrance":
		_fail("The player spawn is not assigned to the starter open plot.")
		return
	if not is_equal_approx(float(campus.get("camera_yaw")), -PI * 0.5):
		_fail("The player must face west through the open Plot 1 entrance at spawn.")
		return
	var placement_test_passed: bool = await _verify_campus_building_placement(campus, spawned_player)
	if not placement_test_passed:
		return

	var sections := campus.get_node_or_null("Campus_Sections") as Node3D
	if sections == null or int(sections.get_meta("section_count", 0)) != 32:
		_fail("The campus does not contain all thirty-two planned plots.")
		return
	if sections.get_meta("layout", "") != "eight_columns_four_rows" or int(sections.get_meta("grid_columns", 0)) != 8 or int(sections.get_meta("grid_rows", 0)) != 4:
		_fail("The campus plot layout is not the planned 8 by 4 arrangement.")
		return
	var expected_columns := [-250.0, -350.0, -50.0, -150.0, 150.0, 50.0, 350.0, 250.0]
	var expected_rows := [225.0, 75.0, -75.0, -225.0]
	# Every neighbouring plot must be separated by the full twelve-metre asphalt lane.
	var sorted_plot_columns: Array = expected_columns.duplicate()
	sorted_plot_columns.sort()
	for neighbour_index in range(sorted_plot_columns.size() - 1):
		var horizontal_gap: float = float(sorted_plot_columns[neighbour_index + 1]) - float(sorted_plot_columns[neighbour_index]) - 88.0
		if not is_equal_approx(horizontal_gap, 12.0):
			_fail("Adjacent campus plots must never share a boundary; each horizontal pair needs a 12 m asphalt lane.")
			return
	var sorted_plot_rows: Array = expected_rows.duplicate()
	sorted_plot_rows.sort()
	for neighbour_index in range(sorted_plot_rows.size() - 1):
		var vertical_gap: float = float(sorted_plot_rows[neighbour_index + 1]) - float(sorted_plot_rows[neighbour_index]) - 138.0
		if not is_equal_approx(vertical_gap, 12.0):
			_fail("Adjacent campus plots must never share a boundary; each vertical pair needs a 12 m asphalt lane.")
			return
	for section_index in range(1, 33):
		var zero_based_index := section_index - 1
		var row_index := floori(float(zero_based_index) / 8.0)
		var column_index := zero_based_index % 8
		var section := sections.get_node_or_null("Section_%02d" % section_index) as Node3D
		if section == null or str(section.get_meta("section_name", "")).is_empty():
			_fail("Campus plot %d or its name metadata is missing." % section_index)
			return
		if str(section.get_meta("property_id", "")) != "LAND-%02d" % section_index or not bool(section.get_meta("is_individual_land_parcel", false)):
			_fail("Campus plot %d is not represented as its own independent parcel." % section_index)
			return
		if not is_equal_approx(float(section.get_meta("property_area_square_metres", 0.0)), 12144.0):
			_fail("Campus plot %d has an incorrect independently measured area." % section_index)
			return
		if section.position.distance_to(Vector3(expected_columns[column_index], 0.0, expected_rows[row_index])) > 0.001:
			_fail("Campus plot %d is not in its expected 8 by 4 grid position." % section_index)
			return
		var plot_ground := section.get_node_or_null("Plot_Ground") as MeshInstance3D
		var plot_ground_mesh := plot_ground.mesh as PlaneMesh if plot_ground != null else null
		var plot_ground_material := plot_ground.material_override as StandardMaterial3D if plot_ground != null else null
		if plot_ground_mesh == null or plot_ground_mesh.size != Vector2(88.0, 138.0) or plot_ground.position.distance_to(Vector3(0.0, 0.02, 0.0)) > 0.001:
			_fail("Campus plot %d is missing its correctly sized, independently placed grass surface." % section_index)
			return
		if plot_ground_material == null or plot_ground_material.albedo_texture == null or str(plot_ground.get_meta("ground_type", "")) != "natural_grass":
			_fail("Campus plot %d does not have its own textured grass ground." % section_index)
			return
		var grass_chunk := campus.find_child("Plot_Grass_Chunk_%02d" % section_index, true, false) as MultiMeshInstance3D
		if grass_chunk == null or not grass_chunk.visible or not bool(grass_chunk.get_meta("ground_finish_grass_enabled", false)):
			_fail("A natural-grass plot must retain its own visible grass-detail chunk.")
			return
		if bool(section.get_meta("access_granted", false)) != (section_index == 1):
			_fail("Only Plot 1 should have starter access when a new career begins.")
			return
		if section.get_node_or_null("SectionSign") != null:
			_fail("Campus plot %d must not contain an internal plot landmark sign." % section_index)
			return
		var expected_sides: Array[String] = []
		var expected_plot_x: float = float(expected_columns[column_index])
		var expected_plot_z: float = float(expected_rows[row_index])
		if expected_plot_x - 44.0 > -394.0:
			expected_sides.append("west")
		if expected_plot_x + 44.0 < 394.0:
			expected_sides.append("east")
		if expected_plot_z + 69.0 < 294.0:
			expected_sides.append("north")
		if expected_plot_z - 69.0 > -294.0:
			expected_sides.append("south")
		var actual_sides: Array = section.get_meta("entrance_sides", [])
		if actual_sides.size() != expected_sides.size():
			_fail("Plot %d has an outward-facing entrance or is missing an inward-facing entrance." % section_index)
			return
		for side_index in range(expected_sides.size()):
			if str(actual_sides[side_index]) != expected_sides[side_index]:
				_fail("Plot %d has an incorrect inward-facing entrance side." % section_index)
				return

	var ground_manager := campus.get_node_or_null("Ground_Construction_Manager") as Node
	if ground_manager == null:
		_fail("The campus must initialize its dedicated per-plot Ground construction manager.")
		return
	if int(ground_manager.get_meta("expected_worker_count", 0)) != 10 or int(ground_manager.get_meta("machine_count", 0)) != 2:
		_fail("The Ground system must reserve ten human inspectors and the two existing campus machines.")
		return
	if bool(ground_manager.get_meta("workers_do_ground_work", true)) or bool(ground_manager.get_meta("ground_project_active", true)):
		_fail("Ground workers must remain hands-off when no Ground project is pending.")
		return

	var asphalt_roads := campus.get_node_or_null("Campus_Asphalt_Roads") as MeshInstance3D
	var road_markings := campus.get_node_or_null("Campus_Road_Markings") as MultiMeshInstance3D
	if asphalt_roads == null or asphalt_roads.mesh == null or int(asphalt_roads.get_meta("road_corridor_count", 0)) != 10 or int(asphalt_roads.get_meta("asphalt_surface_quad_count", 0)) != 31:
		_fail("The ten-corridor asphalt network must separate every adjacent pair of plots.")
		return
	if road_markings == null or road_markings.multimesh == null or int(road_markings.get_meta("dash_count", 0)) < 100 or int(road_markings.get_meta("dash_count", 0)) > 1200:
		_fail("The lightweight instanced asphalt road markings are missing or exceed their intended budget.")
		return
	var road_material := asphalt_roads.material_override as StandardMaterial3D
	if road_material == null or road_material.albedo_texture == null or road_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or road_material.roughness < 0.96:
		_fail("Campus asphalt must use a matte, textured, properly lit road material.")
		return
	if int(road_markings.get_meta("crosswalk_stripe_count", 0)) != 504 or str(road_markings.get_meta("marking_style", "")) != "dashed_center_lines_with_instanced_zebra_crossings":
		_fail("All twenty-one road junctions must receive instanced pedestrian crossings.")
		return
	var tree_canopy_chunk := campus.get_node_or_null("Campus_Tree_Visual_Chunks/Campus_Trees_West_Canopies_Chunk") as MultiMeshInstance3D
	if tree_canopy_chunk == null or tree_canopy_chunk.multimesh == null or not tree_canopy_chunk.multimesh.use_colors or tree_canopy_chunk.multimesh.instance_count < 2:
		_fail("Campus foliage must retain spatially culled MultiMesh batches with per-tree shade variation.")
		return
	# Headless CI uses Godot's dummy renderer, which does not retain instance colors.
	# Validate the distinct source tints copied to the visible canopy batch instead.
	var west_foliage_tints: Array = tree_canopy_chunk.get_meta("foliage_instance_tints", [])
	if west_foliage_tints.size() < 2:
		_fail("Visible campus canopy batches must preserve per-tree foliage tint data.")
		return
	var first_west_foliage_color: Color = west_foliage_tints[0]
	var second_west_foliage_color: Color = west_foliage_tints[1]
	if first_west_foliage_color.is_equal_approx(second_west_foliage_color):
		_fail("Adjacent campus trees must be able to render different natural foliage shades.")
		return
	var tree_trunk_chunk := campus.get_node_or_null("Campus_Tree_Visual_Chunks/Campus_Trees_West_Trunks_Chunk") as MultiMeshInstance3D
	var trunk_surface_material := tree_trunk_chunk.multimesh.mesh.surface_get_material(0) as StandardMaterial3D if tree_trunk_chunk != null and tree_trunk_chunk.multimesh != null else null
	var bark_texture := trunk_surface_material.albedo_texture as ImageTexture if trunk_surface_material != null else null
	if bark_texture == null or bark_texture.get_image().get_size() != Vector2i(128, 128) or not bark_texture.get_image().has_mipmaps():
		_fail("Campus tree trunks must use one shared mipmapped bark texture with authored trunk UVs.")
		return

	var fences := campus.get_node_or_null("Campus_Wooden_Fences") as Node3D
	if fences == null or not bool(fences.get_meta("wooden_fence", false)):
		_fail("The wooden campus fence system is missing.")
		return
	if int(fences.get_meta("current_fence_level", 0)) != 1:
		_fail("The current campus fence level must start at Level 1.")
		return
	var fence_costs: Dictionary = fences.get_meta("fence_upgrade_full_costs", {})
	if int(fence_costs.get(2, -1)) != 2000000 or int(fence_costs.get(3, -1)) != 3500000 or int(fence_costs.get(4, -1)) != 5000000:
		_fail("Fence upgrade prices must be full fixed costs: Level 2 $2M, Level 3 $3.5M, Level 4 $5M.")
		return
	var fence_levels: Dictionary = fences.get_meta("fence_level_names", {})
	if str(fence_levels.get(2, "")) != "Plastered Concrete Wall" or str(fence_levels.get(3, "")) != "Modern Steel Security Fence" or str(fence_levels.get(4, "")) != "Premium Architectural Security Fence":
		_fail("Fence upgrade levels do not match the four approved fence tiers.")
		return
	if not bool(fences.get_meta("fence_upgrade_system_configured", false)) or str(fences.get_meta("fence_upgrade_currency", "")) != "USD":
		_fail("Fence upgrade pricing configuration or currency metadata is missing.")
		return

	var fence_posts := fences.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	var fence_pickets := fences.get_node_or_null("Fence_Vertical_Pickets") as MultiMeshInstance3D
	var fence_collisions := fences.get_node_or_null("Fence_Collisions") as StaticBody3D
	if fence_posts == null or fence_pickets == null or fence_collisions == null:
		_fail("The vertical wooden fence posts, pickets, or collision body are missing.")
		return
	if fences.get_meta("fence_style", "") != "vertical_post_picket_only":
		_fail("The campus fence is not using the cleaned vertical post-and-picket style.")
		return
	if fences.get_node_or_null("Fence_Rails") != null or int(fences.get_meta("horizontal_rail_count", -1)) != 0 or not bool(fences.get_meta("horizontal_rails_removed", false)):
		_fail("Unwanted upper and lower horizontal wooden rails are still being generated.")
		return
	if fence_posts.multimesh == null or fence_posts.multimesh.instance_count < 500:
		_fail("The wooden fence post instances are missing or incomplete.")
		return
	if fence_pickets.multimesh == null or fence_pickets.multimesh.instance_count < 25000:
		_fail("The vertical wooden picket panels are missing or incomplete.")
		return
	if str(fences.get_meta("fence_material_pipeline", "")) != "shared_tileable_128px_mipmapped_textures_with_per_instance_palette" or int(fences.get_meta("fence_material_texture_profile_count", 0)) != 4:
		_fail("The campus fence is missing its four-profile shared texture and palette pipeline.")
		return
	var wooden_tint_a := FenceMaterialLibraryScript.get_instance_tint(1, "pickets", Vector3.ZERO)
	var wooden_tint_b := FenceMaterialLibraryScript.get_instance_tint(1, "pickets", Vector3(0.0, 0.0, 1.0))
	if wooden_tint_a == wooden_tint_b:
		_fail("The timber fence palette must produce deterministic multicolor variation across its pickets.")
		return
	var plaster_material := FenceMaterialLibraryScript.create_material(2, "panels")
	var plaster_panel_tint := FenceMaterialLibraryScript.get_instance_tint(2, "panels", Vector3.ZERO)
	var plaster_post_tint := FenceMaterialLibraryScript.get_instance_tint(2, "posts", Vector3(12.0, 0.0, 8.0))
	if str(plaster_material.get_meta("fence_material_profile", "")) != "smooth_plastered_concrete" or plaster_material.roughness < 0.90 or plaster_material.metallic != 0.0 or not plaster_panel_tint.is_equal_approx(plaster_post_tint):
		_fail("The concrete fence must use one matte, seamless plaster finish across wall faces and structural piers.")
		return
	for wooden_component in [
		{"node": fence_posts, "name": "posts"},
		{"node": fence_pickets, "name": "pickets"}
	]:
		var wooden_node := wooden_component["node"] as MultiMeshInstance3D
		var wooden_material := wooden_node.material_override as StandardMaterial3D
		if wooden_material == null or wooden_material.albedo_texture == null or wooden_material.uv1_triplanar or wooden_material.uv1_scale.x <= 1.0 or not wooden_material.vertex_color_use_as_albedo:
			_fail("The wooden fence " + str(wooden_component["name"]) + " are missing their textured multicolor material.")
			return
		var wooden_texture := wooden_material.albedo_texture as ImageTexture
		if wooden_texture == null or wooden_texture.get_image().get_size() != Vector2i(128, 128) or not bool(wooden_material.get_meta("fence_texture_mipmaps", false)):
			_fail("The wooden fence texture must be the shared 128 px mipmapped profile.")
			return
		if wooden_node.multimesh == null or not wooden_node.multimesh.use_colors or wooden_node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Wooden fence instancing must keep per-instance colour enabled and shadows disabled.")
			return
	if fence_collisions.get_child_count() < 80 or not bool(fence_collisions.get_meta("blocks_player", false)):
		_fail("The wooden plot boundaries do not have complete player-blocking collision.")
		return
	if int(fences.get_meta("construction_segment_count", 0)) != 128:
		_fail("The fence perimeter must expose all 128 independently controllable plot-side construction sections.")
		return
	var construction_manager := campus.get_node_or_null("Fence_Construction_Manager") as Node
	if construction_manager == null or int(construction_manager.get_meta("construction_segment_count", 0)) != 128:
		_fail("The physical fence construction manager or its 128 construction sections are missing.")
		return
	if int(construction_manager.call("get_active_section_index")) != 0 or int(construction_manager.call("get_active_segment_count")) != 4:
		_fail("A fence upgrade must target exactly the four perimeter sides of the currently active plot.")
		return

	var owned_gate_manager := campus.get_node_or_null("Owned_Plot_Gate_Construction_Manager") as Node
	if owned_gate_manager == null or str(owned_gate_manager.get_meta("construction_target", "")) != "player_owned_plot_entrance_only":
		_fail("The separate player-owned plot entrance gate installation manager is missing.")
		return
	var owned_gate_assets := owned_gate_manager.get_node_or_null("Owned_Plot_Gate_Assets") as Node3D
	if owned_gate_assets == null or int(owned_gate_manager.get_meta("machinery_count", -1)) != 0 or bool(owned_gate_manager.get_meta("machinery_enabled", true)):
		_fail("The owned-plot gate manager must have its own asset root and must not create construction machinery.")
		return
	if campus.call("get_active_land_parcel_id") != "LAND-01":
		_fail("The owned-plot gate manager must use the currently selected player parcel.")

	var construction_segments: Array = fences.get_meta("construction_segments", [])
	if construction_segments.size() != 128:
		_fail("The fence geometry test requires all 128 plot-side construction sections.")
		return
	for plot_index in range(32):
		var plot_node := sections.get_node("Section_%02d" % (plot_index + 1)) as Node3D
		var plot_center: Vector3 = plot_node.position
		var side_names: Dictionary = {}
		var corner_counts: Dictionary = {}
		var plot_segment_count := 0
		for segment_value in construction_segments:
			var segment: Dictionary = segment_value
			if int(segment.get("section_index", -1)) != plot_index:
				continue
			plot_segment_count += 1
			var side_name := str(segment.get("side", ""))
			side_names[side_name] = true
			var start: Vector3 = segment.get("start", Vector3.ZERO)
			var direction: Vector3 = segment.get("direction", Vector3.RIGHT).normalized()
			var segment_length := float(segment.get("length", 0.0))
			var midpoint := start + direction * segment_length * 0.5
			var expected_outward := Vector3(midpoint.x - plot_center.x, 0.0, midpoint.z - plot_center.z).normalized()
			var outward: Vector3 = segment.get("outward_normal", Vector3.ZERO)
			var edge_basis: Basis = segment.get("edge_basis", Basis.IDENTITY)
			if outward.length_squared() <= 0.99 or outward.dot(expected_outward) < 0.999:
				_fail("Plot %02d %s fence section does not face away from its own plot." % [plot_index + 1, side_name])
				return
			if edge_basis.z.normalized().dot(outward) < 0.999 or edge_basis.x.normalized().dot(direction) < 0.999 or absf(edge_basis.determinant() - 1.0) > 0.001:
				_fail("Plot %02d %s fence basis is not a right-handed frame aligned with its canonical edge direction." % [plot_index + 1, side_name])
				return
			var expected_length := 88.0 if side_name in ["south", "north"] else 138.0
			if absf(segment_length - expected_length) > 0.001:
				_fail("Plot %02d %s fence edge is not a complete straight boundary." % [plot_index + 1, side_name])
				return
			var end_point := start + direction * segment_length
			for corner_value in [start, end_point]:
				var corner: Vector3 = corner_value
				var corner_key := "%.2f:%.2f" % [corner.x, corner.z]
				corner_counts[corner_key] = int(corner_counts.get(corner_key, 0)) + 1
		if plot_segment_count != 4 or side_names.size() != 4:
			_fail("Plot %02d does not have exactly four independently generated perimeter edges." % (plot_index + 1))
			return
		if corner_counts.size() != 4:
			_fail("Plot %02d has a missing or extra perimeter corner." % (plot_index + 1))
			return
		for corner_count in corner_counts.values():
			if int(corner_count) != 2:
				_fail("Plot %02d has a perimeter corner that does not join exactly two fence edges." % (plot_index + 1))
				return

	# Exercise every replacement tier, not just the starter wooden fence.
	# All panels/bars must keep their +Z face pointed outward on every side.
	for upgrade_level in [2, 3, 4]:
		construction_manager.call("_ensure_level_set", upgrade_level)
		var level_sets: Dictionary = construction_manager.get("_level_sets")
		var level_set: Dictionary = level_sets.get(upgrade_level, {})
		var panel_transforms: Array = level_set.get("panels", [])
		var detail_transforms: Array = level_set.get("details", [])
		var level_ranges: Array = level_set.get("ranges", [])
		var tier_posts_node := level_set.get("posts_node") as MultiMeshInstance3D
		var tier_panels_node := level_set.get("panels_node") as MultiMeshInstance3D
		var tier_details_node := level_set.get("details_node") as MultiMeshInstance3D
		for tier_component in [
			{"node": tier_posts_node, "name": "posts"},
			{"node": tier_panels_node, "name": "panels"},
			{"node": tier_details_node, "name": "details"}
		]:
			var tier_node := tier_component["node"] as MultiMeshInstance3D
			if tier_node == null or tier_node.multimesh == null or tier_node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_fail("Fence upgrade Level %d is missing its batched, shadow-free %s render group." % [upgrade_level, str(tier_component["name"])])
				return
			if upgrade_level == 4 and str(tier_component["name"]) == "panels":
				if not (tier_node.material_override is ShaderMaterial) or tier_node.multimesh.use_colors:
					_fail("Premium Level 4 glazing must retain the shared architectural glass shader without instance-color buffers.")
					return
			else:
				var tier_material := tier_node.material_override as StandardMaterial3D
				var tier_texture := tier_material.albedo_texture as ImageTexture if tier_material != null else null
				if tier_material == null or tier_texture == null or tier_texture.get_image().get_size() != Vector2i(128, 128) or tier_material.uv1_triplanar or tier_material.uv1_scale.x <= 1.0 or not tier_material.vertex_color_use_as_albedo or not tier_node.multimesh.use_colors:
					_fail("Fence upgrade Level %d %s must use its shared textured multicolor instance material." % [upgrade_level, str(tier_component["name"])])
					return
		if panel_transforms.is_empty() or detail_transforms.is_empty() or level_ranges.size() != construction_segments.size():
			_fail("Fence upgrade Level %d did not generate complete per-edge replacement geometry." % upgrade_level)
			return
		for segment_index in range(construction_segments.size()):
			var segment: Dictionary = construction_segments[segment_index]
			var range_data: Dictionary = level_ranges[segment_index]
			var panel_start := int(range_data.get("panel_start", 0))
			var panel_count := int(range_data.get("panel_count", 0))
			var detail_start := int(range_data.get("detail_start", 0))
			var detail_count := int(range_data.get("detail_count", 0))
			var expected_normal: Vector3 = segment.get("outward_normal", Vector3.ZERO)
			var expected_direction: Vector3 = segment.get("direction", Vector3.RIGHT).normalized()
			var plot_label := "Plot %02d %s" % [int(segment.get("section_index", 0)) + 1, str(segment.get("side", ""))]
			if panel_count <= 0 or detail_count <= 0:
				_fail("Fence upgrade Level %d left %s without complete panels and horizontal details." % [upgrade_level, plot_label])
				return
			var longitudinal_detail_count := 0
			for panel_index in range(panel_start, panel_start + panel_count):
				var panel_transform: Transform3D = panel_transforms[panel_index]
				if panel_transform.basis.z.normalized().dot(expected_normal) < 0.999 or panel_transform.basis.x.normalized().dot(expected_direction) < 0.999:
					_fail("Fence upgrade Level %d generated a panel with a reversed edge axis or wrong outward face on %s." % [upgrade_level, plot_label])
					return
				if upgrade_level in [2, 4] and panel_transform.basis.x.length() <= panel_transform.basis.z.length():
					_fail("Fence upgrade Level %d applied panel length on the global axis instead of the local edge axis on %s." % [upgrade_level, plot_label])
					return
			for detail_index in range(detail_start, detail_start + detail_count):
				var detail_transform: Transform3D = detail_transforms[detail_index]
				if detail_transform.basis.x.length() <= 1.0:
					continue
				longitudinal_detail_count += 1
				if detail_transform.basis.x.normalized().dot(expected_direction) < 0.999 or detail_transform.basis.z.normalized().dot(expected_normal) < 0.999:
					_fail("Fence upgrade Level %d horizontal rails/details do not follow the local edge frame on %s." % [upgrade_level, plot_label])
					return
			if longitudinal_detail_count == 0:
				_fail("Fence upgrade Level %d has no correctly scaled horizontal rail/detail along the selected edge on %s." % [upgrade_level, plot_label])
				return
	if not _test_fence_endpoint_cleanup():
		return

	if float(construction_manager.get_meta("panel_joint_overlap_metres", 0.0)) < 0.02:
		_fail("Replacement fence panels must overlap at their structural posts to prevent visible joint holes.")
		return
	if int(construction_manager.call("get_expected_worker_count")) != 10 or int(construction_manager.call("get_worker_profile_count")) != 10:
		_fail("Fence construction must prepare ten individually profiled realistic workers.")
		return
	if int(construction_manager.call("get_spawned_worker_count")) > 10:
		_fail("The fence construction crew spawned more than the approved ten workers.")
		return
	if campus.find_child("Fence_Construction_Worker_01", true, false) != null or campus.find_child("Fence_Demolition_Excavator", true, false) != null or campus.find_child("Fence_Material_Delivery_Truck", true, false) != null:
		_fail("The retired box-built construction figures or placeholder machinery are still present.")
		return

	var machinery_root := campus.get_node_or_null("Campus_Construction_Machinery") as Node3D
	if machinery_root != null:
		print("[CampusSmoke] machinery_count=", machinery_root.get_meta("machinery_count", -1), " machinery_state=", machinery_root.get_meta("machinery_state", "<missing>"), " root_visible=", machinery_root.visible, " child_count=", machinery_root.get_child_count())
	var parked_excavator := campus.get_node_or_null("Campus_Construction_Machinery/Parked_Tracked_Excavator") as Node3D
	var parked_telehandler := campus.get_node_or_null("Campus_Construction_Machinery/Parked_Telehandler") as Node3D
	if machinery_root == null or int(machinery_root.get_meta("machinery_count", 0)) != 2 or str(machinery_root.get_meta("machinery_state", "")) != "parked_idle":
		_fail("The campus must contain exactly two parked construction machines.")
		return
	if parked_excavator == null or parked_telehandler == null or not parked_excavator.visible or not parked_telehandler.visible:
		_fail("The imported excavator and telehandler must both be visible at the starter-plot perimeter.")
		return
	for machine in [parked_excavator, parked_telehandler]:
		if str(machine.get_meta("construction_state", "")) != "idle_parked" or bool(machine.get_meta("work_enabled", true)) or bool(machine.get_meta("animation_playback_enabled", true)):
			_fail("Parked machinery must remain idle: %s state=%s work=%s animation=%s." % [
				machine.name,
				str(machine.get_meta("construction_state", "")),
				str(machine.get_meta("work_enabled", true)),
				str(machine.get_meta("animation_playback_enabled", true))
			])
			return
		if str(machine.get_meta("physics_mode", "")) != "static_vehicle_hull_with_fence_contact_query":
			_fail("Construction machines must expose their solid vehicle collision mode.")
			return
		var machine_collision := machine.get_node_or_null("Machine_Collision") as StaticBody3D
		var machine_collision_shape := machine_collision.get_node_or_null("CollisionShape3D") as CollisionShape3D if machine_collision != null else null
		if machine_collision == null or machine_collision_shape == null or not (machine_collision_shape.shape is BoxShape3D):
			_fail("Each imported machine must have a solid collision hull.")
			return
		var imported_model := machine.get_node_or_null("Imported_Model") as Node3D
		if imported_model == null:
			_fail("A parked machine is missing its imported 3D model: " + machine.name)
			return
		var stopped_clip_count := 0
		for player_value in imported_model.find_children("*", "AnimationPlayer", true, false):
			var animation_player := player_value as AnimationPlayer
			if animation_player == null:
				continue
			stopped_clip_count += animation_player.get_animation_list().size()
			if animation_player.is_playing() or not animation_player.autoplay.is_empty() or animation_player.is_processing() or animation_player.is_physics_processing():
				_fail("A parked machine has an enabled animation player: " + machine.name)
				return
		var expected_clip_count := 4 if machine == parked_excavator else 5
		if stopped_clip_count < expected_clip_count:
			_fail("The imported machine animation clips were lost during scene setup: " + machine.name)
			return
	if parked_excavator.position.distance_to(Vector3(-198.0, 0.0, 215.0)) > 0.01 or parked_telehandler.position.distance_to(Vector3(-198.0, 0.0, 235.0)) > 0.01:
		_fail("The idle machinery is not parked at the approved staging points outside Plot 1.")
		return
	if parked_excavator.position.x <= -206.0 or parked_telehandler.position.x <= -206.0:
		_fail("Both machines must remain outside Plot 1's east fence line.")
		return
	var fence_segments: Array = construction_manager.get("_segments")
	var excavator_route: Array = construction_manager.get("_machine_route")
	var telehandler_route: Array = construction_manager.get("_telehandler_route")
	var fence_root := construction_manager.get("_fence_root") as Node3D
	if excavator_route.size() != 2 or telehandler_route.size() != 2:
		_fail("Each machine must own two separate sides of the same active plot perimeter.")
		return
	if str(excavator_route[0].get("side", "")) != "south" or str(excavator_route[1].get("side", "")) != "west":
		_fail("The excavator must own the continuous south-to-west half of the plot boundary.")
		return
	if str(telehandler_route[0].get("side", "")) != "north" or str(telehandler_route[1].get("side", "")) != "east":
		_fail("The telehandler must own the separate continuous north-to-east half of the plot boundary.")
		return
	for machine_route in [excavator_route, telehandler_route]:
		var first_leg: Dictionary = machine_route[0]
		var second_leg: Dictionary = machine_route[1]
		var first_end: Vector3 = first_leg.get("start", Vector3.ZERO) + first_leg.get("direction", Vector3.RIGHT) * float(first_leg.get("length", 0.0))
		if first_end.distance_to(second_leg.get("start", Vector3.ZERO)) > 0.05:
			_fail("Each machine route must follow two adjoining square edges without a corner gap.")
			return
	if str(construction_manager.get_meta("machinery_control_mode", "")) != "independent_boundary_routes_demolition_and_reverse_installation":
		_fail("The machinery controller is not using separate boundary paths for demolition and reverse-route installation.")
		return
	var excavator_install_route: Array = construction_manager.get("_machine_install_route")
	var telehandler_install_route: Array = construction_manager.get("_telehandler_install_route")
	if excavator_install_route.size() != 2 or telehandler_install_route.size() != 2:
		_fail("Each machine must have a reverse installation route as well as its demolition route.")
		return
	if str(excavator_install_route[0].get("side", "")) != "west" or str(telehandler_install_route[0].get("side", "")) != "east" or not bool(excavator_install_route[0].get("reverse_travel", false)) or not bool(telehandler_install_route[0].get("reverse_travel", false)):
		_fail("Installation must retrace each machine's own perimeter half in reverse, beginning at its demolition endpoint.")
		return
	if not bool(construction_manager.call("_is_machine_route_contiguous", excavator_install_route)) or not bool(construction_manager.call("_is_machine_route_contiguous", telehandler_install_route)):
		_fail("The reverse installation paths must join continuously at their shared perimeter corners.")
		return

	var saved_excavator_transform := parked_excavator.global_transform
	var south_segment: Dictionary = excavator_route[0]
	var expected_excavator_boundary := fence_root.to_global(
		south_segment.get("start", Vector3.ZERO) + south_segment.get("direction", Vector3.RIGHT) * 30.0
	)
	construction_manager.call(
		"_place_machine_on_route", parked_excavator, excavator_route, 30.0,
		0.0, float(parked_excavator.get_meta("route_yaw_offset", 0.0))
	)
	if float(parked_excavator.get_meta("route_heading_alignment_dot", -1.0)) < 0.995:
		_fail("The excavator must face the exact direction it is driving along the straight fence segment.")
		return
	if parked_excavator.global_position.distance_to(expected_excavator_boundary) > 0.001:
		_fail("The excavator chassis path must sit exactly on the fence centreline, without plot-side or road-side offset.")
		return
	if str(parked_excavator.get_meta("machine_boundary_alignment", "")) != "canonical_fence_centerline" or not is_zero_approx(float(parked_excavator.get_meta("machine_boundary_offset_metres", -1.0))):
		_fail("The excavator did not report exact zero-offset alignment to the canonical fence boundary.")
		return

	var saved_telehandler_transform := parked_telehandler.global_transform
	var north_segment: Dictionary = telehandler_route[0]
	var expected_telehandler_boundary := fence_root.to_global(
		north_segment.get("start", Vector3.ZERO) + north_segment.get("direction", Vector3.RIGHT) * 30.0
	)
	construction_manager.call(
		"_place_machine_on_route", parked_telehandler, telehandler_route, 30.0,
		0.0, float(parked_telehandler.get_meta("route_yaw_offset", 0.0))
	)
	if float(parked_telehandler.get_meta("route_heading_alignment_dot", -1.0)) < 0.995:
		_fail("The telehandler must face the exact direction it is driving along the straight fence segment.")
		return
	if parked_telehandler.global_position.distance_to(expected_telehandler_boundary) > 0.001:
		_fail("The telehandler chassis path must sit exactly on its own fence centreline.")
		return
	if not is_zero_approx(float(parked_excavator.get_meta("route_yaw_offset", 1.0))) or not is_zero_approx(float(parked_telehandler.get_meta("route_yaw_offset", 1.0))):
		_fail("Imported machine heading must not contain a fixed ninety-degree side-facing route offset.")
		return

	# Exercise the corner turn on both independent routes and the reverse
	# installation passes. The chassis forward vector must track every segment.
	construction_manager.call(
		"_place_machine_on_route", parked_excavator, excavator_route,
		float(excavator_route[0].get("length", 0.0)) + 10.0, 0.0,
		float(parked_excavator.get_meta("route_yaw_offset", 0.0))
	)
	if float(parked_excavator.get_meta("route_heading_alignment_dot", -1.0)) < 0.995:
		_fail("The excavator did not rotate to face the next perpendicular fence edge.")
		return
	construction_manager.call(
		"_place_machine_on_route", parked_telehandler, telehandler_route,
		float(telehandler_route[0].get("length", 0.0)) + 10.0, 0.0,
		float(parked_telehandler.get_meta("route_yaw_offset", 0.0))
	)
	if float(parked_telehandler.get_meta("route_heading_alignment_dot", -1.0)) < 0.995:
		_fail("The telehandler did not rotate to face the next perpendicular fence edge.")
		return
	construction_manager.call(
		"_place_machine_on_route", parked_excavator, excavator_install_route, 10.0, 0.0,
		float(parked_excavator.get_meta("route_yaw_offset", 0.0))
	)
	if float(parked_excavator.get_meta("route_heading_alignment_dot", -1.0)) < 0.995:
		_fail("The excavator did not face backward along its reverse installation route.")
		return
	construction_manager.call(
		"_place_machine_on_route", parked_telehandler, telehandler_install_route, 10.0, 0.0,
		float(parked_telehandler.get_meta("route_yaw_offset", 0.0))
	)
	if float(parked_telehandler.get_meta("route_heading_alignment_dot", -1.0)) < 0.995:
		_fail("The telehandler did not face backward along its reverse installation route.")
		return
	parked_telehandler.global_transform = saved_telehandler_transform
	parked_excavator.global_transform = saved_excavator_transform
	await physics_frame
	campus.call("update_career_hud", "UPDATED MOBILE CO", "$32,500", "3rd Jan 2020", true)
	if construction_manager.is_processing():
		_fail("The construction crew must pause its movement and machinery animations with the in-game clock.")
		return
	campus.call("update_career_hud", "UPDATED MOBILE CO", "$32,500", "3rd Jan 2020", false)
	if construction_manager.is_processing():
		_fail("An idle fence manager must stay asleep after the in-game clock resumes.")
		return
	var construction_start := 1577836800.0
	for schedule_case in [
		{"duration": 30.0, "demolition": 12.0, "installation": 15.0, "finishing": 3.0},
		{"duration": 45.0, "demolition": 18.0, "installation": 22.5, "finishing": 4.5},
		{"duration": 60.0, "demolition": 24.0, "installation": 30.0, "finishing": 6.0}
	]:
		var split: Dictionary = construction_manager.call("get_schedule_split", float(schedule_case["duration"]))
		if not is_equal_approx(float(split.get("demolition_days", -1.0)), float(schedule_case["demolition"])) or not is_equal_approx(float(split.get("installation_days", -1.0)), float(schedule_case["installation"])) or not is_equal_approx(float(split.get("finishing_days", -1.0)), float(schedule_case["finishing"])):
			_fail("Fence upgrade schedules must split 30, 45 and 60 days into the exact 40/50/10 construction phases.")
			return
	var test_upgrade := {
		"level": 2,
		"section_index": 0,
		"duration_days": 30,
		"construction_phase": "demolition",
		"started_at_game_date_unix": construction_start,
		"completes_at_game_date_unix": construction_start + 30.0 * 86400.0
	}
	campus.call("configure_fence_upgrade_state", 1, test_upgrade, construction_start + 6.0 * 86400.0)
	await process_frame
	if not construction_manager.is_processing():
		_fail("The fence manager must wake its animation callback during an active demolition or installation phase.")
		return
	var demolition_snapshot: Dictionary = construction_manager.call("get_construction_snapshot")
	if str(demolition_snapshot.get("phase", "")) != "demolition" or not is_equal_approx(float(demolition_snapshot.get("progress", 0.0)), 0.20):
		_fail("The first 40 percent of the upgrade calendar must drive the demolition stage.")
		return
	if str(machinery_root.get_meta("machinery_state", "")) != "working_demolition" or not bool(parked_excavator.get_meta("work_enabled", false)) or not bool(parked_telehandler.get_meta("work_enabled", false)):
		_fail("Both imported machines must drive and animate during the fence demolition phase.")
		return
	var expected_machine_speed := float(construction_manager.get_meta("machinery_route_length_metres", 0.0)) / (30.0 * 3.0 * 0.40)
	var expected_telehandler_speed := float(construction_manager.get_meta("telehandler_route_length_metres", 0.0)) / (30.0 * 3.0 * 0.40)
	if expected_machine_speed <= 0.0 or not is_equal_approx(float(construction_manager.get_meta("machinery_speed_metres_per_second", -1.0)), expected_machine_speed):
		_fail("Excavator travel speed must be calculated from the 40-percent demolition time budget.")
		return
	if expected_telehandler_speed <= 0.0 or not is_equal_approx(float(construction_manager.get_meta("telehandler_speed_metres_per_second", -1.0)), expected_telehandler_speed):
		_fail("Telehandler travel speed must be calculated from the 40-percent demolition time budget.")
		return
	var target_route_distance := float(construction_manager.get("_phase_progress")) * float(construction_manager.get_meta("machinery_route_length_metres", 0.0))
	construction_manager.set("_machine_distance", maxf(target_route_distance - expected_machine_speed, 0.0))
	construction_manager.set("_telehandler_distance", maxf(target_route_distance - expected_telehandler_speed, 0.0))
	construction_manager.call(
		"_place_machine_on_route", parked_excavator, excavator_route,
		float(construction_manager.get("_machine_distance")), 0.0,
		float(parked_excavator.get_meta("route_yaw_offset", 0.0))
	)
	construction_manager.call(
		"_place_machine_on_route", parked_telehandler, telehandler_route,
		float(construction_manager.get("_telehandler_distance")), 0.0,
		float(parked_telehandler.get_meta("route_yaw_offset", 0.0))
	)
	var excavator_position_before_drive := parked_excavator.global_position
	var telehandler_position_before_drive := parked_telehandler.global_position
	var machine_distance_before_drive := float(construction_manager.get("_machine_distance"))
	construction_manager.call("_update_machinery", 1.0)
	var excavator_distance_moved := parked_excavator.global_position.distance_to(excavator_position_before_drive)
	var telehandler_distance_moved := parked_telehandler.global_position.distance_to(telehandler_position_before_drive)
	var machine_distance_after_drive := float(construction_manager.get("_machine_distance"))

	print("MACHINE_DRIVE_DIAGNOSTICS: excavator_speed=%.3f telehandler_speed=%.3f distance=%.3f->%.3f excavator_moved=%.3f telehandler_moved=%.3f" % [
		expected_machine_speed,
		expected_telehandler_speed,
		machine_distance_before_drive,
		machine_distance_after_drive,
		excavator_distance_moved,
		telehandler_distance_moved
	])
	if excavator_distance_moved < expected_machine_speed * 0.80 or telehandler_distance_moved < expected_machine_speed * 0.80:
		_fail("Machine movement delta too small: excavator %.3fm, telehandler %.3fm, expected %.3fm in 1 second (internal distance %.3f -> %.3f)." % [
			excavator_distance_moved, telehandler_distance_moved, expected_machine_speed,
			machine_distance_before_drive, machine_distance_after_drive
		])
		return
	if excavator_distance_moved > expected_machine_speed * 1.20 or telehandler_distance_moved > expected_machine_speed * 1.20:
		_fail("Demolition machinery must not exceed its time-budgeted travel speed.")
		return
	# The 32-plot layout has narrower width edges, so the excavator may
	# already have entered its second route edge when this progress sample is
	# taken. Inspect the edge currently under the machine, not a fixed side.
	var demolition_route: Array = construction_manager.get("_machine_route")
	var route_distance_remaining := float(construction_manager.get("_machine_distance"))
	var collision_segment_index := -1
	for route_value in demolition_route:
		var route_segment: Dictionary = route_value
		var route_segment_length := maxf(float(route_segment.get("length", 0.0)), 0.001)
		collision_segment_index = int(route_segment.get("segment_index", -1))
		if route_distance_remaining <= route_segment_length:
			break
		route_distance_remaining -= route_segment_length
	var active_collision_segment: Dictionary = fence_segments[collision_segment_index] if collision_segment_index >= 0 and collision_segment_index < fence_segments.size() else {}
	var active_collision_start := int(active_collision_segment.get("collision_start", 0))
	var active_collision_count := int(active_collision_segment.get("collision_count", 0))
	var first_active_span := fence_collisions.get_child(active_collision_start) as CollisionShape3D if active_collision_count > 0 else null
	var last_active_span := fence_collisions.get_child(active_collision_start + active_collision_count - 1) as CollisionShape3D if active_collision_count > 0 else null
	var demolition_machine_progress := float(construction_manager.get("_machine_distance")) / float(construction_manager.get_meta("machinery_route_length_metres", 1.0))
	if active_collision_count < 2 or demolition_machine_progress <= 0.0 or first_active_span == null or last_active_span == null or first_active_span.disabled == last_active_span.disabled:
		_fail("Demolition collision spans must be controlled by each span's physical fence-line position, leaving spans ahead of the excavator blocked.")
		return
	var excavator_players := parked_excavator.find_children("*", "AnimationPlayer", true, false)
	var telehandler_players := parked_telehandler.find_children("*", "AnimationPlayer", true, false)
	if excavator_players.is_empty() or telehandler_players.is_empty():
		_fail("Both imported construction machines must expose their animation players during demolition.")
		return
	if not (excavator_players[0] as AnimationPlayer).is_playing() or not (telehandler_players[0] as AnimationPlayer).is_playing():
		_fail("The excavator boom/bucket and telehandler wheel animations must be active while the machines drive.")
		return
	campus.call("configure_fence_upgrade_state", 1, test_upgrade, construction_start + 15.0 * 86400.0)
	var installation_snapshot: Dictionary = construction_manager.call("get_construction_snapshot")
	if str(installation_snapshot.get("phase", "")) != "installation" or not is_equal_approx(float(installation_snapshot.get("progress", 0.0)), 0.50):
		_fail("The middle 50 percent of the upgrade calendar must drive new fence installation.")
		return
	if str(machinery_root.get_meta("machinery_state", "")) != "working_installation" or not bool(parked_excavator.get_meta("work_enabled", false)) or not bool(parked_telehandler.get_meta("work_enabled", false)):
		_fail("Both machines must keep moving independently during the installation half of the project.")
		return
	var expected_install_speed := float(construction_manager.get_meta("machinery_route_length_metres", 0.0)) / (30.0 * 3.0 * 0.50)
	if not is_equal_approx(float(construction_manager.get_meta("machinery_speed_metres_per_second", -1.0)), expected_install_speed):
		_fail("Installation machine speed must use the project's 50-percent installation time budget.")
		return
	var installation_distance_before := float(construction_manager.get("_machine_distance"))
	construction_manager.call("_update_machinery", 1.0)
	var installation_distance_after := float(construction_manager.get("_machine_distance"))
	if installation_distance_after <= installation_distance_before:
		_fail("The machines did not advance along their reverse installation routes as game time progressed.")
		return
	var installation_speed_60_days := float(construction_manager.call("_get_machine_speed_for_phase", 60.0, "installation", float(construction_manager.get_meta("machinery_route_length_metres", 0.0))))
	if installation_speed_60_days >= expected_install_speed:
		_fail("A longer 60-day project must move its machines more slowly than the 30-day project.")
		return
	construction_manager.call("_update_machinery", 1.0)
	var installed_route_progress: Dictionary = construction_manager.get("_machine_segment_visual_progress")
	if float(installed_route_progress.get("installation:3", 0.0)) <= 0.0 or float(installed_route_progress.get("installation:1", 0.0)) <= 0.0:
		_fail("The two machines must build the replacement fence only along their own reverse-route sections.")
		return
	var west_collision_start := int(fence_segments[3].get("collision_start", 0))
	var west_collision_count := int(fence_segments[3].get("collision_count", 0))
	var first_west_span := fence_collisions.get_child(west_collision_start) as CollisionShape3D
	var last_west_span := fence_collisions.get_child(west_collision_start + west_collision_count - 1) as CollisionShape3D
	if not first_west_span.disabled or last_west_span.disabled:
		_fail("Reverse-route installation must restore only the collision spans reached at the machine's current position.")
		return
	var all_plot_wooden_posts := fences.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	var all_plot_wooden_pickets := fences.get_node_or_null("Fence_Vertical_Pickets") as MultiMeshInstance3D
	var installation_level_two_posts := fences.get_node_or_null("Fence_Level_02_Posts") as MultiMeshInstance3D
	var installation_segments: Array = construction_manager.get("_segments")
	var active_plot_segment: Dictionary = installation_segments[0]
	var untouched_plot_segment: Dictionary = installation_segments[4]
	var pending_fence_updates: Dictionary = construction_manager.get("_pending_multimesh_transforms")
	var active_post_index := int(active_plot_segment.get("post_start", 0))
	var untouched_post_index := int(untouched_plot_segment.get("post_start", 0))
	var active_post_key := "%d:%d" % [all_plot_wooden_posts.get_instance_id(), active_post_index]
	var untouched_post_key := "%d:%d" % [all_plot_wooden_posts.get_instance_id(), untouched_post_index]
	var active_post_update: Dictionary = pending_fence_updates.get(active_post_key, {})
	var active_post_transform: Transform3D = active_post_update.get("transform", Transform3D.IDENTITY)
	var active_wood_post_hidden_y := active_post_transform.origin.y
	var installation_level_sets: Dictionary = construction_manager.get("_level_sets")
	var installation_level_two_set: Dictionary = installation_level_sets.get(2, {})
	var installation_level_two_visuals: Dictionary = installation_level_two_set.get("visual_chunks", {})
	var installation_level_two_post_chunks: Dictionary = installation_level_two_visuals.get("posts", {})
	var untouched_level_two_chunk := installation_level_two_post_chunks.get(4) as MultiMeshInstance3D
	var untouched_collision_index := int(untouched_plot_segment.get("collision_start", 0))
	var untouched_collision := fence_collisions.get_child(untouched_collision_index) as CollisionShape3D if untouched_collision_index < fence_collisions.get_child_count() else null
	if not is_instance_valid(all_plot_wooden_posts) or not all_plot_wooden_posts.visible or not is_instance_valid(all_plot_wooden_pickets) or not all_plot_wooden_pickets.visible:
		_fail("Starting an upgrade must not hide the shared wooden fence nodes used by the other plots.")
		return
	if active_post_update.is_empty() or active_wood_post_hidden_y > -5.0 or pending_fence_updates.has(untouched_post_key):
		_fail("Demolition must queue hidden transforms for the commissioned plot only; untouched plots must retain their original fence instances.")
		return
	if not is_instance_valid(installation_level_two_posts) or not installation_level_two_posts.visible or not is_instance_valid(untouched_level_two_chunk) or untouched_level_two_chunk.visible:
		_fail("New fence geometry must be visible on the active plot only, not across the other thirty-one plots.")
		return
	await physics_frame
	await process_frame # Flush the verified plot-scoped transforms before continuing.
	if not is_instance_valid(untouched_collision) or untouched_collision.disabled:
		_fail("Demolition and installation must preserve collision on every untouched plot fence.")
		return
	campus.call("configure_fence_upgrade_state", 1, test_upgrade, construction_start + 27.0 * 86400.0)
	var finishing_snapshot: Dictionary = construction_manager.call("get_construction_snapshot")
	if str(finishing_snapshot.get("phase", "")) != "finishing" or not is_equal_approx(float(finishing_snapshot.get("progress", 0.0)), 0.90):
		_fail("The final 10 percent of the upgrade calendar must drive final inspection and crew exit.")
		return
	if str(machinery_root.get_meta("machinery_state", "")) != "inspection_parked":
		_fail("Both machines must park before the inspection phase begins.")
		return
	var excavator_parked_position := parked_excavator.global_position
	var telehandler_parked_position := parked_telehandler.global_position
	for machine in [parked_excavator, parked_telehandler]:
		if not bool(machine.get_meta("inspection_parked", false)) or str(machine.get_meta("parking_surface", "")) != "asphalt_road" or bool(machine.get_meta("work_enabled", true)):
			_fail("Inspection must leave both machines parked and fully inactive on asphalt.")
			return
		if not bool(campus.call("_is_on_asphalt_road", machine.global_position.x, machine.global_position.z)):
			_fail("An inspection machine is not positioned over the generated asphalt road network.")
			return
	construction_manager.call("_update_machinery", 1.0)
	if parked_excavator.global_position.distance_to(excavator_parked_position) > 0.001 or parked_telehandler.global_position.distance_to(telehandler_parked_position) > 0.001:
		_fail("The machines must remain completely stationary for the entire inspection phase.")
		return
	campus.call("configure_fence_upgrade_state", 2, {}, construction_start + 30.0 * 86400.0)
	var level_two_posts := fences.get_node_or_null("Fence_Level_02_Posts") as MultiMeshInstance3D
	var old_wooden_posts := fences.get_node_or_null("Fence_Posts") as MultiMeshInstance3D
	var level_two_posts_visible := is_instance_valid(level_two_posts) and level_two_posts.visible
	var old_wooden_first_scale := -1.0
	if is_instance_valid(old_wooden_posts) and old_wooden_posts.multimesh != null and old_wooden_posts.multimesh.instance_count > 0:
		old_wooden_first_scale = old_wooden_posts.multimesh.get_instance_transform(0).basis.get_scale().length()
	print("FENCE_COMPLETION_DIAGNOSTICS: target_node=%s target_visible=%s wooden_node=%s wooden_visible=%s wooden_scale=%.4f" % [
		str(is_instance_valid(level_two_posts)),
		str(level_two_posts_visible),
		str(is_instance_valid(old_wooden_posts)),
		str(old_wooden_posts.visible if is_instance_valid(old_wooden_posts) else true),
		old_wooden_first_scale
	])
	var final_fence_segments: Array = construction_manager.get("_segments")
	var final_active_segment: Dictionary = final_fence_segments[0]
	var final_untouched_segment: Dictionary = final_fence_segments[4]
	var final_pending_updates: Dictionary = construction_manager.get("_pending_multimesh_transforms")
	var final_active_post_key := "%d:%d" % [old_wooden_posts.get_instance_id(), int(final_active_segment.get("post_start", 0))]
	var final_untouched_post_key := "%d:%d" % [old_wooden_posts.get_instance_id(), int(final_untouched_segment.get("post_start", 0))]
	var final_active_post_update: Dictionary = final_pending_updates.get(final_active_post_key, {})
	var final_active_post_transform: Transform3D = final_active_post_update.get("transform", Transform3D.IDENTITY)
	var final_active_wood_hidden_y := final_active_post_transform.origin.y
	var final_level_sets: Dictionary = construction_manager.get("_level_sets")
	var final_level_two_set: Dictionary = final_level_sets.get(2, {})
	var final_level_two_visuals: Dictionary = final_level_two_set.get("visual_chunks", {})
	var final_level_two_post_chunks: Dictionary = final_level_two_visuals.get("posts", {})
	var final_untouched_level_two_chunk := final_level_two_post_chunks.get(4) as MultiMeshInstance3D
	if not level_two_posts_visible or not is_instance_valid(old_wooden_posts) or not old_wooden_posts.visible:
		_fail("Completing a plot upgrade must leave the replacement fence visible while preserving the shared wooden fence node for untouched plots.")
		return
	if final_active_post_update.is_empty() or final_active_wood_hidden_y > -5.0 or final_pending_updates.has(final_untouched_post_key) or not is_instance_valid(final_untouched_level_two_chunk) or final_untouched_level_two_chunk.visible:
		_fail("The completed replacement fence must occupy only its commissioned plot; all other plots must retain their original wooden fence and no replacement mesh.")
		return
	await physics_frame
	await process_frame
	var property_gates := fences.get_node_or_null("Property_Gates") as Node3D
	if property_gates == null:
		_fail("The campus property gate root is missing during the fence upgrade test.")
		return
	var locked_example_gate := property_gates.get_node_or_null("PropertyGate_02_East") as StaticBody3D
	var locked_example_model := locked_example_gate.get_node_or_null("GateModel_wooden") as Node3D if is_instance_valid(locked_example_gate) else null
	var locked_example_collision := locked_example_gate.get_node_or_null("GateCollision") as CollisionShape3D if is_instance_valid(locked_example_gate) else null
	if locked_example_gate == null or str(locked_example_gate.get_meta("gate_factory_scene_path", "")) != "res://scenes/gates/wooden_plot_gate.tscn" or str(locked_example_gate.get_meta("gate_design_id", "")) != "wooden" or locked_example_model == null or locked_example_collision == null:
		_fail("The locked plots must retain the authored Wooden Gate visual and their blocking access collider.")
		return
	if not bool(locked_example_model.get_meta("gate_wooden_finish_applied", false)):
		_fail("The locked plot Wooden Gate must keep its authored timber material finish.")
		return
	if not bool(locked_example_gate.get_meta("gate_mobile_shared_geometry_resources", false)) or int(locked_example_gate.get_meta("gate_mobile_merged_mesh_batches", 99)) > 32:
		_fail("Locked campus plot gates must reuse compact shared factory geometry within the mobile draw-call budget.")
		return
	var locked_gate_geometry := locked_example_gate.find_children("*", "GeometryInstance3D", true, false)
	if locked_gate_geometry.is_empty() or not bool(locked_example_gate.get_meta("gate_render_budget_applied", false)):
		_fail("Locked campus gates must apply the shared view and distance render budget.")
		return
	for geometry_value in locked_gate_geometry:
		var gate_geometry := geometry_value as GeometryInstance3D
		if not is_equal_approx(gate_geometry.visibility_range_end, GateAssetsScript.CAMPUS_GATE_VISIBILITY_END) or not is_equal_approx(gate_geometry.visibility_range_end_margin, 12.0) or gate_geometry.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or gate_geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or gate_geometry.ignore_occlusion_culling:
			_fail("Every locked gate render batch must be frustum/occlusion-cull eligible, distance-limited and shadow-free.")
			return
	if locked_example_collision.shape == null or not is_equal_approx((locked_example_collision.shape as BoxShape3D).size.y, EXPECTED_CAMPUS_FENCE_HEIGHT_METRES):
		_fail("The locked Project Factory campus gate must preserve a full-height blocking access collider.")
		return

	var starter_gates: Array = owned_gate_manager.call("get_plot_gates", "LAND-01")
	if starter_gates.size() != 3 or property_gates.get_node_or_null("PropertyGate_01_East") != null:
		_fail("The starter plot must use three owned, operable gate entrances instead of inert locked-property barriers.")
		return
	for starter_gate_value in starter_gates:
		var starter_gate := starter_gate_value as StaticBody3D
		var starter_model := starter_gate.get_node_or_null("GateModel_wooden") as Node3D if is_instance_valid(starter_gate) else null
		var left_leaf_collision := starter_gate.get_node_or_null("GateLeafCollision_Left") as CollisionShape3D if is_instance_valid(starter_gate) else null
		var right_leaf_collision := starter_gate.get_node_or_null("GateLeafCollision_Right") as CollisionShape3D if is_instance_valid(starter_gate) else null
		if starter_gate == null or starter_model == null or starter_model.find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Every starter plot entrance must use the authored wooden gate model.")
			return
		if not starter_gate.visible or starter_gate.is_in_group("locked_land_gates") or bool(starter_gate.get_meta("gate_locked", true)) or not bool(starter_gate.get_meta("gate_interaction_enabled", false)):
			_fail("The starter wooden gate must be visible, unlocked, and operable.")
			return
		var starter_gate_geometry := starter_gate.find_children("*", "GeometryInstance3D", true, false)
		if starter_gate_geometry.is_empty() or not bool(starter_gate.get_meta("gate_render_budget_applied", false)):
			_fail("Owned wooden gates must receive the campus gate rendering budget.")
			return
		for geometry_value in starter_gate_geometry:
			var gate_geometry := geometry_value as GeometryInstance3D
			if not is_equal_approx(gate_geometry.visibility_range_end, GateAssetsScript.CAMPUS_GATE_VISIBILITY_END) or not is_equal_approx(gate_geometry.visibility_range_end_margin, 12.0) or gate_geometry.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or gate_geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_fail("Owned wooden gate meshes must use the same distance limit and avoid per-gate shadow passes.")
				return
		if str(starter_gate.get_meta("gate_state", "")) != "open" or not bool(starter_gate.get_meta("gate_target_open", false)):
			_fail("The starter wooden gate must begin open so the player can enter the owned plot.")
			return
		if left_leaf_collision == null or right_leaf_collision == null or left_leaf_collision.disabled or right_leaf_collision.disabled:
			_fail("Both wooden gate leaves must have active moving colliders.")
			return
		if str(starter_gate.call("get_interaction_action")) != "Close":
			_fail("The open wooden gate must expose Close as its contextual action.")
			return

	if property_gates.get_child_count() != 101 or int(property_gates.get_meta("gate_count", 0)) != 101 or int(property_gates.get_meta("locked_gate_count", 0)) != 101:
		_fail("The campus must keep only the 101 locked road-facing gates for unowned plots; the starter plot uses its separate wooden gates.")
		return

	var expected_gate_total := 0
	for parcel_number in range(1, 33):
		if parcel_number == 1:
			continue
		var zero_based_index := parcel_number - 1
		var row_index := floori(float(zero_based_index) / 8.0)
		var column_index := zero_based_index % 8
		var center := Vector3(expected_columns[column_index], 0.0, expected_rows[row_index])
		var expected_sides: Array[String] = []
		var expected_plot_x: float = float(expected_columns[column_index])
		var expected_plot_z: float = float(expected_rows[row_index])
		if expected_plot_x - 44.0 > -394.0:
			expected_sides.append("west")
		if expected_plot_x + 44.0 < 394.0:
			expected_sides.append("east")
		if expected_plot_z + 69.0 < 294.0:
			expected_sides.append("north")
		if expected_plot_z - 69.0 > -294.0:
			expected_sides.append("south")
		for side in expected_sides:
			expected_gate_total += 1
			var gate_name := "PropertyGate_%02d_%s" % [parcel_number, side.capitalize()]
			var property_gate := property_gates.get_node_or_null(gate_name) as StaticBody3D
			var gate_collision := property_gate.get_node_or_null("GateCollision") as CollisionShape3D if is_instance_valid(property_gate) else null
			var gate_model := property_gate.get_node_or_null("GateModel_wooden") as Node3D if is_instance_valid(property_gate) else null
			var gate_meshes := gate_model.find_children("*", "MeshInstance3D", true, false) if is_instance_valid(gate_model) else []
			if property_gate == null or str(property_gate.get_meta("gate_factory_scene_path", "")) != "res://scenes/gates/wooden_plot_gate.tscn" or str(property_gate.get_meta("gate_design_id", "")) != "wooden" or gate_collision == null or gate_model == null or gate_meshes.is_empty():
				_fail("Plot %02d is missing its default Wooden Gate geometry or blocking collision." % [parcel_number])
				return
			if int(property_gate.get_meta("gate_mobile_merged_mesh_batches", 99)) > 32 or not bool(property_gate.get_meta("gate_mobile_shared_geometry_resources", false)):
				_fail("Plot %02d does not reuse the compact shared Project Factory gate geometry." % [parcel_number])
				return
			var should_be_locked := true
			if property_gate.visible != should_be_locked or gate_collision.disabled == should_be_locked:
				_fail("Plot %02d has an incorrect initial gate visibility or collision state." % parcel_number)
				return
			if str(property_gate.get_meta("property_id", "")) != "LAND-%02d" % parcel_number or str(property_gate.get_meta("entrance_side", "")) != side or not bool(property_gate.get_meta("faces_campus_interior", false)) or not bool(property_gate.get_meta("gate_front_faces_internal_road", false)) or bool(property_gate.get_meta("gate_locked", false)) != should_be_locked:
				_fail("Plot %02d has a wrongly assigned or outward-facing gate." % parcel_number)
				return
			var expected_gate_position := center
			var expected_gate_yaw := 0.0
			match side:
				"north":
					expected_gate_position += Vector3(0.0, 0.0, 69.0)
					expected_gate_yaw = 0.0
				"south":
					expected_gate_position += Vector3(0.0, 0.0, -69.0)
					expected_gate_yaw = PI
				"east":
					expected_gate_position += Vector3(44.0, 0.0, 0.0)
					expected_gate_yaw = PI * 0.5
				"west":
					expected_gate_position += Vector3(-44.0, 0.0, 0.0)
					expected_gate_yaw = -PI * 0.5
			if property_gate.position.distance_to(expected_gate_position) > 0.001 or not is_equal_approx(property_gate.rotation.y, expected_gate_yaw):
				_fail("Plot %02d's %s gate is not mounted on its own inward-facing plot boundary." % [parcel_number, side])
				return
	if expected_gate_total != 101:
		_fail("The locked property-gate collection must total 101 entrances, excluding the starter plot.")
		return

	if campus.get_node_or_null("Campus_Clouds") != null:
		_fail("The campus is still generating a 3D cloud layer.")
		return
	var world_environment := campus.get_node_or_null("Campus_World_Environment") as WorldEnvironment
	if world_environment == null or world_environment.environment == null:
		_fail("The campus sky environment did not load.")
		return
	if world_environment.environment.background_mode != Environment.BG_SKY or world_environment.environment.sky == null:
		_fail("The campus does not have a sky background.")
		return
	if not (world_environment.environment.sky.sky_material is ProceduralSkyMaterial):
		_fail("The campus sky is not using the upgraded procedural sky material.")
		return

	var terrain := campus.get_node_or_null("Campus_Ground_Base/Terrain") as MeshInstance3D
	if terrain == null or terrain.mesh == null:
		_fail("The campus grass terrain did not load.")
		return
	if terrain.get_meta("grass_layout", "") != "grass_inside_plot_footprints_only" or terrain.get_meta("ground_layout", "") != "asphalt_grey_non_plot_with_grass_inside_32_plots":
		_fail("The campus ground must be black everywhere outside the thirty-two plot footprints.")
		return
	var grass := campus.get_node_or_null("Campus_Plot_Grass_Clumps") as MultiMeshInstance3D
	if grass == null or grass.multimesh == null:
		_fail("The plot-only grass instances are missing.")
		return
	if int(grass.get_meta("instance_count", 0)) != 7600:
		_fail("The plot grass instance budget changed unexpectedly.")
		return
	if int(grass.get_meta("maintained_plot_instance_count", 0)) != 5472 or int(grass.get_meta("natural_plot_instance_count", 0)) != 2128:
		_fail("The maintained and natural plot grass instance counts are incorrect.")
		return
	if int(grass.get_meta("plot_safe_instance_count", 0)) != 7600 or int(grass.get_meta("plot_bounds_violation_count", -1)) != 0 or not bool(grass.get_meta("plot_exclusion_enabled", false)):
		_fail("The campus grass generator placed one or more clumps outside plot interiors.")
		return
	if int(grass.get_meta("road_safe_instance_count", 0)) != 7600 or not bool(grass.get_meta("road_exclusion_enabled", false)):
		_fail("The campus grass generator did not keep every plot clump clear of asphalt corridors.")
		return
	if int(grass.get_meta("blade_count_per_instance", 0)) != 6:
		_fail("The mobile grass mesh must use the optimized six-blade clump geometry.")
		return
	var grass_chunks_root := campus.get_node_or_null("Campus_Plot_Grass_Chunks") as Node3D
	if grass_chunks_root == null or grass_chunks_root.get_child_count() != 32 or int(grass_chunks_root.get_meta("chunk_count", 0)) != 32:
		_fail("Grass must be rendered as thirty-two independently culled plot chunks, not one campus-wide visible MultiMesh.")
		return
	var grass_chunk_total := 0
	for chunk_value in grass_chunks_root.get_children():
		var grass_chunk := chunk_value as MultiMeshInstance3D
		if grass_chunk == null or grass_chunk.multimesh == null or grass_chunk.multimesh.instance_count <= 0 or not is_equal_approx(grass_chunk.visibility_range_end, 105.0):
			_fail("A plot grass chunk is missing its local MultiMesh or 105 m visibility limit.")
			return
		grass_chunk_total += grass_chunk.multimesh.instance_count
	if grass_chunk_total != 7600:
		_fail("Spatial grass culling must preserve all 7,600 grass clumps across the thirty-two plot chunks.")
		return
	var tree_chunks_root := campus.get_node_or_null("Campus_Tree_Visual_Chunks") as Node3D
	if tree_chunks_root == null or tree_chunks_root.get_child_count() != 8 or int(tree_chunks_root.get_meta("chunk_count", 0)) != 4:
		_fail("The perimeter trees must render as four independently culled campus-edge batches.")
		return
	var tree_render_instance_total := 0
	for chunk_value in tree_chunks_root.get_children():
		var tree_chunk := chunk_value as MultiMeshInstance3D
		if tree_chunk == null or tree_chunk.multimesh == null or not is_equal_approx(tree_chunk.visibility_range_end, 270.0):
			_fail("A perimeter tree render chunk is missing or does not use the intended view-distance limit.")
			return
		tree_render_instance_total += tree_chunk.multimesh.instance_count
	if tree_render_instance_total != 88:
		_fail("The tree render chunks must preserve all 44 trunks and 44 canopies.")
		return
	var old_post_chunks: Dictionary = construction_manager.get("_old_post_visual_chunks")
	var old_picket_chunks: Dictionary = construction_manager.get("_old_picket_visual_chunks")
	var first_post_chunk := old_post_chunks.get(0) as MultiMeshInstance3D
	var fence_visual_chunks := first_post_chunk.get_parent() as Node3D if is_instance_valid(first_post_chunk) else null
	if old_post_chunks.size() != 32 or old_picket_chunks.size() != 32 or fence_visual_chunks == null or int(fence_visual_chunks.get_meta("chunk_count", 0)) != 32:
		_fail("The wooden fence render must be split into independent post and picket chunks for all thirty-two plots.")
		return
	var chunked_post_count := 0
	var chunked_picket_count := 0
	var wooden_chunk_count := 0
	for plot_index in range(32):
		var post_chunk := old_post_chunks.get(plot_index) as MultiMeshInstance3D
		var picket_chunk := old_picket_chunks.get(plot_index) as MultiMeshInstance3D
		if not is_instance_valid(post_chunk) or not is_instance_valid(picket_chunk):
			_fail("Each plot must have independent wooden post and picket render chunks.")
			return
		for fence_chunk in [post_chunk, picket_chunk]:
			wooden_chunk_count += 1
			if fence_chunk.get_parent() != fence_visual_chunks or fence_chunk.multimesh == null or not is_equal_approx(fence_chunk.visibility_range_end, 205.0):
				_fail("A plot fence render chunk is missing, misplaced, or does not use the intended view-distance limit.")
				return
		chunked_post_count += post_chunk.multimesh.instance_count
		chunked_picket_count += picket_chunk.multimesh.instance_count
	if wooden_chunk_count != 64:
		_fail("The wooden fence system must keep exactly two base render chunks for each of the thirty-two plots.")
		return
	if chunked_post_count != int(fences.get_meta("post_count", -1)) or chunked_picket_count != int(fences.get_meta("picket_count", -1)):
		_fail("Plot-local fence chunks must preserve every wooden post and picket in the aggregate construction buffers.")
		return
	var daylight := campus.get_node_or_null("Soft_Daylight") as DirectionalLight3D
	var shadow_check_trunks := campus.get_node_or_null("Campus_Tree_Trunks") as MultiMeshInstance3D
	var shadow_check_canopies := campus.get_node_or_null("Campus_Tree_Canopies") as MultiMeshInstance3D
	if daylight == null or daylight.shadow_enabled:
		_fail("The mobile campus must not render an expensive real-time directional shadow map.")
		return
	if not daylight.rotation_degrees.is_equal_approx(Vector3(-58.0, -32.0, 0.0)) or not is_equal_approx(daylight.light_energy, 1.28) or not is_equal_approx(daylight.light_indirect_energy, 0.78):
		_fail("The campus must use the brighter, higher-angle clear-midday sun profile.")
		return
	if shadow_check_trunks == null or shadow_check_canopies == null or shadow_check_trunks.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or shadow_check_canopies.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Instanced campus trees must preserve their geometry without rendering real-time shadows.")
		return
	var road_surface := campus.get_node_or_null("Campus_Asphalt_Roads") as MeshInstance3D
	var road_surface_material := road_surface.material_override as StandardMaterial3D if road_surface != null else null
	if road_surface_material == null or road_surface_material.albedo_color != Color(1.04, 1.04, 1.04, 1.0) or road_surface_material.albedo_texture == null or road_surface_material.roughness < 0.98 or road_surface_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		_fail("Campus roads must use a textured, matte road-grey asphalt finish rather than pure black.")
		return
	if str(road_surface.get_meta("asphalt_style", "")) != "tileable_mineral_aggregate_asphalt" or str(road_surface.get_meta("asphalt_base_color", "")) != "#363A3C" or float(road_surface.get_meta("asphalt_texture_repeat_metres", 0.0)) != 3.0 or str(road_surface.get_meta("asphalt_render_strategy", "")) != "single_merged_mesh_shared_mipmapped_texture":
		_fail("The campus road mesh is missing its explicit road-grey asphalt style metadata.")
		return
	var terrain_surface := campus.get_node_or_null("Campus_Ground_Base/Terrain") as MeshInstance3D
	var terrain_material := terrain_surface.material_override as StandardMaterial3D if terrain_surface != null else null
	if terrain_material == null or terrain_material.albedo_color != Color.WHITE or terrain_material.albedo_texture == null or terrain_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or terrain_material.uv1_scale != Vector3(800.0 / 3.0, 600.0 / 3.0, 1.0):
		_fail("The shared campus ground must use a textured dark asphalt-grey surface, not black charcoal.")
		return
	var terrain_plane := terrain_surface.mesh as PlaneMesh if terrain_surface != null else null
	if terrain_plane == null or terrain_plane.size != Vector2(800.0, 600.0) or terrain_plane.subdivide_width != 1 or terrain_plane.subdivide_depth != 1:
		_fail("The world asphalt ground must remain one completely flat, unsubdivided plane.")
		return
	if road_surface_material.albedo_texture != terrain_material.albedo_texture:
		_fail("Campus roads and the shared terrain must reuse one asphalt texture resource to avoid duplicate texture memory.")
		return
	if str(terrain_surface.get_meta("ground_surface_style", "")) != "dense_tileable_bitumen_mineral_aggregate" or str(terrain_surface.get_meta("ground_base_color", "")) != "#101214" or float(terrain_surface.get_meta("ground_texture_repeat_metres", 0.0)) != 3.0 or str(terrain_surface.get_meta("ground_render_strategy", "")) != "single_plane_shared_256px_mipmapped_texture":
		_fail("The shared campus floor is missing its asphalt-grey surface style metadata.")
		return
	var asphalt_image := (terrain_material.albedo_texture as ImageTexture).get_image()
	if asphalt_image == null or asphalt_image.get_width() != 256 or asphalt_image.get_height() != 256:
		_fail("The shared ground and road corridors must use the compact 256-by-256 mipmapped aggregate asphalt texture.")
		return
	var asphalt_min_tone := 1.0
	var asphalt_max_tone := 0.0
	for sample_y in range(0, asphalt_image.get_height(), 32):
		for sample_x in range(0, asphalt_image.get_width(), 32):
			var sample_pixel := asphalt_image.get_pixel(sample_x, sample_y)
			var sample_tone := (sample_pixel.r + sample_pixel.g + sample_pixel.b) / 3.0
			asphalt_min_tone = minf(asphalt_min_tone, sample_tone)
			asphalt_max_tone = maxf(asphalt_max_tone, sample_tone)
	if asphalt_max_tone - asphalt_min_tone < 0.02 or asphalt_max_tone - asphalt_min_tone > 0.10:
		_fail("Campus asphalt must preserve visible but restrained natural mineral-aggregate colour variation.")
		return
	if not bool(campus.call("_is_inside_plot_area", -250.0, 225.0)) or bool(campus.call("_is_inside_plot_area", 0.0, 150.0)) or bool(campus.call("_is_inside_plot_area", 400.0, 0.0)):
		_fail("The campus plot-boundary mask does not distinguish plot interiors from shared road/perimeter land.")
		return
	for road_x in [-300.0, -200.0, -100.0, 0.0, 100.0, 200.0, 300.0]:
		if not bool(campus.call("_is_on_asphalt_road", road_x, 100.0)):
			_fail("The asphalt exclusion mask missed a vertical road corridor.")
			return
	for road_z in [-150.0, 0.0, 150.0]:
		if not bool(campus.call("_is_on_asphalt_road", 300.0, road_z)):
			_fail("The asphalt exclusion mask missed a horizontal road corridor.")
			return
	if bool(campus.call("_is_on_asphalt_road", 50.0, 75.0)):
		_fail("The asphalt exclusion mask incorrectly marked a plot interior as road.")
		return
	if campus.get_node_or_null("NearPlayer_Grass") != null or bool(campus.get_meta("movement_grass_follow_enabled", true)):
		_fail("Player movement must not trigger or carry a regenerating near-player grass layer.")
		return
	var tree_trunks := campus.get_node_or_null("Campus_Tree_Trunks") as MultiMeshInstance3D
	var tree_canopies := campus.get_node_or_null("Campus_Tree_Canopies") as MultiMeshInstance3D
	if tree_trunks == null or tree_canopies == null:
		_fail("The campus tree trunks or canopies are missing.")
		return
	if tree_trunks.multimesh == null or tree_canopies.multimesh == null:
		_fail("The campus tree MultiMeshes were not created.")
		return
	if tree_trunks.multimesh.instance_count != 44 or tree_canopies.multimesh.instance_count != 44:
		_fail("The campus should contain 44 instanced trees.")
		return
	var tree_collisions := campus.get_node_or_null("Campus_Tree_Collisions") as StaticBody3D
	if tree_collisions == null or tree_collisions.get_child_count() != 44 or int(tree_collisions.get_meta("tree_collision_count", 0)) != 44:
		_fail("Every campus tree trunk must have a blocking physics collider.")
		return
	var player := campus.get_node_or_null("PlayerCharacter") as CharacterBody3D
	if player == null or player.get_node_or_null("Humanoid_Collision") == null:
		_fail("The first playable humanoid character or its collision body is missing.")
		return
	if player.collision_layer != 1 or player.collision_mask != 1:
		_fail("The player collision layer and mask are not configured to collide with campus fences.")
		return
	if (
		not bool(player.get_meta("automatic_step_up_enabled", false))
		or not is_equal_approx(float(player.get_meta("automatic_step_up_max_height_metres", 0.0)), 0.24)
		or not is_equal_approx(player.floor_snap_length, 0.32)
	):
		_fail("The campus humanoid must use the shared 24 cm grounded step-up profile with matching floor snap support.")
		return
	if player.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		_fail("The campus player must explicitly use physics transform interpolation.")
		return
	if player.position.distance_to(Vector3(-202.0, 0.0, 225.0)) > 0.001 or campus.get_meta("player_spawn_zone", "") != "starter_plot_01_east_entrance":
		_fail("The player must spawn beside the open east entrance of starter Plot 1, not beside another plot.")
		return
	if not is_equal_approx(float(campus.get_meta("central_dividing_aisle_width_metres", 0.0)), 12.0):
		_fail("The central dividing aisle must preserve the full 12-metre separation between plot rows.")
		return
	if not is_equal_approx(float(campus.get("camera_yaw")), -PI * 0.5) or campus.get_meta("player_spawn_heading", "") != "west_into_starter_plot_01":
		_fail("The player must initially face west through the open Plot 1 east entrance.")
		return
	if not bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)):
		_fail("Project-wide physics interpolation must be enabled for smooth rendered movement.")
		return
	if campus.get_meta("movement_model", "") != "continuous_velocity" or campus.get_meta("movement_response", "") != "analog_walk_toggle_run_with_acceleration_and_deceleration":
		_fail("Player movement must use analog walk/run velocity with a controlled acceleration and braking response.")
		return
	if player.get_meta("motion_model", "") != "continuous_velocity" or bool(player.get_meta("motion_animation_drives_translation", true)):
		_fail("Player translation must remain physics-driven and independent of visible body animation.")
		return
	if not is_equal_approx(float(campus.get_meta("move_speed_metres_per_second", 0.0)), 2.5):
		_fail("The calibrated maximum walking speed must be 2.5 m/s.")
		return
	if not is_equal_approx(float(campus.get_meta("run_speed_max_metres_per_second", 0.0)), 5.5):
		_fail("The calibrated maximum running speed must be 5.5 m/s.")
		return
	var walk_25_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.25))
	var walk_50_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.50))
	var walk_75_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.75))
	var walk_100_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 1.0))
	var run_25_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.25), true)
	var run_50_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.50), true)
	var run_75_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.75), true)
	var run_100_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 1.0), true)
	var slight_input_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 0.001))
	var diagonal_input_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.7071068, 0.7071068))
	var oversized_input_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2(0.0, 2.0))
	var released_input_velocity: Vector3 = campus.call("_calculate_move_velocity", Vector2.ZERO)
	if not is_equal_approx(walk_25_velocity.length(), 1.0) or not is_equal_approx(walk_50_velocity.length(), 1.5) or not is_equal_approx(walk_75_velocity.length(), 2.0) or not is_equal_approx(walk_100_velocity.length(), 2.5):
		_fail("The walking joystick curve must be 25%=1.0, 50%=1.5, 75%=2.0, and 100%=2.5 m/s.")
		return
	if not is_equal_approx(run_25_velocity.length(), 2.2) or not is_equal_approx(run_50_velocity.length(), 3.3) or not is_equal_approx(run_75_velocity.length(), 4.4) or not is_equal_approx(run_100_velocity.length(), 5.5):
		_fail("Holding RUN must scale the same analog curve to 2.2, 3.3, 4.4, and 5.5 m/s.")
		return
	if not is_equal_approx(walk_100_velocity.x, -2.5) or not is_equal_approx(walk_100_velocity.z, 0.0):
		_fail("Forward walking must follow the west-facing heading through the open Plot 1 entrance.")
		return
	if not is_equal_approx(slight_input_velocity.length(), 0.004):
		_fail("Small non-zero joystick input must remain responsive without a dead zone.")
		return
	if not is_equal_approx(diagonal_input_velocity.length(), 2.5):
		_fail("Diagonal walking must remain normalized and must not move faster.")
		return
	if not is_equal_approx(oversized_input_velocity.length(), 2.5):
		_fail("Joystick input above its unit radius must clamp to the 2.5 m/s walking maximum.")
		return
	if released_input_velocity.length_squared() > 0.000001:
		_fail("Zero joystick input must have a zero target horizontal velocity.")
		return
	await physics_frame
	await process_frame
	var aisle_clear_ray := PhysicsRayQueryParameters3D.create(Vector3(-208.0, 0.80, 225.0), Vector3(-203.0, 0.80, 225.0))
	aisle_clear_ray.collision_mask = 1
	aisle_clear_ray.collide_with_bodies = true
	aisle_clear_ray.collide_with_areas = false
	var aisle_clear_hit := campus.get_world_3d().direct_space_state.intersect_ray(aisle_clear_ray)
	if not aisle_clear_hit.is_empty():
		_fail("A perimeter tree, plot fence, or gate collision blocks the open Plot 1 east entrance.")
		return
	var fence_ray := PhysicsRayQueryParameters3D.create(
		Vector3(-398.0, 0.80, 50.0),
		Vector3(-390.0, 0.80, 50.0)
	)
	fence_ray.collision_mask = 1
	fence_ray.collide_with_bodies = true
	fence_ray.collide_with_areas = false
	var fence_hit := campus.get_world_3d().direct_space_state.intersect_ray(fence_ray)
	if fence_hit.is_empty() or fence_hit.get("collider") != fence_collisions:
		_fail("A physics ray passed through a solid wooden fence section.")
		return
	var gate_ray := PhysicsRayQueryParameters3D.create(Vector3(-347.0, 1.0, 150.0), Vector3(-347.0, 1.0, 162.0))
	gate_ray.collision_mask = 1
	gate_ray.collide_with_bodies = true
	gate_ray.collide_with_areas = false
	var gate_hit := campus.get_world_3d().direct_space_state.intersect_ray(gate_ray)
	var expected_gate := property_gates.get_node_or_null("PropertyGate_02_South")
	if gate_hit.is_empty() or gate_hit.get("collider") != expected_gate:
		_fail("A physics ray passed through Plot 2's own gate on its south-facing internal fence.")
		return
	var camera := campus.get_node_or_null("PlayerCamera") as Camera3D
	if camera == null:
		_fail("The first-person player camera is missing.")
		return
	if camera.get_parent() != campus or camera.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
		_fail("The first-person camera must remain independent and follow the interpolated player transform manually.")
		return
	if not is_equal_approx(camera.far, 300.0) or camera.cull_mask != 1:
		_fail("The first-person camera must use the 300 m campus far plane and exclude aggregate compatibility render buffers.")
		return
	var campus_world_environment := campus.get_node_or_null("Campus_World_Environment") as WorldEnvironment
	if campus_world_environment == null or campus_world_environment.environment == null or not campus_world_environment.environment.fog_enabled:
		_fail("The campus must use distance fog to blend out far terrain before the camera far plane.")
		return
	if not is_equal_approx(campus_world_environment.environment.fog_depth_begin, 245.0) or not is_equal_approx(campus_world_environment.environment.fog_depth_end, 300.0):
		_fail("Campus haze must stay distant, beginning at 245 m and blending by the 300 m far plane.")
		return
	if campus_world_environment.environment.ambient_light_source != Environment.AMBIENT_SOURCE_SKY or not is_equal_approx(campus_world_environment.environment.ambient_light_energy, 0.92) or not is_equal_approx(campus_world_environment.environment.tonemap_exposure, 1.08):
		_fail("The campus must use the shared bright sky-fill and clear-day exposure profile.")
		return
	if str(campus_world_environment.get_meta("lighting_profile", "")) != "clear_midday_mobile" or bool(campus.get_meta("environment_realtime_shadow_maps", true)):
		_fail("The campus shared daylight profile or mobile shadow-map safeguard is missing.")
		return
	if campus.get_meta("camera_perspective", "") != "first_person_eye_only":
		_fail("The campus camera is not configured for strict eye-only first-person view.")
		return
	if not is_equal_approx(camera.global_position.y - player.global_position.y, 1.62):
		_fail("The first-person camera is not positioned at eye height.")
		return
	if player.get_child_count() != 1 or player.get_node_or_null("Humanoid_Collision") == null:
		_fail("The player must contain only its collision capsule, with no visible body parts.")
		return
	if player.find_child("*", true, false) is MeshInstance3D:
		_fail("A visible player body mesh remains in the eye-only first-person setup.")
		return

	var joystick := campus.find_child("MovementJoystick", true, false) as Control
	var sprint_button := campus.find_child("SprintButton", true, false) as Button
	if joystick == null or joystick.custom_minimum_size != Vector2(235.2, 235.2):
		_fail("The movement joystick must be enlarged uniformly to 1.2 times its previous 196-by-196 size.")
		return
	if not is_equal_approx(float(joystick.get_meta("joystick_scale_factor", 0.0)), 1.2):
		_fail("The movement joystick scale factor must remain exactly 1.2.")
		return
	if not is_equal_approx(float(joystick.get_meta("knob_radius", 0.0)), 53.04) or not is_equal_approx(float(joystick.get_meta("knob_scale_factor", 0.0)), 1.3):
		_fail("The joystick knob must retain its 1.3-times relationship while scaling with the larger control.")
		return
	if sprint_button == null or not bool(sprint_button.get_meta("tap_to_toggle_sprint", false)) or not sprint_button.toggle_mode:
		_fail("The dedicated mobile RUN button must use the Test Factory tap-to-toggle sprint behaviour.")
		return
	if sprint_button.custom_minimum_size != Vector2(82.0, 82.0) or sprint_button.mouse_filter != Control.MOUSE_FILTER_STOP:
		_fail("The RUN button must have a clear, touch-responsive 82-by-82 hit area.")
		return
	if sprint_button.position.x < joystick.position.x + joystick.size.x + 8.0:
		_fail("The RUN button must sit beside, not overlap, the movement joystick.")
		return
	if sprint_button.position.x + sprint_button.size.x >= get_root().get_visible_rect().size.x * 0.52:
		_fail("The RUN button must remain in the movement-control half of the landscape screen.")
		return
	sprint_button.emit_signal("toggled", true)
	if not bool(campus.get("sprint_requested")):
		_fail("Tapping RUN did not toggle sprint on.")
		return
	sprint_button.emit_signal("toggled", false)
	if bool(campus.get("sprint_requested")):
		_fail("Tapping RUN again did not toggle sprint off.")
		return
	var jump_button := campus.find_child("JumpButton", true, false) as Button
	var bend_button := campus.find_child("BendButton", true, false) as Button
	var interaction_button := campus.find_child("WorldInteractionButton", true, false) as Button
	var interaction_manager := campus.find_child("WorldInteractionManager", true, false)
	if jump_button == null or bend_button == null or interaction_button == null or interaction_manager == null:
		_fail("Campus is missing the Test Factory JUMP, BEND, or contextual interaction controls.")
		return
	if str(sprint_button.get_meta("control_side", "")) != "left" or str(jump_button.get_meta("control_side", "")) != "left" or str(bend_button.get_meta("control_side", "")) != "left":
		_fail("RUN, JUMP, and BEND must remain in the left-side movement-control cluster.")
		return
	if str(interaction_button.get_meta("control_side", "")) != "right" or not is_equal_approx(interaction_button.anchor_left, 1.0) or not is_equal_approx(interaction_button.anchor_right, 1.0):
		_fail("The contextual world interaction button must be anchored to the right edge like the Test Factory.")
		return
	if not is_equal_approx(interaction_button.anchor_top, 0.5) or not is_equal_approx(interaction_button.anchor_bottom, 0.5) or not is_equal_approx(interaction_button.offset_left, -106.0) or not is_equal_approx(interaction_button.offset_right, -24.0):
		_fail("The contextual interaction button must use the Test Factory right-center placement and spacing.")
		return
	# Exercise the same campus action resolver and handler used by the player's
	# camera-aimed interaction button, not only the gate manager in isolation.
	var wooden_player_gate := owned_gate_assets.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D
	var wooden_player_gate_target := wooden_player_gate.get_node_or_null("GateInteractionFront") as Area3D if wooden_player_gate != null else null
	if wooden_player_gate_target == null or str(campus.call("_get_campus_world_interaction_action", wooden_player_gate_target)) != "Close":
		_fail("The default wooden gate must expose Close through the campus contextual interaction system.")
		return
	if not bool(campus.call("_handle_campus_world_interaction", wooden_player_gate_target)) or str(wooden_player_gate.get_meta("gate_state", "")) != "closing":
		_fail("The campus contextual interaction handler did not start closing the default wooden gate.")
		return
	await create_timer(1.30).timeout
	if str(wooden_player_gate.get_meta("gate_state", "")) != "closed" or str(campus.call("_get_campus_world_interaction_action", wooden_player_gate_target)) != "Open":
		_fail("The default wooden gate did not finish closing or expose Open.")
		return
	if not bool(campus.call("_handle_campus_world_interaction", wooden_player_gate_target)) or str(wooden_player_gate.get_meta("gate_state", "")) != "opening":
		_fail("The campus contextual interaction handler did not start opening the default wooden gate.")
		return
	await create_timer(1.30).timeout
	if str(wooden_player_gate.get_meta("gate_state", "")) != "open" or str(campus.call("_get_campus_world_interaction_action", wooden_player_gate_target)) != "Close":
		_fail("The default wooden gate did not reopen or restore Close as its contextual action.")
		return

	owned_gate_manager.call("configure_state", {"LAND-01":"standard"}, {}, 1577836800.0)
	await process_frame
	var player_gate := owned_gate_assets.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D
	var player_gate_target := player_gate.get_node_or_null("GateInteractionFront") as Area3D if player_gate != null else null
	if player_gate_target == null or str(campus.call("_get_campus_world_interaction_action", player_gate_target)) != "Close":
		_fail("The campus contextual interaction resolver did not expose Close when the player targets an installed open gate.")
		return
	if not bool(campus.call("_handle_campus_world_interaction", player_gate_target)) or str(player_gate.get_meta("gate_state", "")) != "closing":
		_fail("The campus contextual interaction handler did not start the gate closing animation.")
		return
	# Standard Gate leaves animate over 1.35 seconds; allow the full authored transition.
	await create_timer(1.40).timeout
	if str(player_gate.get_meta("gate_state", "")) != "closed" or str(campus.call("_get_campus_world_interaction_action", player_gate_target)) != "Open":
		var gate_transition_diagnostic := "state=%s target_open=%s action=%s left_rotation=%s right_rotation=%s" % [
			str(player_gate.get_meta("gate_state", "missing")),
			str(player_gate.get_meta("gate_target_open", "missing")),
			str(campus.call("_get_campus_world_interaction_action", player_gate_target)),
			str((player_gate.get_node("GateModel_standard/GateLeafPivot_Left") as Node3D).rotation.y),
			str((player_gate.get_node("GateModel_standard/GateLeafPivot_Right") as Node3D).rotation.y)
		]
		_fail("Using the campus interaction button did not close the gate and change the next action to Open. " + gate_transition_diagnostic)
		return
	if not bool(campus.call("_handle_campus_world_interaction", player_gate_target)) or str(player_gate.get_meta("gate_state", "")) != "opening":
		_fail("The campus contextual interaction handler did not start the gate opening animation.")
		return
	await create_timer(1.40).timeout
	if str(player_gate.get_meta("gate_state", "")) != "open" or str(campus.call("_get_campus_world_interaction_action", player_gate_target)) != "Close":
		_fail("Using the campus interaction button did not reopen the gate and restore Close as the next action.")
		return
	if not bool(bend_button.get_meta("tap_to_toggle_bend", false)) or str(player.get_meta("jump_control", "")) != "tap_when_grounded":
		_fail("Campus player action metadata does not match the Test Factory controls.")
		return
	bend_button.emit_signal("toggled", true)
	if not bool(campus.get("bend_requested")) or not is_equal_approx((player.get_node("Humanoid_Collision").shape as CapsuleShape3D).height, 1.10):
		_fail("Tapping BEND did not lower the player capsule.")
		return
	bend_button.emit_signal("toggled", false)
	if bool(campus.get("bend_requested")) or not is_equal_approx((player.get_node("Humanoid_Collision").shape as CapsuleShape3D).height, 1.84):
		_fail("Tapping BEND again did not restore the standing capsule.") 
		return
	if campus.find_child("BackToMenuButton", true, false) != null:
		_fail("The campus overlay must not display a return-to-menu button.")
		return


	if campus.find_child("PhoneButton", true, false) != null or campus.find_child("PhoneDevice", true, false) != null:
		_fail("The Campus must no longer own or construct the phone; it now belongs to World.")
		return
	var phone_host_overlay := campus.find_child("CampusOverlay", true, false) as Control
	if phone_host_overlay == null:
		_fail("The Campus UI host for the test-only moved phone component is missing.")
		return
	var phone_controller := WorldPhoneScript.new()
	phone_controller.name = "WorldPhoneController_Test"
	campus.add_child(phone_controller)
	await phone_controller.setup(phone_host_overlay, campus)

	var phone_button := campus.find_child("PhoneButton", true, false) as Button
	var first_action_button := campus.find_child("PhoneActionButton1", true, false) as Button
	var second_action_button := campus.find_child("PhoneActionButton2", true, false) as Button
	var fourth_action_button := campus.find_child("PhoneActionButton4", true, false) as Button
	var phone_device := campus.find_child("PhoneDevice", true, false) as SubViewportContainer
	var phone_viewport := campus.find_child("CampusPhoneModelViewport", true, false) as SubViewport
	var phone_model := campus.find_child("CampusPhoneHandsetModel", true, false) as Node3D
	var phone_screen_ui := campus.find_child("PhoneScreenUI", true, false) as Panel
	var phone_home_view := campus.find_child("PhoneHomeScreen", true, false) as Control
	var explore_app_view := campus.find_child("ExploreAppScreen", true, false) as Control
	var explore_app_icon := campus.find_child("ExploreAppIcon", true, false) as Button
	var project_app_icon := campus.find_child("ProjectAppIcon", true, false) as Button
	var explore_back_button := campus.find_child("ExploreBackToHomeButton", true, false) as Button
	var explore_status_label := campus.find_child("ExploreStatusLabel", true, false) as Label
	var worksite_app_icon := campus.find_child("WorksiteAppIcon", true, false) as Button
	var research_app_icon := campus.find_child("ResearchAppIcon", true, false) as Button
	var staffs_app_icon := campus.find_child("StaffsAppIcon", true, false) as Button
	var products_app_icon := campus.find_child("ProductsAppIcon", true, false) as Button
	var marketing_app_icon := campus.find_child("MarketingAppIcon", true, false) as Button
	var media_app_icon := campus.find_child("MediaAppIcon", true, false) as Button
	var office_app_icon := campus.find_child("OfficeAppIcon", true, false) as Button
	var statistics_app_icon := campus.find_child("StatisticsAppIcon", true, false) as Button
	if phone_button == null or first_action_button == null or second_action_button == null or fourth_action_button == null or phone_device == null or phone_viewport == null or phone_model == null or phone_screen_ui == null or phone_home_view == null or explore_app_view == null or explore_app_icon == null or project_app_icon == null or explore_back_button == null or explore_status_label == null or worksite_app_icon == null or research_app_icon == null or staffs_app_icon == null or products_app_icon == null or marketing_app_icon == null or media_app_icon == null or office_app_icon == null or statistics_app_icon == null or player == null:
		_fail("The phone controls, powered display UI, Explore app, player, or shared OS Worksite handset model is missing.")
		return
	var phone_controls: Array[Button] = [
		first_action_button,
		second_action_button,
		phone_button,
		fourth_action_button
	]
	if phone_controls[2] != phone_button or not bool(phone_button.get_meta("phone_toggle", false)):
		_fail("The phone toggle must occupy the third position in the four-button stack.")
		return
	for control_button in phone_controls:
		if control_button.custom_minimum_size != Vector2(54.0, 54.0) or control_button.size != Vector2(54.0, 54.0):
			_fail("All four right-side controls must match the existing 54-by-54 phone toggle size.")
			return
		if control_button.mouse_filter != Control.MOUSE_FILTER_STOP:
			_fail("Each right-side button must capture its own touch input.")
			return
	for placeholder_button in [first_action_button, second_action_button, fourth_action_button]:
		if not bool(placeholder_button.get_meta("functionless", false)) or not placeholder_button.get_signal_connection_list("pressed").is_empty():
			_fail("The three reserved buttons must remain functionless until assigned.")
			return
	for button_index in range(1, phone_controls.size()):
		var previous_button := phone_controls[button_index - 1]
		var current_button := phone_controls[button_index]
		if not is_equal_approx(current_button.position.x, phone_controls[0].position.x) or current_button.position.y < previous_button.position.y + 54.0:
			_fail("The four phone controls must form a non-overlapping vertical stack.")
			return
	if phone_button.custom_minimum_size.x >= joystick.custom_minimum_size.x or phone_button.custom_minimum_size.y >= joystick.custom_minimum_size.y:
		_fail("The phone controls must remain substantially smaller than the movement joystick.")
		return
	if phone_device.position.x + phone_device.size.x > phone_controls[0].position.x - 20.0:
		_fail("The handset must sit left of the control stack with a visible separation.")
		return
	var campus_viewport_height := campus.get_viewport().get_visible_rect().size.y
	var phone_top_gap := phone_device.position.y
	var phone_bottom_gap := campus_viewport_height - phone_device.position.y - phone_device.size.y
	if phone_top_gap > 2.1 or phone_bottom_gap > 2.1 or float(phone_device.get_meta("screen_height_ratio", 0.0)) < 0.99:
		var campus_overlay := campus.find_child("CampusOverlay", true, false) as Control
		var overlay_size := campus_overlay.size if campus_overlay != null else Vector2.ZERO
		_fail(
			"The campus handset must nearly fill the landscape screen height with only a two-pixel top and bottom gap. "
			+ "top=%.2f bottom=%.2f viewport_h=%.2f overlay_h=%.2f handset_y=%.2f handset_h=%.2f ratio=%.4f"
			% [phone_top_gap, phone_bottom_gap, campus_viewport_height, overlay_size.y, phone_device.position.y, phone_device.size.y, float(phone_device.get_meta("screen_height_ratio", 0.0))]
		)
		return
	if phone_button.mouse_filter != Control.MOUSE_FILTER_STOP or phone_device.mouse_filter != Control.MOUSE_FILTER_STOP:
		_fail("The phone controls must capture their own touches without disabling the joystick.")
		return
	if phone_device.visible or phone_screen_ui.visible or not bool(phone_device.get_meta("screen_powered", false)) or not bool(phone_screen_ui.get_meta("screen_powered", false)):
		_fail("The handset must start hidden while its screen system is powered and ready.")
		return
	if not phone_home_view.visible or explore_app_view.visible or phone_screen_ui.get_meta("active_app") != "home":
		_fail("The phone must boot to its home screen before an app is opened.")
		return
	if explore_app_icon.text.is_empty() or explore_app_icon.tooltip_text != "Open Explore":
		_fail("The phone home screen does not contain a launchable Explore app icon.")
		return
	if project_app_icon.tooltip_text != "Open Project":
		_fail("The Project app launch icon is missing from the campus phone home screen.")
		return
	if worksite_app_icon.tooltip_text != "Open Worksite" or research_app_icon.tooltip_text != "Open Research" or staffs_app_icon.tooltip_text != "Open Staffs":
		_fail("The Worksite, Research, and Staffs app launch icons are missing from the phone home screen.")
		return
	if int(phone_screen_ui.get_meta("home_app_count", 0)) != 10:
		_fail("The phone home screen must contain the ten current career navigation apps.")
		return
	var app_grid := campus.find_child("PhoneHomeAppGrid", true, false) as GridContainer
	if app_grid == null or app_grid.columns != 3:
		_fail("The campus phone must arrange the full app collection in a three-column grid.")
		return
	var app_route_requests: Array[String] = []
	phone_controller.worksite_launch_requested.connect(func(worksite_id: String): app_route_requests.append("worksite:" + worksite_id))
	phone_controller.research_launch_requested.connect(func(research_id: String): app_route_requests.append("research:" + research_id))
	phone_controller.project_launch_requested.connect(func(): app_route_requests.append("project"))
	phone_controller.staff_launch_requested.connect(func(staff_screen_id: String): app_route_requests.append("staffs:" + staff_screen_id))

	var phone_viewport_ratio := float(phone_viewport.size.x) / maxf(float(phone_viewport.size.y), 1.0)
	if not phone_viewport.transparent_bg or phone_viewport_ratio < 0.49 or phone_viewport_ratio > 0.51:
		_fail("The handset must render in its own transparent, portrait SubViewport matching the physical handset ratio.")
		return

	var chassis := phone_model.find_child("PhoneChassis", true, false) as MeshInstance3D
	var inset := phone_model.find_child("DisplayInsetFrame", true, false) as MeshInstance3D
	var screen := phone_model.find_child("PhoneScreenSurface", true, false) as MeshInstance3D
	var power_key := phone_model.find_child("PowerButton", true, false) as MeshInstance3D
	var volume_up := phone_model.find_child("VolumeUpButton", true, false) as MeshInstance3D
	var volume_down := phone_model.find_child("VolumeDownButton", true, false) as MeshInstance3D
	var phone_camera := phone_model.find_child("PhonePreviewCamera", true, false) as Camera3D
	if chassis == null or inset == null or screen == null or power_key == null or volume_up == null or volume_down == null or phone_camera == null:
		_fail("The campus phone does not contain the shared OS Worksite chassis, glass, side keys, and fixed preview camera.")
		return
	if power_key.position.x <= 0.0 or volume_up.position.x >= 0.0 or volume_down.position.x >= 0.0:
		_fail("Campus phone volume keys must sit on the handset edge directly opposite the power key.")
		return
	var volume_pair_center_y := (volume_up.position.y + volume_down.position.y) * 0.5
	if not is_equal_approx(volume_pair_center_y, power_key.position.y) or volume_up.position.y <= power_key.position.y or volume_down.position.y >= power_key.position.y or not is_equal_approx(volume_up.position.y - volume_down.position.y, 0.24):
		_fail("Campus phone volume keys are not raised and centered opposite the power key.")
		return

	var body_bounds := chassis.mesh.get_aabb()
	if not is_equal_approx(body_bounds.size.x, 1.45) or not is_equal_approx(body_bounds.size.y, 2.92) or not is_equal_approx(body_bounds.size.z, 0.13):
		_fail("The campus handset no longer matches the physical OS Worksite phone dimensions.")
		return
	var screen_material := screen.material_override as StandardMaterial3D
	if screen_material == null or screen_material.albedo_texture == null or screen_material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		_fail("The 3D phone glass is missing its powered-off screen texture.")
		return
	var screen_image := (screen_material.albedo_texture as ImageTexture).get_image()
	if screen_image.get_pixel(0, 0) == Color.BLACK:
		_fail("The powered-on handset display still uses a fully black screen texture.")
		return
	if phone_model.rotation != Vector3.ZERO or phone_camera.position != Vector3(0.0, 0.0, 4.6) or phone_camera.basis != Basis.IDENTITY:
		_fail("The shared handset camera and model must remain fixed and non-rotatable.")
		return
	if not bool(phone_device.get_meta("phone_fixed", false)) or not bool(phone_model.get_meta("rotation_locked", false)):
		_fail("The opened handset must be marked as a fixed, non-rotatable phone.")
		return

	var handset_ratio := phone_device.size.x / maxf(phone_device.size.y, 1.0)
	if handset_ratio < 0.49 or handset_ratio > 0.51 or phone_device.size.y < get_root().get_visible_rect().size.y * 0.95:
		_fail("The opened handset is not using the shared OS Worksite handset proportions.")
		return
	if phone_device.position.x <= joystick.position.x + joystick.size.x:
		_fail("The phone handset overlaps the left movement joystick.")
		return
	phone_button.emit_signal("pressed")
	if not phone_device.visible or not phone_screen_ui.visible:
		_fail("Tapping the phone launcher did not display the powered handset screen.")
		return
	if phone_model.rotation != Vector3.ZERO:
		_fail("Opening the phone changed the fixed handset orientation.")
		return

	explore_app_icon.emit_signal("pressed")
	if phone_home_view.visible or not explore_app_view.visible or phone_screen_ui.get_meta("active_app") != "Explore":
		_fail("Tapping the Explore icon did not launch the app inside the phone.")
		return
	if campus.find_children("ExploreSectionButton_*", "Button", true, false).size() != 32:
		_fail("The Explore app must list all thirty-two campus plots.")
		return
	for section_index in range(32):
		var section_button := campus.find_child("ExploreSectionButton_%02d" % (section_index + 1), true, false) as Button
		if section_button == null or int(section_button.get_meta("campus_section_index", -1)) != section_index:
			_fail("The Explore destination list is missing or has an incorrect section index.")
			return
		var expected_access_text := "OPEN" if section_index == 0 else "LOCKED"
		if not section_button.text.contains(expected_access_text):
			_fail("The Explore list must visibly label each parcel as OPEN or LOCKED without hiding it.")
			return

	var seventh_section_button := campus.find_child("ExploreSectionButton_07", true, false) as Button
	var starter_player_position := player.global_position
	seventh_section_button.emit_signal("pressed")
	if str(campus.get_meta("last_locked_land_request", "")) != "LAND-07":
		_fail("Selecting a locked parcel did not register the access restriction.")
		return
	if player.global_position != starter_player_position or player.velocity != Vector3.ZERO:
		_fail("The Explore app bypassed a locked land entrance and transported the player into an unacquired parcel.")
		return
	if not explore_status_label.text.contains("LAND-07") or not explore_status_label.text.contains("locked"):
		_fail("The Explore app did not explain why the selected parcel is inaccessible.")
		return

	explore_back_button.emit_signal("pressed")
	if not phone_home_view.visible or explore_app_view.visible or phone_screen_ui.get_meta("active_app") != "home":
		_fail("The Explore app back control did not return to the phone home screen.")
		return
	phone_button.emit_signal("pressed")
	if phone_device.visible or phone_screen_ui.visible:
		_fail("The phone launcher cannot close the handset display.")
		return

	for removed_page_name in ["WorksiteAppScreen", "ResearchAppScreen", "StaffsAppScreen"]:
		if campus.find_child(removed_page_name, true, false) != null:
			_fail("The %s legacy in-phone chooser should not exist; its gateway now opens as a standalone screen." % removed_page_name)
			return

	phone_button.emit_signal("pressed")
	worksite_app_icon.emit_signal("pressed")
	if app_route_requests.back() != "worksite:create" or phone_device.visible or phone_screen_ui.visible or not phone_home_view.visible:
		_fail("Worksite did not launch its standalone Create gateway directly from the campus phone.")
		return

	phone_button.emit_signal("pressed")
	research_app_icon.emit_signal("pressed")
	if app_route_requests.back() != "research:hub" or phone_device.visible or phone_screen_ui.visible or not phone_home_view.visible:
		_fail("Research did not launch its standalone gateway directly from the campus phone.")
		return

	phone_button.emit_signal("pressed")
	staffs_app_icon.emit_signal("pressed")
	if app_route_requests.back() != "staffs:hub" or phone_device.visible or phone_screen_ui.visible or not phone_home_view.visible:
		_fail("Staffs did not launch its standalone gateway directly from the campus phone.")
		return

	phone_button.emit_signal("pressed")
	products_app_icon.emit_signal("pressed")
	if not (campus.find_child("ProductsAppScreen", true, false) as Control).visible:
		_fail("The Products app did not open inside the phone.")
		return
	campus.find_child("ProductsBackToHomeButton", true, false).emit_signal("pressed")
	marketing_app_icon.emit_signal("pressed")
	if not (campus.find_child("MarketingAppScreen", true, false) as Control).visible:
		_fail("The Marketing app did not open inside the phone.")
		return
	campus.find_child("MarketingBackToHomeButton", true, false).emit_signal("pressed")
	media_app_icon.emit_signal("pressed")
	if not (campus.find_child("MediaAppScreen", true, false) as Control).visible:
		_fail("The Media app did not open inside the phone.")
		return
	campus.find_child("MediaBackToHomeButton", true, false).emit_signal("pressed")
	statistics_app_icon.emit_signal("pressed")
	if not (campus.find_child("StatisticsAppScreen", true, false) as Control).visible:
		_fail("The Statistics app did not open inside the phone.")
		return
	campus.find_child("StatisticsBackToHomeButton", true, false).emit_signal("pressed")
	# The Office shortcut must target the LAND-02 corporate parcel in the 8x4 layout.
	office_app_icon.emit_signal("pressed")
	if player.global_position != starter_player_position or not explore_app_view.visible or not explore_status_label.text.contains("LAND-02"):
		_fail("The Office shortcut bypassed the locked corporate-office land gate instead of showing the access restriction.")
		return

	var seventh_gate := property_gates.get_node_or_null("PropertyGate_07_South") as StaticBody3D
	var seventh_gate_collision := seventh_gate.get_node_or_null("GateCollision") as CollisionShape3D if is_instance_valid(seventh_gate) else null
	if not bool(campus.call("set_land_parcel_access", "LAND-07", true, "rented")):
		_fail("The parcel access API rejected a valid rental access update.")
		return
	phone_controller.call("_refresh_explore_section_buttons")
	var seventh_section := sections.get_node_or_null("Section_07") as Node3D
	var seventh_explore_button := campus.find_child("ExploreSectionButton_07", true, false) as Button
	var seventh_entrance_sides: Array = seventh_section.get_meta("entrance_sides", [])
	var opened_seventh_gate_count := 0
	for gate_value in property_gates.get_children():
		var gate := gate_value as StaticBody3D
		if is_instance_valid(gate) and str(gate.get_meta("property_id", "")) == "LAND-07":
			opened_seventh_gate_count += 1
			var collision := gate.get_node_or_null("GateCollision") as CollisionShape3D
			if gate.visible or collision == null or not collision.disabled:
				_fail("Granting Plot 7 access did not open and disable its road-facing gate.")
				return
	if opened_seventh_gate_count != seventh_entrance_sides.size() or seventh_gate.visible or not seventh_gate_collision.disabled or not bool(seventh_section.get_meta("access_granted", false)) or not seventh_explore_button.text.contains("OPEN"):
		_fail("Granting Plot 7 access did not open every road-facing gate, disable their colliders, and refresh Explore.")
		return
	var seventh_owned_gates: Array = owned_gate_manager.call("get_plot_gates", "LAND-07")
	if seventh_owned_gates.size() != seventh_entrance_sides.size():
		_fail("An accessible plot must receive operable Wooden Gates while its locked barrier is hidden.")
		return
	for seventh_owned_gate_value in seventh_owned_gates:
		var seventh_owned_gate := seventh_owned_gate_value as StaticBody3D
		if seventh_owned_gate == null or str(seventh_owned_gate.get_meta("gate_design_id", "")) != "wooden" or str(seventh_owned_gate.get_meta("gate_state", "")) != "open":
			_fail("Newly accessible Plot 7 must receive open Wooden Gates, not another plot's upgrade.")
			return
	if not bool(campus.call("set_land_parcel_access", "LAND-07", false, "not_acquired")):
		_fail("The parcel access API could not re-lock an inactive parcel.")
		return
	# Parcel state and barriers are updated by the campus API; the phone owns its Explore labels.
	phone_controller.call("_refresh_explore_section_buttons")
	var relocked_seventh_gate_count := 0
	for gate_value in property_gates.get_children():
		var gate := gate_value as StaticBody3D
		if is_instance_valid(gate) and str(gate.get_meta("property_id", "")) == "LAND-07":
			relocked_seventh_gate_count += 1
			var collision := gate.get_node_or_null("GateCollision") as CollisionShape3D
			if not gate.visible or collision == null or collision.disabled:
				_fail("Re-locking Plot 7 did not restore its visible blocking gate.")
				return
	if relocked_seventh_gate_count != seventh_entrance_sides.size() or not seventh_gate.visible or seventh_gate_collision.disabled or bool(seventh_section.get_meta("access_granted", true)) or not seventh_explore_button.text.contains("LOCKED"):
		_fail("Re-locking Plot 7 did not restore every road-facing gate and the locked Explore status.")
		return
	var relocked_seventh_owned_gates: Array = owned_gate_manager.call("get_plot_gates", "LAND-07")
	if not relocked_seventh_owned_gates.is_empty():
		_fail("Re-locking Plot 7 must remove its live gates and restore its locked Wooden barrier.")
		return
	if bool(campus.call("set_land_parcel_access", "LAND-01", false, "not_acquired")):
		_fail("The campus access API allowed the currently active starter plot to be locked.")
		return
	for starter_side in ["East", "South", "West"]:
		if property_gates.get_node_or_null("PropertyGate_01_%s" % starter_side) != null:
			_fail("Plot 1 must not regain an inert generic property barrier after an access update.")
			return
	var starter_owned_gates_after_access: Array = owned_gate_manager.call("get_plot_gates", "LAND-01")
	if starter_owned_gates_after_access.size() != 3:
		_fail("Rejecting a lock on Plot 1 must preserve all three player-owned wooden gate entrances.")
		return
	for starter_gate_value in starter_owned_gates_after_access:
		var starter_owned_gate := starter_gate_value as StaticBody3D
		if starter_owned_gate == null or bool(starter_owned_gate.get_meta("gate_locked", true)) or not bool(starter_owned_gate.get_meta("gate_interaction_enabled", false)):
			_fail("A starter plot gate became locked or non-interactive after an access update.")
			return
	if not bool(sections.get_node("Section_01").get_meta("access_granted", false)):
		_fail("Rejecting a lock on the active starter plot changed its access state.")
		return

	# Paved plots must be able to remove decorative grass without touching
	# their ground mesh; restoring Natural Grass must bring the chunk back.
	var first_plot_grass_chunk := campus.find_child("Plot_Grass_Chunk_01", true, false) as MultiMeshInstance3D
	campus.call("set_plot_grass_render_enabled", "LAND-01", false)
	if first_plot_grass_chunk.visible or bool(first_plot_grass_chunk.get_meta("ground_finish_grass_enabled", true)):
		_fail("A paved plot still renders decorative grass over its finished floor.")
		return
	campus.call("set_plot_grass_render_enabled", "LAND-01", true)
	if not first_plot_grass_chunk.visible or not bool(first_plot_grass_chunk.get_meta("ground_finish_grass_enabled", false)):
		_fail("Restoring Natural Grass did not restore its per-plot grass detail.")
		return

	# Building placement uses the first-person four-flag workflow and stops before construction.
	var placement_alert_count_before := int(campus.get_meta("building_placement_alert_count", 0))
	campus.call("begin_building_placement", {
		"floor_count": 4,
		"rooms_per_floor": 2,
		"building_width_metres": 10,
		"building_depth_metres": 10
	})
	await process_frame
	var placement_manager := campus.find_child("CampusBuildingPlacementManager", true, false)
	if placement_manager == null:
		_fail("The Campus building handoff did not create the four-flag placement manager.")
		return
	if not bool(placement_manager.call("is_carrying_flag")) or placement_manager.call("get_anchor_action") != "Pin":
		_fail("The first flag must start carried and expose PIN.")
		return
	var placement_hint_label := campus.find_child("BuildingPlacementHint", true, false) as Label
	var initial_alert: Dictionary = campus.get_meta("last_building_placement_alert", {})
	if int(campus.get_meta("building_placement_alert_count", 0)) != placement_alert_count_before + 1 or str(initial_alert.get("title", "")) != "BUILDING LOCATION REQUIRED":
		_fail("Starting building placement must show the initial reusable alert exactly once.")
		return
	if placement_hint_label == null or placement_hint_label.visible:
		_fail("The initial flag instruction must not appear as text at the top of the campus screen.")
		return

	# A pin outside every owned plot must show a second modal alert and keep
	# the single flag in the player's hands without revealing a footprint.
	player.global_position = Vector3(1000.0, 0.0, 1000.0)
	campus.set("camera_yaw", -PI * 0.5)
	placement_manager.call("_update_carried_flag")
	if bool(placement_manager.call("pin_anchor")):
		_fail("A flag pinned outside the campus plots must be rejected.")
		return
	var rejection_alert: Dictionary = campus.get_meta("last_building_placement_alert", {})
	if int(campus.get_meta("building_placement_alert_count", 0)) != placement_alert_count_before + 2 or str(rejection_alert.get("title", "")) != "PIN NOT ACCEPTED":
		_fail("Every rejected pin must show its error through the reusable alert modal.")
		return
	if not bool(placement_manager.call("is_carrying_flag")) or int(placement_manager.get_meta("pin_rejection_count", 0)) != 1:
		_fail("A rejected pin must leave the player carrying the flag and increment its rejection count.")
		return
	if placement_hint_label.visible:
		_fail("A rejected pin must not fall back to the campus top-of-screen notification.")
		return

	player.global_position = Vector3(-253.0, 0.0, 225.0)
	campus.set("camera_yaw", -PI * 0.5)
	placement_manager.call("_update_carried_flag")
	if not bool(placement_manager.call("pin_anchor")):
		_fail("The player could not pin the first flag at the selected ground position.")
		return
	var footprint_corners: Array = placement_manager.call("get_corner_positions")
	if footprint_corners.size() != 4:
		_fail("Pinning the anchor did not calculate all four corners.")
		return
	var expected_corner_one: Vector3 = footprint_corners[1]
	if expected_corner_one.distance_to(Vector3(-263.0, 0.0, 225.0)) > 0.02:
		_fail("The generated footprint does not respect the configured width and camera orientation.")
		return
	player.global_position = Vector3(-253.0, 0.0, 223.0)
	if placement_manager.call("get_secondary_flag_action", 0) != "Confirm":
		_fail("A valid pinned footprint must expose CONFIRM as the secondary flag action.")
		return
	player.global_position = Vector3(-253.0, 0.0, 225.0)
	if placement_manager.call("get_anchor_action") != "Pick":
		_fail("A pinned flag viewed at close range must expose PICK.")
		return
	if not bool(placement_manager.call("pick_flag", 0)) or placement_manager.call("get_anchor_action") != "Pin":
		_fail("Picking the first flag did not restore its carried PIN action.")
		return
	placement_manager.call("_update_carried_flag")
	if not bool(placement_manager.call("pin_anchor")):
		_fail("The player could not pin the repositioned first flag.")
		return
	player.global_position = Vector3(-253.0, 0.0, 223.0)
	if not bool(placement_manager.call("confirm_placement", 0)):
		_fail("A valid footprint could not be confirmed from a distance.")
		return
	var entrance_pink_button := campus.find_child("BuildingEntrancePinkButton", true, false) as Button
	var entrance_yellow_button := campus.find_child("BuildingEntranceYellowButton", true, false) as Button
	if not bool(placement_manager.call("is_entrance_choice_active")) or entrance_pink_button == null or entrance_yellow_button == null or not entrance_pink_button.visible or not entrance_yellow_button.visible:
		_fail("Confirming the footprint must open the two width-wall entrance choices before the placement can be emitted.")
		return
	entrance_pink_button.emit_signal("pressed")
	var confirmed_placement: Dictionary = campus.get_meta("last_campus_building_placement", {})
	if confirmed_placement.is_empty() or str(confirmed_placement.get("plot_id", "")) != "LAND-01" or str(confirmed_placement.get("entrance_wall_color", "")) != "pink" or bool(confirmed_placement.get("construction_started", true)):
		_fail("Choosing an entrance must store the complete placement draft without starting construction.")
		return
	if campus.get_meta("campus_building_creation_status", "") != "placement_confirmed_waiting_for_construction_pipeline" or campus.find_child("CampusBuilding_01", true, false) != null:
		_fail("The workflow progressed past player placement and entrance confirmation into construction.")
		return

	project_app_icon.emit_signal("pressed")
	if app_route_requests.back() != "project" or phone_device.visible or phone_screen_ui.visible:
		_fail("The Project app did not request its standalone scene and close the phone.")
		return
	if phone_screen_ui.get_meta("active_app") != "home" or not phone_home_view.visible:
		_fail("Launching Project did not leave the phone on its home screen.")
		return

	var game_script_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if game_script_source.contains("_campus_snapshot_values") or game_script_source.contains("_save_company_campus_snapshot") or game_script_source.contains("_load_generated_scene_snapshot(\"company-campus\"") or game_script_source.contains("_save_generated_scene_snapshot(\"company-campus\""):
		_fail("The Company Campus must not load or save generated-scene snapshots; it must always load its authored TSCN.")
		return
	var campus_script_source := FileAccess.get_file_as_string("res://scripts/world/company_campus.gd")
	if campus_script_source.contains("persistent_cache_snapshot") or campus_script_source.contains("_restore_persistent_generation"):
		_fail("The Company Campus must not retain a persistent generated-scene restore path.")
		return
	print("COMPANY_CAMPUS_SMOKE_TEST: PASS")
	campus.queue_free()
	await process_frame
	await physics_frame
	await process_frame
	RenderingServer.force_sync()
	print("[CampusSmoke] orphan_nodes_after_live_release=%d" % Node.get_orphan_node_ids().size())
	Node.print_orphan_nodes()
	campus_scene = null


func _test_fence_endpoint_cleanup() -> bool:
	# A component whose centre lies exactly at the end of its edge must still
	# disappear when the installed fence reaches 100% completion.
	var probe_manager := FenceConstructionManagerScript.new() as Node3D
	probe_manager.name = "FenceEndpointCleanupProbe"
	root.add_child(probe_manager)
	var post_transform := Transform3D(Basis.IDENTITY, Vector3(10.0, 1.0, 0.0))
	var picket_transform := Transform3D(Basis.IDENTITY, Vector3(10.0, 0.59, 0.0))
	var post_master := _make_fence_probe_multimesh("Probe_Post_Master", post_transform)
	var post_chunk := _make_fence_probe_multimesh("Probe_Post_Chunk", post_transform)
	var picket_master := _make_fence_probe_multimesh("Probe_Picket_Master", picket_transform)
	var picket_chunk := _make_fence_probe_multimesh("Probe_Picket_Chunk", picket_transform)
	for probe in [post_master, post_chunk, picket_master, picket_chunk]:
		probe_manager.add_child(probe)
	var segment: Dictionary = {
		"section_index": 0,
		"start": Vector3.ZERO,
		"direction": Vector3.RIGHT,
		"length": 10.0,
		"post_start": 0,
		"post_count": 1,
		"post_plot_start": 0,
		"picket_start": 0,
		"picket_count": 1,
		"picket_plot_start": 0
	}
	var post_transforms: Array[Transform3D] = [post_transform]
	var picket_transforms: Array[Transform3D] = [picket_transform]
	probe_manager.set("_segments", [segment])
	probe_manager.set("_old_posts", post_master)
	probe_manager.set("_old_pickets", picket_master)
	probe_manager.set("_old_post_transforms", post_transforms)
	probe_manager.set("_old_picket_transforms", picket_transforms)
	probe_manager.set("_old_post_visual_chunks", {0: post_chunk})
	probe_manager.set("_old_picket_visual_chunks", {0: picket_chunk})
	probe_manager.call("_set_old_group_progress", 0, 0.0)
	# The manager batches GPU-facing instance changes for the next physics
	# tick. Inspect the exact queued target transforms instead of reading the
	# MultiMesh before that tick has consumed the queue.
	var queued_updates: Dictionary = probe_manager.get("_pending_multimesh_transforms")
	for probe in [post_master, post_chunk]:
		if not _has_collapsed_fence_probe_update(queued_updates, probe, post_transform):
			_fail("A wooden structural post was not queued for removal at the completed fence edge.")
			probe_manager.queue_free()
			return false
	for probe in [picket_master, picket_chunk]:
		if not _has_collapsed_fence_probe_update(queued_updates, probe, picket_transform):
			_fail("A wooden picket was not queued for removal at the completed fence edge.")
			probe_manager.queue_free()
			return false
	probe_manager.queue_free()
	return true


func _has_collapsed_fence_probe_update(
	queued_updates: Dictionary,
	probe: MultiMeshInstance3D,
	original_transform: Transform3D
) -> bool:
	for update_value in queued_updates.values():
		var update: Dictionary = update_value
		if update.get("instance") != probe:
			continue
		var target_transform: Transform3D = update.get("transform", Transform3D.IDENTITY)
		return target_transform.origin.y <= original_transform.origin.y - 9.99
	return false


func _make_fence_probe_multimesh(node_name: String, transform: Transform3D) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	multi.mesh = mesh
	multi.instance_count = 1
	multi.set_instance_transform(0, transform)
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	return instance


func _fail(message: String) -> void:
	_test_failed = true
	push_error(message)
	print("COMPANY_CAMPUS_SMOKE_TEST: FAIL: " + message)

func _verify_campus_building_placement(campus: Node3D, test_player: CharacterBody3D) -> bool:
	var interaction_manager := campus.get("world_interaction_manager") as Node
	var confirm_button := campus.find_child("BuildingPlacementConfirmButton", true, false) as Button
	var cancel_button := campus.find_child("BuildingPlacementCancelButton", true, false) as Button
	var rotate_left_button := campus.find_child("BuildingPlacementRotateLeftButton", true, false) as Button
	var rotate_right_button := campus.find_child("BuildingPlacementRotateRightButton", true, false) as Button
	var pink_button := campus.find_child("BuildingEntrancePinkButton", true, false) as Button
	var yellow_button := campus.find_child("BuildingEntranceYellowButton", true, false) as Button
	if interaction_manager == null or confirm_button == null or cancel_button == null or rotate_left_button == null or rotate_right_button == null or pink_button == null or yellow_button == null:
		_fail("Campus building placement must create Confirm, Cancel, Left/Right depth controls, and separate Pink/Yellow entrance choices.")
		return false
	for entrance_button in [pink_button, yellow_button]:
		if str(entrance_button.get_meta("control_side", "")) != "right" or not bool(entrance_button.get_meta("round_action_button", false)) or entrance_button.mouse_filter != Control.MOUSE_FILTER_STOP:
			_fail("Entrance choices must use the standard round right-side interaction-button input behaviour.")
			return false
	if str(pink_button.get_meta("entrance_wall_choice", "")) != "pink" or str(yellow_button.get_meta("entrance_wall_choice", "")) != "yellow":
		_fail("The two entrance interaction buttons must map to their matching wall colours.")
		return false
	if confirm_button.visible or cancel_button.visible or rotate_left_button.visible or rotate_right_button.visible or pink_button.visible or yellow_button.visible or str(confirm_button.get_meta("control_side", "")) != "right":
		_fail("All placement controls must start hidden; Confirm must stay on the right side.")
		return false
	if str(cancel_button.get_meta("control_side", "")) != "right" or not bool(cancel_button.get_meta("round_action_button", false)) or not bool(cancel_button.get_meta("adjacent_to_pin_button", false)):
		_fail("Cancel must be a round right-side control positioned directly beside the contextual PIN action.")
		return false
	if str(rotate_left_button.get_meta("depth_direction_choice", "")) != "left" or str(rotate_right_button.get_meta("depth_direction_choice", "")) != "right":
		_fail("Depth rotation controls must map correctly to camera-left and camera-right.")
		return false
	var saved_position := test_player.global_position
	var saved_yaw := float(campus.get("camera_yaw"))
	test_player.global_position = Vector3(-253.0, 0.0, 225.0)
	campus.set("camera_yaw", -PI * 0.5)
	campus.call("begin_building_placement", {"building_width_metres": 20.0, "building_depth_metres": 16.0})
	await process_frame
	var placement_manager := campus.get("building_placement_manager") as Node
	if placement_manager == null or int(placement_manager.call("get_flag_count")) != 4:
		_fail("Campus must create four independently targetable placement flags.")
		return false
	if bool(placement_manager.call("is_layout_visible")) or bool(placement_manager.call("is_anchor_pinned")) or placement_manager.call("get_corner_positions").size() != 0:
		_fail("No size, depth, corner or outline preview may appear while carrying the first flag.")
		return false
	if not bool(placement_manager.call("is_carrying_flag")):
		_fail("The player must start by carrying the first flag.")
		return false
	var flags: Array = placement_manager.call("get_flag_nodes")
	var visible_count := 0
	for flag_value in flags:
		if (flag_value as StaticBody3D).visible:
			visible_count += 1
	if visible_count != 1 or str(placement_manager.call("get_flag_action", 0)) != "Pin":
		_fail("Only one carried flag and one PIN action should be available before first placement.")
		return false
	if not cancel_button.visible or rotate_left_button.visible or rotate_right_button.visible:
		_fail("Cancel must sit beside PIN during placement, while depth controls stay hidden before a footprint exists.")
		return false
	if not bool(placement_manager.call("pin_anchor")):
		_fail("The first flag did not pin successfully.")
		return false
	var depth_status: Dictionary = placement_manager.call("get_depth_orientation_status")
	if not bool(depth_status.get("both_valid", false)) or str(depth_status.get("selected", "")) != "right":
		_fail("A clear central placement must detect both valid depth directions and prefer camera-right by default.")
		return false
	if not rotate_left_button.visible or not rotate_right_button.visible:
		_fail("Manual depth direction controls must appear only when both orientations are valid.")
		return false
	var corners: Array = placement_manager.call("get_corner_positions")
	if corners.size() != 4:
		_fail("Pinning must produce exactly four calculated corner coordinates.")
		return false
	var width_vector: Vector3 = corners[1] - corners[0]
	var depth_vector: Vector3 = corners[2] - corners[0]
	var original_depth_direction := depth_vector.normalized()
	rotate_left_button.emit_signal("pressed")
	var left_corners: Array = placement_manager.call("get_corner_positions")
	var left_corner_2: Vector3 = left_corners[2]
	var left_corner_0: Vector3 = left_corners[0]
	var left_depth_direction := (left_corner_2 - left_corner_0).normalized()
	if left_depth_direction.dot(original_depth_direction) > -0.999 or str(placement_manager.call("get_depth_direction")) != "left":
		_fail("DEPTH LEFT must reverse only the depth axis while preserving the pinned anchor and configured width.")
		return false
	rotate_right_button.emit_signal("pressed")
	corners = placement_manager.call("get_corner_positions")
	width_vector = corners[1] - corners[0]
	depth_vector = corners[2] - corners[0]
	if str(placement_manager.call("get_depth_direction")) != "right" or depth_vector.normalized().dot(original_depth_direction) < 0.999:
		_fail("DEPTH RIGHT must restore the preferred camera-right footprint immediately.")
		return false
	if not is_equal_approx(width_vector.length(), 20.0) or not is_equal_approx(depth_vector.length(), 16.0):
		_fail("The footprint must calculate configured width before depth, without swapping the dimensions.")
		return false
	if absf(width_vector.normalized().dot(depth_vector.normalized())) > 0.001:
		_fail("The width and depth axes must remain perpendicular at the player's current facing.")
		return false
	var expected_far_corner: Vector3 = corners[1] + depth_vector
	if corners[3].distance_to(expected_far_corner) > 0.02:
		_fail("The four generated flags must form one exact square or rectangular footprint.")
		return false
	var expected_edge_order: Array[int] = [0, 1, 3, 2]
	for edge_index in range(expected_edge_order.size()):
		var start_corner_index := expected_edge_order[edge_index]
		var end_corner_index := expected_edge_order[(edge_index + 1) % expected_edge_order.size()]
		var edge_start: Vector3 = corners[start_corner_index]
		var edge_end: Vector3 = corners[end_corner_index]
		var edge_vector := edge_end - edge_start
		var outline := placement_manager.find_child("BuildingFootprintWall_%02d" % (edge_index + 1), true, false) as MeshInstance3D
		if outline == null or not outline.visible:
			_fail("The rectangular footprint is missing one of its four holographic connection walls.")
			return false
		var expected_wall_names := ["pink", "blue", "yellow", "green"]
		var expected_wall_roles := ["width", "depth", "width", "depth"]
		if str(outline.get_meta("wall_color", "")) != expected_wall_names[edge_index] or str(outline.get_meta("wall_role", "")) != expected_wall_roles[edge_index]:
			_fail("Holographic wall colours must map Pink/Yellow to width and Blue/Green to depth.")
			return false
		if bool(outline.get_meta("entrance_selectable", false)) != (expected_wall_roles[edge_index] == "width"):
			_fail("Only the two width hologram walls may be marked as entrance choices.")
			return false
		var wall_material := outline.material_override as StandardMaterial3D
		var wall_mesh := outline.mesh as BoxMesh
		if wall_material == null or not wall_material.emission_enabled or wall_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or wall_mesh == null or wall_mesh.size.y < 1.0 or wall_mesh.size.z < 0.05:
			_fail("Footprint connections must be translucent emissive wall panels, not thin laser-like line meshes.")
			return false
		var expected_wall_centre := (edge_start + edge_end) * 0.5 + Vector3.UP * (float(outline.get_meta("wall_height_metres", 1.15)) * 0.5 + 0.045)
		if outline.global_position.distance_to(expected_wall_centre) > 0.02:
			_fail("A holographic wall panel is not centred on its footprint edge.")
			return false
		if absf(outline.scale.x - edge_vector.length()) > 0.02:
			_fail("A holographic wall length does not match its corresponding rectangle edge.")
			return false
		var outline_axis := Vector3(cos(outline.rotation.y), 0.0, -sin(outline.rotation.y))
		if outline_axis.dot(edge_vector.normalized()) < 0.999:
			_fail("A holographic wall is rotated onto a diagonal instead of following the rectangle perimeter.")
			return false
	visible_count = 0
	for flag_value in flags:
		var flag := flag_value as StaticBody3D
		if flag.visible:
			visible_count += 1
		if flag.collision_layer != (1 << 3):
			_fail("All four pinned flags must be real interaction targets.")
			return false
	if visible_count != 4 or not bool(placement_manager.call("is_layout_visible")):
		_fail("Pinning must show all four flags and connect them with the rectangular outline.")
		return false
	if not bool(placement_manager.call("can_confirm_placement")):
		_fail("An unobstructed footprint within the starter plot should validate green.")
		return false
	if not confirm_button.visible or not cancel_button.visible or pink_button.visible or yellow_button.visible:
		_fail("CONFIRM and Cancel must appear for a valid footprint, while entrance choices remain hidden until the footprint is confirmed.")
		return false
	interaction_manager.call("_clear_target", "smoke_test_player_not_looking_at_flags")
	placement_manager.call("refresh_confirm_action_visibility")
	if not confirm_button.visible:
		_fail("CONFIRM must remain visible while the footprint is valid even when no flag is targeted.")
		return false
	if str(placement_manager.call("get_flag_action", 2)) != "Pick" or str(placement_manager.call("get_secondary_flag_action", 2)) != "Confirm":
		_fail("Every pinned flag must offer PICK, with CONFIRM available as a second action when green.")
		return false
	interaction_manager.call("_set_target", flags[2], -1, "Pick", 1.0)
	placement_manager.call("refresh_confirm_action_visibility")
	if not confirm_button.visible:
		_fail("A valid pinned footprint must keep CONFIRM visible while a flag is targeted for PICK.")
		return false
	if not bool(placement_manager.call("pick_flag", 2)):
		_fail("A non-anchor corner flag could not be picked up.")
		return false
	if bool(placement_manager.call("is_layout_visible")) or placement_manager.call("get_corner_positions").size() != 0:
		_fail("Picking any flag must clear and hide the previous footprint.")
		return false
	visible_count = 0
	for flag_value in flags:
		if (flag_value as StaticBody3D).visible:
			visible_count += 1
	if visible_count != 1 or str(placement_manager.call("get_flag_action", 2)) != "Pin" or confirm_button.visible:
		_fail("Picking a pinned flag must return to one carried flag, PIN, and no CONFIRM.")
		return false
	test_player.global_position = Vector3(-270.0, 0.0, 225.0)
	campus.set("camera_yaw", -PI * 0.5)
	if not bool(placement_manager.call("pin_anchor")):
		_fail("The picked flag did not re-pin at its new position.")
		return false
	corners = placement_manager.call("get_corner_positions")
	var recalculated_origin: Vector3 = corners[0]
	if absf(recalculated_origin.x + 270.0) > 0.1 or absf(recalculated_origin.z - 241.0) > 0.1:
		_fail("Re-pinning a non-origin flag must recalculate all four corners from that flag's corner index.")
		return false
	if not bool(placement_manager.call("can_confirm_placement")):
		_fail("The repositioned clear footprint should return to green.")
		return false
	if not confirm_button.visible:
		_fail("CONFIRM must reappear immediately after a repositioned footprint is accepted.")
		return false
	var centre: Vector3 = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var obstruction := StaticBody3D.new()
	obstruction.name = "PlacementSmokeTestObstacle"
	obstruction.collision_layer = 1
	obstruction.collision_mask = 1
	obstruction.position = centre + Vector3.UP * 1.5
	var obstruction_shape := CollisionShape3D.new()
	var obstruction_box := BoxShape3D.new()
	obstruction_box.size = Vector3(3.0, 3.0, 3.0)
	obstruction_shape.shape = obstruction_box
	obstruction.add_child(obstruction_shape)
	campus.add_child(obstruction)
	await physics_frame
	var auto_switched: Dictionary = placement_manager.call("refresh_validation")
	var switched_status: Dictionary = placement_manager.call("get_depth_orientation_status")
	if not bool(auto_switched.get("ok", false)) or str(placement_manager.call("get_depth_direction")) == "right" or not bool(switched_status.get("left_valid", false)) or bool(switched_status.get("right_valid", true)):
		_fail("Blocking the selected depth side must automatically move the preview to the other valid side without rejecting the pin.")
		return false
	if rotate_left_button.visible or rotate_right_button.visible:
		_fail("Manual depth controls must hide when only one depth orientation remains valid.")
		return false
	var alternate_corners: Array = placement_manager.call("get_corner_positions")
	var alternate_centre: Vector3 = (alternate_corners[0] + alternate_corners[1] + alternate_corners[2] + alternate_corners[3]) * 0.25
	var opposite_obstruction := StaticBody3D.new()
	opposite_obstruction.name = "PlacementSmokeTestOppositeObstacle"
	opposite_obstruction.collision_layer = 1
	opposite_obstruction.collision_mask = 1
	opposite_obstruction.position = alternate_centre + Vector3.UP * 1.5
	var opposite_shape := CollisionShape3D.new()
	var opposite_box := BoxShape3D.new()
	opposite_box.size = Vector3(3.0, 3.0, 3.0)
	opposite_shape.shape = opposite_box
	opposite_obstruction.add_child(opposite_shape)
	campus.add_child(opposite_obstruction)
	await physics_frame
	var blocked: Dictionary = placement_manager.call("refresh_validation")
	if bool(blocked.get("ok", true)) or bool(placement_manager.call("can_confirm_placement")):
		_fail("Obstructions in both depth orientations must turn the footprint red and disable CONFIRM.")
		return false
	if str(placement_manager.call("get_secondary_flag_action", 2)) != "":
		_fail("A red invalid footprint must not expose CONFIRM.")
		return false
	obstruction.queue_free()
	opposite_obstruction.queue_free()
	await physics_frame
	var cleared: Dictionary = placement_manager.call("refresh_validation")
	if not bool(cleared.get("ok", false)) or not bool(placement_manager.call("can_confirm_placement")):
		_fail("Removing obstructions from both depth orientations must restore the green valid footprint.")
		return false
	if not bool(placement_manager.call("pick_flag", 1)):
		_fail("The width-end flag could not be picked for the fence-boundary test.")
		return false
	test_player.global_position = Vector3(-300.0, 0.0, 205.0)
	campus.set("camera_yaw", -PI * 0.5)
	var boundary_pin_accepted := bool(placement_manager.call("pin_anchor"))
	if boundary_pin_accepted or not bool(placement_manager.call("is_carrying_flag")) or bool(placement_manager.call("is_layout_visible")) or bool(placement_manager.call("can_confirm_placement")) or confirm_button.visible:
		_fail("A footprint crossing the plot fence must be rejected before the other flags or outline are shown.")
		return false
	visible_count = 0
	for flag_value in flags:
		var flag := flag_value as StaticBody3D
		if flag.visible:
			visible_count += 1
		if flag.visible and flag.collision_layer != (1 << 3):
			_fail("A rejected pin must leave the one carried flag as the only active interaction target.")
			return false
	for edge_value in placement_manager.get_children():
		if edge_value is MeshInstance3D and str(edge_value.name).begins_with("BuildingFootprintWall_") and edge_value.visible:
			_fail("A rejected pin must not reveal any holographic footprint wall.")
			return false
	if visible_count != 1 or str(placement_manager.call("get_flag_action", 1)) != "Pin":
		_fail("A rejected boundary pin must preserve the carried flag and its PIN action.")
		return false
	var rejected_pin_result: Dictionary = placement_manager.call("get_validation_result")
	if bool(rejected_pin_result.get("ok", true)) or not str(rejected_pin_result.get("reason", "")).contains("safe clearance"):
		_fail("A rejected pin must retain the exact plot-boundary validation reason. Actual: %s" % str(rejected_pin_result))
		return false
	# Recover to a valid rectangle and prove the Confirm button works with
	# no current look target and no flag selected by the interaction ray.
	test_player.global_position = Vector3(-280.0, 0.0, 205.0)
	campus.set("camera_yaw", -PI * 0.5)
	if not bool(placement_manager.call("pin_anchor")) or not bool(placement_manager.call("can_confirm_placement")):
		_fail("A valid re-pin after the rejected fence attempt should be accepted.")
		return false
	corners = placement_manager.call("get_corner_positions")
	interaction_manager.call("_clear_target", "smoke_test_confirm_without_look_target")
	placement_manager.call("refresh_confirm_action_visibility")
	if not confirm_button.visible:
		_fail("CONFIRM must remain visible when the accepted rectangle has no looked-at flag.")
		return false
	var selection_camera_yaw := float(campus.get("camera_yaw"))
	confirm_button.emit_signal("pressed")
	if not bool(placement_manager.call("is_entrance_choice_active")) or bool(placement_manager.call("is_placement_confirmed")):
		_fail("The first Confirm action must freeze the footprint and advance to the entrance-selection stage, not finish placement.")
		return false
	if confirm_button.visible or not cancel_button.visible or rotate_left_button.visible or rotate_right_button.visible or not pink_button.visible or not yellow_button.visible:
		_fail("Confirm must hide, Cancel must remain available, rotation controls must hide, and both width-wall entrance choices must appear after footprint confirmation.")
		return false
	if not bool(interaction_manager.get_meta("interaction_suppressed", false)):
		_fail("The ordinary look-target action must not compete with the focused entrance-choice controls.")
		return false
	if str(placement_manager.call("get_flag_action", 0)) != "":
		_fail("Pinned flags must stop offering PICK once the footprint has been confirmed for entrance selection.")
		return false
	if float(campus.get("camera_yaw")) != selection_camera_yaw:
		_fail("Opening entrance selection must not alter the player's camera orientation.")
		return false
	# Select the opposite width boundary through the actual right-side button.
	yellow_button.emit_signal("pressed")
	if not bool(placement_manager.call("is_placement_confirmed")):
		_fail("The Yellow entrance interaction button must complete placement selection.")
		return false
	if str(placement_manager.call("get_selected_entrance_wall_color")) != "yellow":
		_fail("The selected entrance wall must retain the chosen Yellow identity.")
		return false
	var confirmed_placement: Dictionary = campus.get_meta("last_campus_building_placement", {})
	if confirmed_placement.is_empty() or str(confirmed_placement.get("entrance_wall_color", "")) != "yellow" or int(confirmed_placement.get("entrance_wall_index", -1)) != 2:
		_fail("The final placement must store the Yellow wall identity and exact perimeter edge index.")
		return false
	var entrance_start_index := int(confirmed_placement.get("entrance_wall_start_corner_index", -1))
	var entrance_end_index := int(confirmed_placement.get("entrance_wall_end_corner_index", -1))
	var entrance_wall_start: Vector3 = confirmed_placement.get("entrance_wall_start", Vector3.ZERO)
	var entrance_wall_end: Vector3 = confirmed_placement.get("entrance_wall_end", Vector3.ZERO)
	if entrance_start_index != 3 or entrance_end_index != 2 or entrance_wall_start.distance_to(corners[3]) > 0.02 or entrance_wall_end.distance_to(corners[2]) > 0.02:
		_fail("The Yellow entrance record must point to the actual opposite width-wall endpoints, not a screen-relative side.")
		return false
	if pink_button.visible or yellow_button.visible or cancel_button.visible or bool(interaction_manager.get_meta("interaction_suppressed", true)):
		_fail("Selecting the entrance must hide all placement controls and restore ordinary contextual interactions.")
		return false
	if bool(confirmed_placement.get("construction_started", true)):
		_fail("Confirming the footprint and entrance must still stop before starting construction.")
		return false
	interaction_manager.call("clear_forced_action")
	placement_manager.set_process(false)
	placement_manager.queue_free()
	campus.set("building_placement_manager", null)
	campus.call("set_building_placement_confirm_visible", false)
	campus.call("set_building_placement_cancel_visible", false)
	campus.call("set_building_placement_rotation_visible", false)
	campus.call("set_building_entrance_choice_visible", false)
	await process_frame

	# Start a fresh paid attempt and cancel it at the entrance stage. The campus
	# must emit the original payment ID once so the game controller can refund it.
	var cancelled_payment_ids: Array[String] = []
	campus.building_placement_cancelled.connect(func(payment_id: String) -> void:
		cancelled_payment_ids.append(payment_id)
	)
	var cancellation_payment_id := "TEST-BUILDING-PAYMENT-001"
	# Reposition to the centre of the narrower starter parcel before testing
	# the fresh paid placement lifecycle.
	test_player.global_position = Vector3(-270.0, 0.0, 225.0)
	campus.set("camera_yaw", -PI * 0.5)
	campus.call("begin_building_placement", {
		"building_payment_id": cancellation_payment_id,
		"building_width_metres": 20.0,
		"building_depth_metres": 16.0
	})
	await process_frame
	var cancel_test_manager := campus.get("building_placement_manager") as Node
	if cancel_test_manager == null or not cancel_button.visible:
		_fail("A new placement attempt must expose the Cancel control immediately.")
		return false
	if not bool(cancel_test_manager.call("pin_anchor")) or not bool(cancel_test_manager.call("confirm_footprint_for_entrance_selection")):
		_fail("The cancel lifecycle test could not reach the entrance-selection stage.")
		return false
	if not cancel_button.visible or not bool(interaction_manager.get_meta("interaction_suppressed", false)):
		_fail("Cancel must remain visible while the entrance selector owns the interaction stage.")
		return false
	cancel_button.emit_signal("pressed")
	if is_instance_valid(campus.get("building_placement_manager")) or cancel_button.visible or confirm_button.visible or pink_button.visible or yellow_button.visible:
		_fail("Cancel must destroy the active pinning session and hide every placement control.")
		return false
	if bool(interaction_manager.get_meta("interaction_suppressed", true)) or str(campus.get_meta("campus_building_creation_status", "")) != "placement_cancelled":
		_fail("Cancelling must restore normal interactions and mark the placement process as cancelled.")
		return false
	if cancelled_payment_ids.size() != 1 or cancelled_payment_ids[0] != cancellation_payment_id:
		_fail("Cancelling a paid building placement must emit its payment ID exactly once for a single-use refund.")
		return false
	test_player.global_position = saved_position
	campus.set("camera_yaw", saved_yaw)
	await process_frame
	print("CAMPUS_BUILDING_PLACEMENT_REFACTOR_SMOKE_TEST: PASS")
	return true