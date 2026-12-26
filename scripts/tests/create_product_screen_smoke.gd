extends SceneTree

const ProductStudioScene: PackedScene = preload("res://scenes/create_product_screen.tscn")
const ConstructionWorksiteScene: PackedScene = preload("res://scenes/construction_worksite.tscn")

const EXPECTED_CATEGORIES := [
	{"node": "PhoneCategoryCard", "button": "ExplorePhoneButton", "category": "PHONE"},
	{"node": "ProcessorCategoryCard", "button": "ExploreProcessorButton", "category": "PROCESSOR"},
	{"node": "OSCategoryCard", "button": "ExploreOSButton", "category": "OPERATING SYSTEM"},
	{"node": "CameraCategoryCard", "button": "ExploreCameraButton", "category": "CAMERA"}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var product_studio := ProductStudioScene.instantiate() as CanvasLayer
	if product_studio == null:
		_fail("The Product Studio CanvasLayer could not be instantiated.")
		return
	root.add_child(product_studio)
	await process_frame

	var screen := product_studio.get_node_or_null("CreateProductScreen") as Control
	var grid := product_studio.get_node_or_null("CreateProductScreen/CreateProductFrame/CreateProductContent/CreateCategoryGrid") as GridContainer
	var back_button := product_studio.get_node_or_null("CreateProductScreen/CreateProductFrame/CreateProductContent/CreateProductTopBar/BackButton") as Button
	if screen == null or grid == null or back_button == null:
		_fail("The authored Product Studio screen, category grid or Back button is missing.")
		return
	if grid.get_child_count() != 4 or grid.columns != 2:
		_fail("Product Studio must contain exactly four authored cards in a two-column grid.")
		return
	if product_studio.layer != 60 or screen.anchor_right != 1.0 or screen.anchor_bottom != 1.0:
		_fail("The Product Studio scene must remain a full-screen CanvasLayer.")
		return
	if screen.get_node_or_null("CreateProductVignette") == null:
		_fail("The authored Product Studio vignette is missing.")
		return

	var create_scene_source := FileAccess.get_file_as_string("res://scenes/create_product_screen.tscn")
	var create_controller_source := FileAccess.get_file_as_string("res://scripts/create_product_screen.gd")
	if not create_scene_source.contains('[node name="CreateProductCanvasLayer" type="CanvasLayer"]') or not create_scene_source.contains('[node name="CreateProductScreen" type="Control" parent="."]'):
		_fail("The Create page must be an authored CanvasLayer with its full-screen Control in the TSCN.")
		return
	if create_controller_source.contains(".new()") or create_controller_source.contains("add_child(") or create_controller_source.contains("instantiate("):
		_fail("The Create page controller must not generate UI nodes at runtime.")
		return
	if create_scene_source.count('[node name=') < 40:
		_fail("The Create page's interface controls must remain authored in its TSCN.")
		return

	var dark_background := screen.get_node_or_null("DarkBackground") as ColorRect
	var create_header := screen.get_node_or_null("CreateProductFrame/CreateProductContent/CreateProductTopBar/Header") as Label
	var worksite_layer := ConstructionWorksiteScene.instantiate() as CanvasLayer
	var worksite := worksite_layer.get_node_or_null("ConstructionWorksite") as Control if worksite_layer != null else null
	if dark_background == null or dark_background.color != Color(0.12, 0.12, 0.13, 1.0) or create_header == null or create_header.text != "CREATE" or worksite_layer == null or worksite == null:
		_fail("The Create page must use the Construction Worksite dark background and a visible CREATE header.")
		return
	if worksite_layer.layer != 50 or product_studio.layer <= worksite_layer.layer:
		_fail("Product Studio must render above the Construction Worksite CanvasLayer so World HUD controls cannot bleed over it.")
		return
	var worksite_back := worksite.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button
	var worksite_card := worksite.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid/PlotCard") as PanelContainer
	var worksite_title := worksite.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid/PlotCard/CardContent/CardTitle") as Label
	var worksite_action := worksite.get_node_or_null("ContentMargin/PageLayout/WorksiteGrid/PlotCard/CardContent/OpenWorksiteButton") as Button
	var create_card := grid.get_node_or_null("PhoneCategoryCard") as PanelContainer
	var create_title := product_studio.find_child("PhoneTitle", true, false) as Label
	var create_action := product_studio.find_child("ExplorePhoneButton", true, false) as Button
	if worksite_back == null or worksite_card == null or worksite_title == null or worksite_action == null or create_card == null or create_title == null or create_action == null:
		_fail("The Create and Construction Worksite style reference controls are incomplete.")
		return
	var create_card_style := create_card.get_theme_stylebox("panel") as StyleBoxFlat
	var worksite_card_style := worksite_card.get_theme_stylebox("panel") as StyleBoxFlat
	if create_card_style == null or worksite_card_style == null or create_card_style.bg_color != worksite_card_style.bg_color or create_card_style.border_color != worksite_card_style.border_color or create_card_style.corner_radius_top_left != worksite_card_style.corner_radius_top_left:
		_fail("Create category cards must match the Construction Worksite card surface, border and corner styling.")
		return
	if back_button.custom_minimum_size != worksite_back.custom_minimum_size or back_button.get_theme_font_size("font_size") != worksite_back.get_theme_font_size("font_size") or create_title.get_theme_font_size("font_size") != worksite_title.get_theme_font_size("font_size") or create_action.get_theme_font_size("font_size") != worksite_action.get_theme_font_size("font_size") or create_action.custom_minimum_size.y != worksite_action.custom_minimum_size.y:
		_fail("Create page button and heading typography must match Construction Worksite sizing.")
		return
	worksite_layer.free()

	if ResourceLoader.exists("res://scenes/os_creation_worksite.tscn") or FileAccess.file_exists("res://scripts/os_creation_worksite.gd"):
		_fail("The removed OS worksite scene or controller is still present.")
		return
	var game_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not game_source.contains("product_studio.layer = 60"):
		_fail("The runtime Product Studio must preserve its top-layer CanvasLayer priority.")
		return
	var world_open_start := game_source.find("func _open_create_from_world")
	var world_open_end := game_source.find("\nfunc ", world_open_start + 1)
	var world_return_start := game_source.find("func _return_to_world_from_create")
	var world_return_end := game_source.find("\nfunc ", world_return_start + 1)
	if world_open_start < 0 or world_open_end < 0 or world_return_start < 0 or world_return_end < 0:
		_fail("The World-to-Product Studio visibility lifecycle could not be inspected.")
		return
	var world_open_handler := game_source.substr(world_open_start, world_open_end - world_open_start)
	var world_return_handler := game_source.substr(world_return_start, world_return_end - world_return_start)
	if not world_open_handler.contains('call("set_world_controls_visible", false)') or not world_open_handler.contains("local_world_tool.hide()"):
		_fail("Opening Product Studio from World must hide the independent World CanvasLayer HUD.")
		return
	if not world_open_handler.contains("create_ui_layer.visible") or world_open_handler.contains("create_ui_layer.is_visible_in_tree"):
		_fail("World-to-Product Studio navigation must use the CanvasLayer visibility property, not a CanvasItem tree-visibility API.")
		return
	if not world_return_handler.contains('call("set_world_controls_visible", true)') or not world_return_handler.contains("local_world_tool.show()"):
		_fail("Returning from Product Studio must restore the World CanvasLayer HUD.")
		return
	var create_handler_start := game_source.find("func _on_create_category_pressed")
	var create_handler_end := game_source.find("\nfunc ", create_handler_start + 1)
	if create_handler_start < 0 or create_handler_end < 0:
		_fail("The Create-page category handler could not be inspected.")
		return
	var create_handler := game_source.substr(create_handler_start, create_handler_end - create_handler_start)
	if create_handler.contains("_show_os_creation_worksite") or create_handler.contains("_prepare_os_creation_worksite"):
		_fail("The Operating System card must not launch the deleted OS worksite.")
		return
	if not create_handler.contains("creation will be available here"):
		_fail("The Operating System card must remain as a dummy placeholder.")
		return

	var signal_state: Dictionary = {"back": 0, "categories": []}
	product_studio.back_requested.connect(func() -> void:
		signal_state["back"] = int(signal_state["back"]) + 1
	)
	product_studio.category_requested.connect(func(category: String) -> void:
		(signal_state["categories"]).append(category)
	)
	back_button.emit_signal("pressed")
	if int(signal_state["back"]) != 1:
		_fail("The authored Back button does not emit its navigation signal.")
		return

	for expected in EXPECTED_CATEGORIES:
		var card := grid.get_node_or_null(str(expected["node"])) as PanelContainer
		var button := product_studio.find_child(str(expected["button"]), true, false) as Button
		if card == null or button == null:
			_fail("The authored " + str(expected["category"]) + " card or button is missing.")
			return
		if button.focus_mode != Control.FOCUS_NONE or button.get_theme_stylebox("normal") == null:
			_fail("The " + str(expected["category"]) + " action is missing its authored styling or focus suppression.")
			return
		button.emit_signal("pressed")
		if (signal_state["categories"]).size() != EXPECTED_CATEGORIES.find(expected) + 1:
			_fail("The " + str(expected["category"]) + " button did not emit its category navigation signal.")
			return
		if str((signal_state["categories"])[EXPECTED_CATEGORIES.find(expected)]) != str(expected["category"]):
			_fail("The " + str(expected["category"]) + " button emitted the wrong category.")
			return

	product_studio.queue_free()
	await process_frame
	print("PRODUCT_STUDIO_SCENE_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("PRODUCT_STUDIO_SCENE_SMOKE_TEST: FAIL")
	quit(1)
