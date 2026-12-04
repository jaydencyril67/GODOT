extends SceneTree

const TestFactoryScene = preload("res://scenes/test_factory.tscn")


func _initialize() -> void:
	call_deferred("_run_test_factory_test")


func _run_test_factory_test() -> void:
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("Test Factory scene failed to instantiate.")
		return
	root.add_child(factory)
	await process_frame

	var game_file := FileAccess.open("res://scripts/digitalworld_game.gd", FileAccess.READ)
	if game_file == null:
		_fail("The main game router could not be inspected.")
		return
	var game_source := game_file.get_as_text()
	game_file.close()

	var factory_script_file := FileAccess.open("res://scripts/world/test_factory.gd", FileAccess.READ)
	if factory_script_file == null:
		_fail("The Test Factory source could not be inspected for collision regressions.")
		return
	var factory_source := factory_script_file.get_as_text()
	factory_script_file.close()
	if not factory_source.contains("collision_geometry.append_from(base_mesh, 0, Transform3D.IDENTITY)") or factory_source.contains("collision_geometry.append_from(combined_mesh, 0, Transform3D.IDENTITY)"):
		_fail("Window glazing must join the original wall collider without changing the existing ramp-based stair collision.")
		return

	if not game_source.contains("LandingTestFactoryButton") or not game_source.contains('test_factory_button.set_meta("requires_account", false)'):
		_fail("The landing page must expose Test Factory as an account-free action.")
		return
	if not game_source.contains("func _open_test_factory() -> void:"):
		_fail("The landing-page Test Factory button has no open handler.")
		return
	var open_start := game_source.find("func _open_test_factory() -> void:")
	var open_end := game_source.find("\n\nfunc _open_worksite_from_campus", open_start)
	if open_start < 0 or open_end < 0:
		_fail("The Test Factory routing function could not be isolated.")
		return
	var open_function := game_source.substr(open_start, open_end - open_start)
	if open_function.contains("login") or open_function.contains("account"):
		_fail("The Test Factory entrypoint must not request login or account state.")
		return
	if game_source.contains("building_factory"):
		_fail("The retired Building Factory must have no remaining main-router references.")
		return

	if not bool(factory.get_meta("test_factory", false)):
		_fail("The scene is not identified as Test Factory.")
		return
	if bool(factory.get_meta("account_required", true)) or bool(factory.get_meta("login_required", true)):
		_fail("Test Factory must be accessible without login.")
		return
	if int(factory.get_meta("textures_used", -1)) != 0 or int(factory.get_meta("material_texture_count", -1)) != 0:
		_fail("Test Factory must contain zero textures.")
		return
	if int(factory.get_meta("furniture_count", -1)) != 0 or int(factory.get_meta("imported_mesh_count", -1)) != 0:
		_fail("Test Factory must contain no furniture or imported meshes.")
		return

	var map_size: Vector2 = factory.get_meta("map_dimensions_metres")
	if not map_size.is_equal_approx(Vector2(94.0, 69.0)):
		_fail("The Test Factory worksite dimensions are incorrect.")
		return
	var floor_mesh := factory.find_child("TestFactoryWorksiteFloor", true, false) as MeshInstance3D
	if floor_mesh == null or not floor_mesh.mesh is PlaneMesh:
		_fail("Test Factory needs its simple ground plane.")
		return
	var floor_material := floor_mesh.material_override as StandardMaterial3D
	if floor_material == null or floor_material.albedo_texture != null:
		_fail("The test floor must not use a texture.")
		return
	if floor_material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		_fail("The ground must respond to the new sky and sunlight so it reads as a real surface.")
		return

	var world_environment := factory.find_child("TestFactoryWorldEnvironment", true, false) as WorldEnvironment
	var sun := factory.find_child("TestFactorySun", true, false) as DirectionalLight3D
	var approach := factory.find_child("TestFactoryEntranceApproach", true, false) as MeshInstance3D
	if world_environment == null or world_environment.environment == null or sun == null or approach == null:
		_fail("Stage 2.1 must include a sky environment, sunlight and a grounded entrance approach.")
		return
	if world_environment.environment.background_mode != Environment.BG_SKY or world_environment.environment.sky == null:
		_fail("Test Factory must render a visible sky and horizon.")
		return
	if sun.shadow_enabled:
		_fail("The Stage 2.1 sun must not introduce real-time shadow cost.")
		return
	if approach.mesh == null or not approach.mesh is PlaneMesh:
		_fail("The entrance approach must remain a simple flat ground reference.")
		return
	if factory.find_child("EntranceApproachGuide_Left", true, false) == null or factory.find_child("EntranceApproachGuide_Right", true, false) == null:
		_fail("The entrance approach needs visible spatial guide markings.")
		return
	if int(factory.get_meta("environment_texture_count", -1)) != 0:
		_fail("Stage 2.1 must use procedural sky and material colours, not environment textures.")
		return

	var building := factory.find_child("TestBuilding01", true, false) as Node3D
	var building_visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var building_collision := factory.find_child("TestBuildingCollision", true, false) as StaticBody3D
	var collision_shape := factory.find_child("TestBuildingCollisionShape", true, false) as CollisionShape3D
	if building == null or building_visual == null or building_collision == null or collision_shape == null:
		_fail("The plain white building mesh or its shared static collision is missing.")
		return
	var building_size: Vector2 = building.get_meta("footprint_metres")
	if not building_size.is_equal_approx(Vector2(48.0, 32.0)):
		_fail("The raw building footprint must remain 48 × 32 metres.")
		return
	if int(building.get_meta("floor_count", -1)) != 10:
		_fail("The UL6 Security Building shell must contain ten floors.")
		return
	if not is_equal_approx(float(building.get_meta("total_height_metres", -1.0)), 36.0):
		_fail("The ten-floor building height must be 36 metres.")
		return
	if int(building.get_meta("rooms_per_floor", -1)) != 12 or int(building.get_meta("total_room_shells", -1)) != 120:
		_fail("The ten-floor building must contain twelve room shells per floor (120 total).")
		return
	if int(building.get_meta("window_opening_count", -1)) != 199:
		_fail("The repeated floor window openings or centered ground-floor entrance are incorrect.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_door_center_x", -999.0)), 0.0):
		_fail("The ground-floor entrance must align with the player spawn path.")
		return
	if int(building.get_meta("texture_count", -1)) != 0 or int(building.get_meta("furniture_count", -1)) != 0:
		_fail("The building must be completely textureless and unfurnished.")
		return
	if building_visual.mesh == null or building_visual.mesh.get_surface_count() != 1:
		_fail("The entire building must render as one combined mesh surface.")
		return
	var building_bounds := building_visual.mesh.get_aabb()
	if not is_equal_approx(building_bounds.size.y, 36.2):
		_fail("The actual combined mesh bounds must represent the full ten-floor structure.")
		return
	var white_material := building_visual.material_override as StandardMaterial3D
	if white_material == null or white_material.albedo_texture != null or white_material.albedo_color != Color.WHITE:
		_fail("The building must use one plain white material with no texture.")
		return
	if white_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		_fail("Stage 3.1 architectural depth must respond to the low-cost scene lighting.")
		return
	if str(building.get_meta("architectural_stage", "")) != "3.3":
		_fail("The building must identify the Stage 3.3 entrance-detailing pass.")
		return
	if int(building.get_meta("vertical_pier_count", -1)) != 24:
		_fail("The exterior must include 24 combined vertical structural piers.")
		return
	if int(building.get_meta("floor_band_count", -1)) != 36:
		_fail("The exterior must include nine levels of floor bands across four elevations.")
		return
	if int(building.get_meta("roof_crown_segment_count", -1)) != 4:
		_fail("The roof crown must be integrated into the combined geometry.")
		return
	if int(building.get_meta("entrance_portal_component_count", -1)) != 4:
		_fail("The front entrance needs two jambs, a lintel and a deep canopy.")
		return
	if not is_equal_approx(float(building.get_meta("front_entry_wall_z", -999.0)), 16.0):
		_fail("The main entrance must face the player approach on the positive-Z front elevation.")
		return
	if float(building.get_meta("front_entry_door_clear_width", 0.0)) < 7.0 or float(building.get_meta("front_entry_door_clear_height", 0.0)) < 3.2:
		_fail("The main entrance must be a wide, tall public entrance rather than a narrow service door.")
		return
	if float(building.get_meta("front_entrance_canopy_depth", 0.0)) < 4.5:
		_fail("The main entrance needs a prominent front canopy.")
		return
	if int(building.get_meta("stair_connection_count", -1)) != 9:
		_fail("The building must connect all ten floors with nine stair connections.")
		return
	if int(building.get_meta("stair_flight_count", -1)) != 18 or int(building.get_meta("stair_tread_count", -1)) != 216:
		_fail("The building must contain two visible stair flights and 24 treads per floor connection.")
		return
	if int(building.get_meta("stair_landing_count", -1)) != 18:
		_fail("Each floor connection needs a mid-landing and upper transfer landing.")
		return
	if int(building.get_meta("stair_opening_count", -1)) != 9:
		_fail("Every upper floor slab must have a real stairwell opening.")
		return
	if int(building.get_meta("stair_ramp_collision_count", -1)) != 18:
		_fail("Every visible stair flight needs a walkable continuous ramp collider.")
		return
	if int(building.get_meta("stair_ramp_collision_nodes", -1)) != 18 or int(building.get_meta("stair_landing_collision_nodes", -1)) != 18:
		_fail("The shared building collider must contain all 18 stair ramps and 18 landing platforms.")
		return
	var ramp_collision_count := 0
	var landing_collision_count := 0
	for collision_child in building_collision.get_children():
		if collision_child is CollisionShape3D and collision_child.name.begins_with("StairRampCollision_"):
			ramp_collision_count += 1
		elif collision_child is CollisionShape3D and collision_child.name.begins_with("StairLandingCollision_"):
			landing_collision_count += 1
	if ramp_collision_count != 18 or landing_collision_count != 18:
		_fail("The physical stair ramps and transfer landings are missing from the shared building collision body.")
		return
	if str(building.get_meta("floor_surface_profile", "")) != "solid_matte_white_slabs_embedded_wall_bases_no_coplanar_flicker":
		_fail("The floor surfaces must use the same solid matte white finish as the building body.")
		return
	if float(building.get_meta("floor_base_embed_depth_metres", 0.0)) < 0.03:
		_fail("Wall bottoms must be embedded into the slabs to prevent white floor z-fighting.")
		return
	if int(building.get_meta("architecture_render_batches", -1)) != 2:
		_fail("Stage 3.2 must use one combined white shell batch and one combined glazing batch.")
		return
	if not bool(building.get_meta("stage_3_1_preserved", false)):
		_fail("Stage 3.2 must preserve all Stage 3.1 structural facade work.")
		return
	if not bool(building.get_meta("has_glass", false)):
		_fail("All window openings must now have glazing.")
		return
	if int(building.get_meta("window_glass_pane_count", -1)) != 199:
		_fail("Stage 3.2 must glaze all 199 window openings without glazing the main entrance.")
		return
	if int(building.get_meta("window_frame_component_count", -1)) != 796:
		_fail("Every window opening must have four integrated frame rails.")
		return
	var glazing_visual := factory.find_child("TestBuildingGlazing", true, false) as MeshInstance3D
	if glazing_visual == null or glazing_visual.mesh == null or glazing_visual.mesh.get_surface_count() != 1:
		_fail("All window panes must share one combined glazing mesh surface.")
		return
	if int(glazing_visual.get_meta("pane_count", -1)) != 204:
		_fail("The shared glazing mesh must contain 199 windows plus five entrance glass panels.")
		return
	if int(glazing_visual.get_meta("window_pane_count", -1)) != 199 or int(glazing_visual.get_meta("entrance_panel_count", -1)) != 5:
		_fail("Window glazing and entrance panels must remain separately countable in the shared surface.")
		return
	var glazing_material := glazing_visual.material_override as StandardMaterial3D
	if glazing_material == null or glazing_material.albedo_texture != null:
		_fail("Window glazing must use one shared material without textures.")
		return
	if glazing_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or glazing_material.albedo_color.a <= 0.0 or glazing_material.albedo_color.a >= 1.0:
		_fail("Window panes must remain lightly tinted and see-through.")
		return
	if glazing_visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or glazing_visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("Glazing must not introduce real-time shadow or GI rendering cost.")
		return
	if not bool(building.get_meta("stage_3_2_preserved", false)):
		_fail("Stage 3.3 must preserve all Stage 3.2 window glazing.")
		return
	if int(building.get_meta("front_entry_glass_panel_count", -1)) != 5:
		_fail("The front entrance must include two door leaves, two side lights and one transom.")
		return
	if int(building.get_meta("front_entry_door_leaf_count", -1)) != 2:
		_fail("The main entrance must have two glazed sliding door leaves.")
		return
	if float(building.get_meta("front_entry_door_clear_passage_width", 0.0)) < 1.8:
		_fail("The parked sliding doors must leave at least 1.8 metres of unobstructed central passage.")
		return
	if str(building.get_meta("front_entry_door_state", "")) != "sliding_leaves_parked_open":
		_fail("The entrance leaves must be visually parked open for uninterrupted entry.")
		return
	if int(building.get_meta("front_entry_frame_component_count", -1)) != 16:
		_fail("The main entrance frame, sliding-leaf rails and pull bars are incomplete.")
		return
	if str(building.get_meta("entry_canopy_finish_profile", "")) != "original_deep_cantilever_canopy_preserved":
		_fail("Stage 3.3 must preserve the monumental Stage 3.1 canopy.")
	if int(factory.get_meta("building_render_batch_count", -1)) != 2:
		_fail("The building must use only two render batches: one white shell and one glazing surface.")
		return
	if int(factory.get_meta("building_collision_body_count", -1)) != 1 or not bool(building.get_meta("window_glazing_collision_included", false)):
		_fail("Window panes must be included in the existing shared building collision body.")
		return
	var building_mesh_instance_count := 0
	for building_child in building.get_children():
		if building_child is MeshInstance3D:
			building_mesh_instance_count += 1
	if building_mesh_instance_count != 2:
		_fail("The building must not create one render node per window.")
		return
	if collision_shape.shape == null or not collision_shape.shape is ConcavePolygonShape3D:
		_fail("The building must retain one combined static mesh collider.")
		return
	if building.find_child("InteriorFitOut", true, false) != null or building.find_child("Furniture", true, false) != null:
		_fail("The test building must not contain fit-out or furniture nodes.")
		return

	var player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	var camera := factory.find_child("CharacterViewCamera", true, false) as Camera3D
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	var back_button := factory.find_child("TestFactoryBackButton", true, false) as Button
	var run_button := factory.find_child("TestFactoryRunButton", true, false) as Button
	if player == null or player.find_child("Humanoid_Collision", true, false) == null:
		_fail("The first-person player controller is missing.")
		return
	if camera == null or joystick == null or back_button == null or run_button == null or not camera.current:
		_fail("Test Factory is missing its camera or movement controls.")
		return
	if factory.find_child("GodViewCamera", true, false) != null:
		_fail("The test must remain a first-person scene.")
		return

	factory.call("_rotate_camera", Vector2(0.0, -10000.0))
	if not is_equal_approx(float(factory.get("camera_pitch")), -1.42):
		_fail("First-person camera pitch control is not functioning.")
		return

	print("TEST_FACTORY_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("[TestFactorySmoke] " + message)
	print("TEST_FACTORY_SMOKE_TEST: FAIL")
	quit(1)
