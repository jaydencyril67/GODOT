extends SceneTree

const RESEARCH_LANDING_SCENE_PATH := "res://scenes/phone_research.tscn"


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var landing_scene := ResourceLoader.load(RESEARCH_LANDING_SCENE_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if landing_scene == null:
		_fail("Phone Research authored TSCN could not be loaded without caching.")
		quit(1)
		return
	var landing := landing_scene.instantiate() as Control
	if not is_instance_valid(landing):
		_fail("Phone Research landing scene could not be instantiated.")
		quit(1)
		return
	root.add_child(landing)
	var scene_cache_policy_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	var cache_source := FileAccess.get_file_as_string("res://scripts/core/digital_world_cache.gd")
	if scene_cache_policy_source.contains('preload("res://scenes/') or not scene_cache_policy_source.contains("ResourceLoader.CACHE_MODE_IGNORE"):
		_fail("Authored TSCN resources must load directly without scene preloads or shared-cache reuse.")
		landing.queue_free()
		quit(1)
		return
	if not scene_cache_policy_source.contains("ResourceLoader.CACHE_MODE_IGNORE_DEEP") or not cache_source.contains('in ["tscn", "scn"]'):
		_fail("SmartCache must exclude authored TSCN resources and generated snapshots.")
		landing.queue_free()
		quit(1)
		return
	if cache_source.contains('GENERATED_SCENE_ROOT + "/" + index_key + ".tscn"'):
		_fail("Runtime generated-scene persistence must not write TSCN files.")
		landing.queue_free()
		quit(1)
		return
	var runtime_scene_consumers := [
		"res://scripts/digitalworld_game.gd",
		"res://scripts/lock_screen_designer.gd",
		"res://scripts/project_dashboard.gd",
		"res://scripts/world/ground_construction_manager.gd",
		"res://scripts/world/fence_construction_manager.gd",
		"res://scripts/world/construction_skeleton_engine.gd",
		"res://scripts/world/campus_building_construction_manager.gd",
		"res://scripts/world/owned_plot_gate_construction_manager.gd"
	]
	for script_path in runtime_scene_consumers:
		var script_source := FileAccess.get_file_as_string(script_path)
		if script_source.contains('preload("res://scenes/'):
			_fail("Runtime scene consumer still preloads an authored TSCN: " + script_path)
			landing.queue_free()
			quit(1)
			return
	if not FileAccess.file_exists("res://scripts/core/authored_scene_loader.gd"):
		_fail("The shared uncached authored-scene loader is missing.")
		landing.queue_free()
		quit(1)
		return
	await process_frame
	for path in [
		"Frame/Content/TopBar/BackButton",
		"Frame/Content/ResearchCategoryGrid/PhoneCard",
		"Frame/Content/ResearchCategoryGrid/ProcessorCard",
		"Frame/Content/ResearchCategoryGrid/OperatingSystemCard",
		"Frame/Content/ResearchCategoryGrid/CameraCard"
	]:
		if landing.get_node_or_null(path) == null:
			_fail("Phone Research authored scene is missing fixed node: " + path)
			landing.queue_free()
			quit(1)
			return
	var grid := landing.get_node("Frame/Content/ResearchCategoryGrid") as GridContainer
	if grid.columns != 2 or grid.get_child_count() != 4:
		_fail("Phone Research category grid must retain its four authored category cards.")
		landing.queue_free()
		quit(1)
		return
	if not landing.has_signal("back_requested") or not landing.has_signal("category_requested"):
		_fail("Phone Research landing scene is missing navigation signals.")
		landing.queue_free()
		quit(1)
		return
	landing.queue_free()
	await process_frame
	var game_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	var loader_start := game_source.find("func _load_feature_scene(")
	var loader_end := game_source.find("\nfunc _generated_scene_cache_key", loader_start)
	if loader_start < 0 or loader_end < 0:
		_fail("Authored scene loader could not be located for cache verification.")
		landing.queue_free()
		quit(1)
		return
	var loader_source := game_source.substr(loader_start, loader_end - loader_start)
	if not loader_source.contains("ResourceLoader.CACHE_MODE_IGNORE_DEEP") or loader_source.contains("CACHE_MODE_REUSE"):
		_fail("Authored TSCN loading must bypass the engine scene and dependency cache.")
		landing.queue_free()
		quit(1)
		return
	var cache_runtime_source := FileAccess.get_file_as_string("res://scripts/core/digital_world_cache.gd")
	if not cache_runtime_source.contains("CACHE_MODE_IGNORE_DEEP if is_scene_resource") or not cache_runtime_source.contains("not is_scene_resource"):
		_fail("The shared resource cache must never retain authored or packed scene resources.")
		landing.queue_free()
		quit(1)
		return
	if cache_runtime_source.contains(".tscn") and cache_runtime_source.contains("ResourceSaver.save"):
		_fail("Runtime cache code must not save authored TSCN files.")
		landing.queue_free()
		quit(1)
		return
	print("PHONE_RESEARCH_LANDING_TSCN_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
