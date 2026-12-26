extends SceneTree

const SCENE_PATH := "res://scenes/construction_worksite.tscn"
const WORLD_PATH := "res://scenes/World.tscn"

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var packed_scene := load(SCENE_PATH) as PackedScene
	if packed_scene == null:
		_fail("Construction Worksite scene could not be loaded.")
		return
	var worksite_layer := packed_scene.instantiate() as CanvasLayer
	if worksite_layer == null:
		_fail("Construction Worksite scene root is not its authored CanvasLayer.")
		return
	var page := worksite_layer.get_node_or_null("ConstructionWorksite") as Control
	if page == null:
		_fail("Construction Worksite authored Control page is missing.")
		return

	root.size = Vector2i(1280, 720)
	root.add_child(worksite_layer)
	await process_frame
	await process_frame

	var header := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/Header") as Label
	var back_button := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button
	var grid := page.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid") as GridContainer
	if header == null or header.text != "CONSTRUCTION WORKSITE" or back_button == null:
		_fail("The page header or Back to World button is missing.")
		return
	var primary_button := page.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid/PlotCard/CardContent/OpenWorksiteButton") as Button
	if primary_button == null or back_button.get_theme_stylebox("normal") != primary_button.get_theme_stylebox("normal") or back_button.get_theme_stylebox("hover") != primary_button.get_theme_stylebox("hover") or back_button.get_theme_stylebox("pressed") != primary_button.get_theme_stylebox("pressed"):
		_fail("Back to World must use the same normal, hover and pressed button design as the worksite actions.")
		return
	if grid == null or grid.columns != 1 or grid.get_child_count() != 3:
		_fail("The worksite page must contain the retained Plot, Explore and Market cards in one column.")
		return
	if grid.get_node_or_null("BuildingCard") != null:
		_fail("The retired Building Worksite card must not remain in Construction Worksite.")
		return

	var expected := [
		{"node": "PlotCard", "title": "PLOT", "signal": "PLOT", "active": true},
		{"node": "ExploreCard", "title": "EXPLORE", "signal": "", "active": false},
		{"node": "MarketCard", "title": "MARKET", "signal": "", "active": false}
	]
	for entry in expected:
		var card := grid.get_node_or_null(entry.node) as PanelContainer
		if card == null:
			_fail("A named construction card is missing: " + entry.node)
			return
		var content := card.get_node_or_null("CardContent") as VBoxContainer
		var title := content.get_node_or_null("CardTitle") as Label if content != null else null
		var action := content.get_node_or_null("OpenWorksiteButton") as Button if content != null else null
		if title == null or title.text != entry.title or action == null:
			_fail("Each card must have its title, description layout and Open Worksite button.")
			return
		if card.size.x < 300.0 or card.size.y < 200.0:
			_fail("The three retained cards must expand evenly across the landscape display.")
			return
		if card.get_theme_stylebox("panel") == null:
			_fail("Each card must retain its individual authored card color.")
			return

	var received: Array[String] = []
	page.connect("worksite_requested", func(name: String) -> void:
		received.append(name)
	)
	for entry in expected:
		var button := grid.get_node(entry.node + "/CardContent/OpenWorksiteButton") as Button
		if entry.active:
			if button.disabled:
				_fail(entry.title + " must remain active.")
				return
			button.pressed.emit()
		else:
			if not button.disabled:
				_fail(entry.title + " must remain dormant.")
				return
	if received != ["PLOT"]:
		_fail("Only Plot must emit an active worksite navigation request.")
		return

	var scene_source := FileAccess.get_file_as_string(SCENE_PATH)
	var controller_source := FileAccess.get_file_as_string("res://scripts/construction_worksite.gd")
	if not scene_source.contains('[node name="ConstructionWorksiteOverlay" type="CanvasLayer"]') or not scene_source.contains('[node name="ConstructionWorksite" type="Control" parent="."]'):
		_fail("Construction Worksite must be a fully authored CanvasLayer scene with its page Control in the TSCN.")
		return
	if controller_source.contains(".new()") or controller_source.contains("add_child(") or controller_source.contains("instantiate("):
		_fail("Construction Worksite controller must not generate UI nodes at runtime.")
		return
	if scene_source.count('[node name=') < 35:
		_fail("Construction Worksite cards, labels and buttons must remain authored in its TSCN.")
		return

	var background := page.get_node_or_null("DarkBackground") as ColorRect
	if background == null or not (background.color.r < 0.2 and background.color.g < 0.2 and background.color.b < 0.2):
		_fail("The page background must remain dark grey.")
		return
	if page.get_node_or_null("ContentMargin/PageLayout/WorksiteScroll") != null:
		_fail("The three-card grid must not retain the old horizontal scroller.")
		return

	var back_requested := [false]
	page.back_requested.connect(func() -> void:
		back_requested[0] = true
	)
	back_button.pressed.emit()
	if not back_requested[0]:
		_fail("Back to World must emit its navigation signal.")
		return

	var world_scene := load(WORLD_PATH) as PackedScene
	if world_scene == null:
		_fail("World scene could not be loaded.")
		return
	var world := world_scene.instantiate()
	root.add_child(world)
	# WorldPhone builds its authored-in-code screen in bounded asynchronous batches.
	# Wait for the actual Project app control rather than sampling it one frame too early.
	for frame_index in range(120):
		if world.find_child("ProjectAppIcon", true, false) != null:
			break
		await process_frame
	var controls := world.get_node_or_null("WorldControlsLayer/WorldControls") as Control
	var duplicate_button := world.find_child("OpenConstructionWorksite", true, false)
	var phone_controller := world.get_node_or_null("WorldPhone")
	var project_icon := world.find_child("ProjectAppIcon", true, false) as Button
	if controls == null or duplicate_button != null or phone_controller == null or project_icon == null or not phone_controller.has_signal("project_launch_requested") or not world.has_signal("construction_worksite_requested"):
		_fail("World must remove the duplicate top-level worksite button and retain the phone Project app.")
		return
	var project_requested := [false]
	phone_controller.project_launch_requested.connect(func() -> void:
		project_requested[0] = true
	)
	project_icon.pressed.emit()
	if not project_requested[0]:
		_fail("The phone Project app must request the Create page, not launch a worksite directly.")
		return
		return

	var game_script := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not game_script.contains("construction_worksite_requested") or not game_script.contains("_open_construction_worksite") or game_script.contains("_open_building_worksite_from_construction") or not game_script.contains("_open_plot_worksite_from_construction") or game_script.contains("building_worksite.tscn") or not game_script.contains("plot_worksite.tscn"):
		_fail("The main game scene is missing the Construction Worksite navigation handler.")
		return

	print("CONSTRUCTION_WORKSITE_SMOKE_TEST: PASS")
	quit(0)

func _fail(message: String) -> void:
	push_error("CONSTRUCTION_WORKSITE_SMOKE_TEST: FAIL - " + message)
	quit(1)
