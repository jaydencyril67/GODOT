extends SceneTree

const CampusLandPlotsScene: PackedScene = preload("res://scenes/campus_land_plots.tscn")

func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var campus_source := FileAccess.get_file_as_string("res://scripts/world/company_campus.gd")
	var campus_plot_source := FileAccess.get_file_as_string("res://scenes/campus_land_plot.tscn")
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
		if campus_source.contains(retired_token):
			_fail("Retired Campus environment code is still present: " + retired_token)
			return

	if campus_plot_source.contains("Plot_Ground") or campus_plot_source.contains("ground_plot_surface.tscn"):
		_fail("The authored Campus land-plot scene still contains its retired grass floor.")
		return

	var campus_plots := CampusLandPlotsScene.instantiate() as Node3D
	if not is_instance_valid(campus_plots) or campus_plots.get_child_count() != 32:
		_fail("Retiring the old ground must not remove the 32 authored Campus plot shells.")
		return
	for plot_index in range(32):
		var plot := campus_plots.get_node_or_null("Section_%02d" % (plot_index + 1)) as Node3D
		if not is_instance_valid(plot) or plot.get_node_or_null("Plot_Ground") != null:
			_fail("Campus plot %02d still contains its retired ground surface." % (plot_index + 1))
			return
	campus_plots.free()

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
	var world_fence_source := FileAccess.get_file_as_string("res://scripts/world/world_plot_fences.gd")
	if not world_grass_source.contains("world_grass_material.tres") or not world_grass_source.contains("PlotGround"):
		_fail("The World scene's independent grass plot surface is missing.")
		return
	if not world_roads_source.contains("world_asphalt_horizontal_material.tres") or not world_roads_source.contains("world_asphalt_vertical_material.tres"):
		_fail("The World scene's independent asphalt road network is missing.")
		return
	if not world_fence_source.contains("world_plot_wood_material.tres"):
		_fail("The World scene's independent wooden fence system is missing.")
		return

	print("GROUND_CONSTRUCTION_SMOKE_TEST: PASS | campus_ground_fence_roads_retired | campus_plot_shells_preserved | world_ground_roads_fence_preserved | unrelated_progression_preserved")
	quit(0)


func _fail(message: String) -> void:
	push_error("GROUND_CONSTRUCTION_SMOKE_TEST: FAIL: " + message)
	quit(1)
