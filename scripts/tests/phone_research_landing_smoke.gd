extends SceneTree

const ResearchLandingScene: PackedScene = preload("res://scenes/phone_research.tscn")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var landing := ResearchLandingScene.instantiate() as Control
	if not is_instance_valid(landing):
		_fail("Phone Research landing scene could not be instantiated.")
		quit(1)
		return
	root.add_child(landing)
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
	print("PHONE_RESEARCH_LANDING_TSCN_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
