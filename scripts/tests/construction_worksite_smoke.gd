extends SceneTree

const SCENE_PATH := "res://scenes/construction_worksite.tscn"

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

	root.add_child(page)
	root.size = Vector2i(720, 1280)
	await process_frame
	await process_frame

	var upper := page.get_node_or_null("ContentMargin/PageLayout/UpperRow") as ScrollContainer
	var lower := page.get_node_or_null("ContentMargin/PageLayout/LowerRow") as ScrollContainer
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

	if upper.get_h_scroll_bar().max_value <= upper.get_h_scroll_bar().page:
		_fail("Upper row does not overflow horizontally.")
		return
	if lower.get_h_scroll_bar().max_value <= lower.get_h_scroll_bar().page:
		_fail("Lower row does not overflow horizontally.")
		return

	upper.scroll_horizontal = 120
	if upper.scroll_horizontal == 0:
		_fail("Upper row could not scroll.")
		return
	if lower.scroll_horizontal != 0:
		_fail("Scrolling the upper row unexpectedly moved the lower row.")
		return

	print("CONSTRUCTION_WORKSITE_SMOKE_TEST: PASS")
	quit(0)

func _fail(message: String) -> void:
	push_error("CONSTRUCTION_WORKSITE_SMOKE_TEST: FAIL - " + message)
	quit(1)
