extends SceneTree

func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var world_source := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	var game_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")

	for retired_token in [
		"CAMPUS_GROUND_BASE_SCENE_PATH",
		"GROUND_CONSTRUCTION_WORKSITE_SCENE_PATH",
		"Campus_Ground_Base",
		"Campus_Wooden_Fences",
		"Campus_Asphalt_Roads",
		"Campus_Road_Markings",
		"Ground_Construction_Manager",
		"Fence_Construction_Manager",
		"_build_asphalt_road_network",
		"_configure_plot_ground_surface",
		"_add_grass_instances_batched"
	]:
		if world_source.contains(retired_token):
			_fail("Retired campus environment code is still present in World: " + retired_token)
			return

	if world_source.contains("res://scenes/campus_land_plots.tscn") or world_source.contains("res://scenes/campus_land_plot.tscn"):
		_fail("World still depends on retired campus plot-shell scenes.")
		return
	
	for retired_field in [
		'career.erase("fence_level")',
		'career.erase("pending_fence_upgrade")',
		'career.erase("fence_section_index")',
		'career.erase("pending_ground_upgrade")'
	]:
		if not game_source.contains(retired_field):
			_fail("Career cleanup is missing for retired Campus state: " + retired_field)
			return
	if game_source.contains('career["pending_fence_upgrade"] =') or game_source.contains('career["pending_ground_upgrade"] =') or game_source.contains('parcel["ground_type"] ='):
		_fail("Retired Campus fence or ground progress can still be recreated in career saves.")
		return
	for preserved_field in [
		'career["land_parcels"] = normalized_parcels',
		'career["active_land_parcel_id"]',
		'career["owned_plot_gates"]',
		'career["pending_owned_plot_gate"]'
	]:
		if not game_source.contains(preserved_field):
			_fail("Unrelated plot ownership or entrance progression was removed: " + preserved_field)
			return
	if game_source.contains('career.erase("owned_security_buildings")') or game_source.contains('career.erase("pending_security_building")'):
		_fail("Unrelated security-building progression must remain intact.")
		return

	var world_grass_source := FileAccess.get_file_as_string("res://scenes/world/world_plot_surface.tscn")
	var world_roads_source := FileAccess.get_file_as_string("res://scenes/world/world_asphalt_road_network.tscn")
	if not world_grass_source.contains("world_grass_material.tres") or not world_grass_source.contains("PlotGround"):
		_fail("The World scene's independent grass plot surface is missing.")
		return
	if not world_roads_source.contains("world_asphalt_horizontal_material.tres") or not world_roads_source.contains("world_asphalt_vertical_material.tres"):
		_fail("The World scene's independent asphalt road network is missing.")
		return

	print("GROUND_CONSTRUCTION_SMOKE_TEST: PASS | campus_ground_fence_roads_retired | world_authored_plot_scene_independent | world_ground_roads_preserved | unrelated_progression_preserved")
	quit(0)


func _fail(message: String) -> void:
	push_error("GROUND_CONSTRUCTION_SMOKE_TEST: FAIL: " + message)
	quit(1)
