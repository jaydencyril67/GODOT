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

	root.size = Vector2i(720, 1280)
	root.add_child(page)
	await process_frame
	await process_frame

	var header := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/Header") as Label
	var back_button := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button
	var upper := page.get_node_or_null("ContentMargin/PageLayout/UpperRow") as ScrollContainer
	var lower := page.get_node_or_null("ContentMargin/PageLayout/LowerRow") as ScrollContainer
	if header == null or header.text != "CONSTRUCTION WORKSITE" or back_button == null:
		_fail("The page header or return-to-World button is missing.")
		return
	if upper == null or lower == null:
		_fail("Both independent horizontal scroll rows must exist.")
		return

	var upper_cards := upper.get_node_or_null("UpperCards")
	var lower_cards := lower.get_node_or_null("LowerCards")
	if upper_cards == null or lower_cards == null:
		_fail("Card containers are missing.")
		return
	if upper_cards.get_child_count() != 6 or lower_cards.get_child_count() != 6:
		_fail("Each row must contain exactly six dummy cards.")
		return
	for card in upper_cards.get_children() + lower_cards.get_children():
		if not card is Button:
			_fail("Every dummy card must be a Button.")
			return
		var glass_style := card.get_theme_stylebox("normal") as StyleBoxFlat
		if glass_style == null or glass_style.bg_color.a <= 0.0 or glass_style.bg_color.a >= 1.0:
			_fail("Every dummy card must use a translucent glass style.")
			return

	if upper.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO or lower.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO:
		_fail("Both rows must use automatic horizontal scrolling.")
		return
	if upper.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED or lower.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_fail("The card rows must not scroll vertically.")
		return
	if upper.get_h_scroll_bar().max_value <= upper.get_h_scroll_bar().page or lower.get_h_scroll_bar().max_value <= lower.get_h_scroll_bar().page:
		_fail("Six cards must overflow each row's visible width.")
		return
	upper.scroll_horizontal = 120
	if upper.scroll_horizontal == 0 or lower.scroll_horizontal != 0:
		_fail("The upper row must scroll independently of the lower row.")
		return
	var background := page.get_node_or_null("BlueBackground") as ColorRect
	if background == null or background.color.b <= background.color.r:
		_fail("The page must use a blue background.")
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
