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
	var page := packed_scene.instantiate() as Control
	if page == null:
		_fail("Construction Worksite root is not a Control.")
		return

	root.size = Vector2i(1280, 720)
	root.add_child(page)
	await process_frame
	await process_frame

	var header := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/Header") as Label
	var back_button := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button
	var scroll := page.get_node_or_null("ContentMargin/PageLayout/WorksiteScroll") as ScrollContainer
	var cards := page.get_node_or_null("ContentMargin/PageLayout/WorksiteScroll/WorksiteCards") as HBoxContainer
	if header == null or header.text != "CONSTRUCTION WORKSITE" or back_button == null:
		_fail("The page header or return-to-World button is missing.")
		return
	if scroll == null or cards == null:
		_fail("The single horizontal card strip is missing.")
		return
	if cards.get_child_count() != 6:
		_fail("The single strip must contain exactly six dummy cards.")
		return
	for index in range(cards.get_child_count()):
		var card := cards.get_child(index) as Button
		if card == null:
			_fail("Every dummy card must be a Button.")
			return
		var expected_titles := ["FENCE", "GATE", "GROUND", "BUILDING", "WORKSITE 05", "WORKSITE 06"]
		var title_label := card.get_node_or_null("CategoryLabel") as Label
		if title_label == null or title_label.text != expected_titles[index]:
			_fail("The four named construction cards and two dummy cards must appear in the correct order.")
			return
		if card.modulate.a < 0.99:
			_fail("The cards must remain fully visible.")
			return
		if absf(card.custom_minimum_size.x - 207.06) > 0.01 or card.size.y < 500.0:
			_fail("Cards must be slightly wider and stretch across the landscape screen height.")
			return
		var card_style := card.get_theme_stylebox("normal") as StyleBoxFlat
		if card_style == null:
			_fail("Every card must have an authored visual style.")
			return
		if index < 4 and card.get_node_or_null("Illustration") == null:
			_fail("Each named construction card must contain its authored geometric illustration.")
			return

	if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO:
		_fail("The single card strip must scroll horizontally.")
		return
	if scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_fail("The card strip must not scroll vertically.")
		return
	if scroll.get_h_scroll_bar().max_value <= scroll.get_h_scroll_bar().page:
		_fail("The six cards must overflow the visible width and be scrollable.")
		return
	var scrollbar := scroll.get_h_scroll_bar()
	if scrollbar.modulate.a > 0.001:
		_fail("The horizontal scrollbar must be completely invisible.")
		return
	var controller := page
	controller.set("_target_scroll", 160.0)
	await create_timer(0.5).timeout
	if scroll.scroll_horizontal <= 0 or scroll.scroll_horizontal > 160:
		_fail("Smooth horizontal scrolling did not advance toward its target.")
		return
	controller.set("_target_scroll", 0.0)
	await create_timer(0.5).timeout
	if scroll.scroll_horizontal >= 160:
		_fail("Smooth horizontal scrolling did not return toward its target.")
		return

	var background := page.get_node_or_null("DarkBackground") as ColorRect
	if background == null or not (background.color.r < 0.2 and background.color.g < 0.2 and background.color.b < 0.2):
		_fail("The page background must be dark grey.")
		return

	var world_scene := load(WORLD_PATH) as PackedScene
	if world_scene == null:
		_fail("World scene could not be loaded.")
		return
	var world := world_scene.instantiate()
	root.add_child(world)
	await process_frame
	var access_button := world.get_node_or_null("WorldControlsLayer/WorldControls/OpenConstructionWorksite") as Button
	if access_button == null or not world.has_signal("construction_worksite_requested"):
		_fail("World is missing its Construction Worksite access button or signal.")
		return
	var requested := [false]
	world.connect("construction_worksite_requested", func() -> void:
		requested[0] = true
	)
	access_button.pressed.emit()
	if not requested[0]:
		_fail("The World access button is not connected to its navigation signal.")
		return

	var game_script := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not game_script.contains("construction_worksite_requested") or not game_script.contains("_open_construction_worksite"):
		_fail("The main game scene is missing the Construction Worksite navigation handler.")
		return

	print("CONSTRUCTION_WORKSITE_SMOKE_TEST: PASS")
	quit(0)

func _fail(message: String) -> void:
	push_error("CONSTRUCTION_WORKSITE_SMOKE_TEST: FAIL - " + message)
	quit(1)
