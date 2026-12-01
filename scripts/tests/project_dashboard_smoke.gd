extends SceneTree

const ProjectDashboardScene: PackedScene = preload("res://scenes/project_dashboard.tscn")

const EXPECTED_CATEGORIES := [
	"main_building",
	"hotels",
	"security_building",
	"utilities"
]

const EXPECTED_FENCE_DESIGNS := [
	"wooden",
	"concrete_block",
	"modern_steel",
	"premium_architectural"
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var dashboard := ProjectDashboardScene.instantiate() as Control
	if dashboard == null:
		_fail("The Project marketplace dashboard could not be instantiated.")
		return
	root.add_child(dashboard)
	var back_requests := [0]
	dashboard.back_requested.connect(func(): back_requests[0] += 1)
	await process_frame

	var page_vignette := dashboard.find_child("ProjectDevelopmentVignette", true, false) as ColorRect
	if page_vignette == null or page_vignette.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_fail("The Project marketplace must use the same non-interactive page vignette as Create and Research.")
		return
	if str(page_vignette.get_meta("shared_background_pattern", "")) != "create_research_photographic_vignette":
		_fail("The Project marketplace backdrop is missing the shared Create and Research background treatment.")
		return
	var vignette_material := page_vignette.material as ShaderMaterial
	if vignette_material == null or vignette_material.shader == null:
		_fail("The marketplace vignette must preserve the photographic scene background using the shared shader overlay.")
		return
	if not vignette_material.shader.code.contains("smoothstep(0.22, 0.88, length(p))") or not vignette_material.shader.code.contains("top_shade"):
		_fail("The marketplace vignette shader does not match the Create and Research edge and top shading.")
		return
	if dashboard.find_child("ProjectDevelopmentBackground", true, false) != null or dashboard.find_child("ProjectDevelopmentAtmosphere", true, false) != null:
		_fail("The Project marketplace must not cover the shared scene background with its former opaque background layers.")
		return

	if str(dashboard.get_meta("project_dashboard_version", "")) != "four_category_marketplace_stage_one":
		_fail("The Project dashboard is missing its four-category marketplace identity.")
		return
	if str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("The Project app did not open on the marketplace category page.")
		return
	if int(dashboard.get_meta("marketplace_category_count", 0)) != EXPECTED_CATEGORIES.size():
		_fail("The marketplace must report exactly four top-level categories.")
		return

	var category_grid := dashboard.find_child("ProjectCategoryGrid", true, false) as GridContainer
	if category_grid == null or category_grid.get_child_count() != EXPECTED_CATEGORIES.size():
		_fail("The Project marketplace must display all four approved categories.")
		return

	var top_bar := dashboard.find_child("ProjectDevelopmentTopBar", true, false) as HBoxContainer
	var top_back := dashboard.find_child("ProjectBackButton", true, false) as Button
	if top_bar == null or top_bar.alignment != BoxContainer.ALIGNMENT_END or top_bar.get_child_count() != 1 or top_back == null:
		_fail("The marketplace back control must match the right-aligned Create and Research page header.")
		return
	if category_grid.columns != 2:
		_fail("The marketplace categories must use the same two-column, four-card layout as Create and Research.")
		return
	for category_id in EXPECTED_CATEGORIES:
		var category := dashboard.find_child("ProjectCategory_" + category_id, true, false) as PanelContainer
		var open_button := dashboard.find_child("OpenProjectCategory_" + category_id + "Button", true, false) as Button
		if category == null or open_button == null:
			_fail("The marketplace is missing the " + category_id + " category or its browse control.")
			return
		if str(category.get_meta("marketplace_card_pattern", "")) != "create_research_four_card":
			_fail("The " + category_id + " card does not use the shared Create and Research visual pattern.")
			return
		var category_title := dashboard.find_child("ProjectCategoryTitle_" + category_id, true, false) as Label
		var category_description := dashboard.find_child("ProjectCategoryDescription_" + category_id, true, false) as Label
		var valid_button_text := open_button.text == "EXPLORE CATEGORY  ›" or open_button.text == "OPEN UTILITIES  ›"
		if category_title == null or category_description == null or not valid_button_text:
			_fail("The " + category_id + " card is missing its matching title, description or navigation button.")
			return

	var main_building_button := dashboard.find_child("OpenProjectCategory_main_buildingButton", true, false) as Button
	main_building_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "main_building":
		_fail("Selecting Main Building did not open its catalogue.")
		return
	if dashboard.find_child("MarketplaceEmptyState", true, false) == null:
		_fail("Main Building should show an empty catalogue until original building designs are added.")
		return
	if dashboard.find_child("UtilityFence3DPreview", true, false) != null:
		_fail("Fence assets must not appear in the Main Building category.")
		return
	if not _has_centered_marketplace_preview(dashboard, "MarketplaceEmpty3DPreview"):
		_fail("Main Building must use the centered worksite-style 3D preview stage.")
		return
	var empty_previous := dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	var empty_next := dashboard.find_child("MarketplaceNextButton", true, false) as Button
	if empty_previous == null or empty_next == null or not empty_previous.disabled or not empty_next.disabled:
		_fail("Empty building catalogues must retain the worksite arrow controls but disable them until designs exist.")
		return

	var back_button := dashboard.find_child("ProjectBackButton", true, false) as Button
	if back_button == null:
		_fail("The Project marketplace is missing its back control.")
		return
	back_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("The Main Building back control did not return to marketplace categories.")
		return

	var hotels_button := dashboard.find_child("OpenProjectCategory_hotelsButton", true, false) as Button
	hotels_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "hotels" or dashboard.find_child("MarketplaceEmptyState", true, false) == null:
		_fail("Hotels should open its own empty catalogue without placeholder buildings.")
		return
	if not _has_centered_marketplace_preview(dashboard, "MarketplaceEmpty3DPreview"):
		_fail("Hotels must use the same centered worksite-style 3D preview structure.")
		return
	back_button.emit_signal("pressed")
	await process_frame

	var security_button := dashboard.find_child("OpenProjectCategory_security_buildingButton", true, false) as Button
	security_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "security_building" or dashboard.find_child("MarketplaceEmptyState", true, false) == null:
		_fail("Security Building should open its own empty catalogue without placeholder buildings.")
		return
	if not _has_centered_marketplace_preview(dashboard, "MarketplaceEmpty3DPreview"):
		_fail("Security Building must use the same centered worksite-style 3D preview structure.")
		return
	back_button.emit_signal("pressed")
	await process_frame

	var utilities_button := dashboard.find_child("OpenProjectCategory_utilitiesButton", true, false) as Button
	if utilities_button == null:
		_fail("The Utilities category browse control is missing.")
		return
	utilities_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "utilities":
		_fail("Selecting Utilities did not open the utilities catalogue.")
		return

	if dashboard.find_child("UtilityFenceDesignToggles", true, false) != null:
		_fail("Utilities must use the worksite previous/next arrows instead of a row of fence toggles.")
		return

	var preview := dashboard.find_child("UtilityFence3DPreview", true, false) as SubViewportContainer
	if preview == null or not _has_valid_3d_preview(preview, "wooden"):
		_fail("Utilities must open with the existing wooden fence rendered in its own 3D preview.")
		return
	if not _has_centered_marketplace_preview(dashboard, "UtilityFence3DPreview"):
		_fail("The Utilities 3D fence preview must be centered inside the left 60% preview region, separate from the details panel.")
		return

	var previous_arrow := dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	var next_arrow := dashboard.find_child("MarketplaceNextButton", true, false) as Button
	if previous_arrow == null or next_arrow == null or previous_arrow.disabled or next_arrow.disabled:
		_fail("The Utilities marketplace must expose active previous and next worksite arrows.")
		return
	if not bool(dashboard.get_meta("marketplace_preview_centered", false)):
		_fail("The marketplace must record its centered preview layout.")
		return

	next_arrow.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_utilities_design_id", "")) != "concrete_block":
		_fail("The next arrow did not advance from the wooden fence to the concrete block design.")
		return
	preview = dashboard.find_child("UtilityFence3DPreview", true, false) as SubViewportContainer
	if preview == null or not _has_valid_3d_preview(preview, "concrete_block"):
		_fail("The next arrow did not replace the centered 3D preview with the concrete fence.")
		return

	previous_arrow = dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	previous_arrow.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_utilities_design_id", "")) != "wooden":
		_fail("The previous arrow did not return to the wooden fence design.")
		return

	next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
	next_arrow.emit_signal("pressed")
	await process_frame
	next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
	next_arrow.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_utilities_design_id", "")) != "modern_steel":
		_fail("Repeated next-arrow navigation did not reach the modern steel fence design.")
		return
	preview = dashboard.find_child("UtilityFence3DPreview", true, false) as SubViewportContainer
	if preview == null or not _has_valid_3d_preview(preview, "modern_steel"):
		_fail("The selected steel fence did not replace the centered 3D preview.")
		return

	previous_arrow = dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	previous_arrow.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_utilities_design_id", "")) != "concrete_block":
		_fail("The previous arrow did not select the concrete design before testing its upgrade.")
		return
	preview = dashboard.find_child("UtilityFence3DPreview", true, false) as SubViewportContainer
	if preview == null or not _has_valid_3d_preview(preview, "concrete_block"):
		_fail("The previous arrow did not restore the concrete fence 3D preview.")
		return

	var level_two_button := dashboard.find_child("SelectFenceUpgradeButton_02", true, false) as Button
	if level_two_button == null or level_two_button.disabled:
		_fail("The next available fence upgrade must remain selectable from Utilities.")
		return
	var cost_label := dashboard.find_child("FenceUpgradeCost_concrete_block", true, false) as Label
	if cost_label == null or cost_label.text != "FULL UPGRADE COST  $2,000,000":
		_fail("The concrete fence design must retain its full $2,000,000 upgrade price.")
		return

	var requested_upgrades: Array[Dictionary] = []
	dashboard.connect("fence_upgrade_requested", func(level: int, cost: int):
		requested_upgrades.append({"level": level, "cost": cost})
	)
	level_two_button.emit_signal("pressed")
	if requested_upgrades.size() != 1 or int(requested_upgrades[0].get("level", 0)) != 2 or int(requested_upgrades[0].get("cost", 0)) != 2000000:
		_fail("Selecting the concrete fence did not request the existing Level 2 fence upgrade.")
		return

	dashboard.call(
		"configure_fence_upgrade_state",
		1,
		{
			"level": 2,
			"cost": 2000000,
			"status": "upgrade_in_progress",
			"duration_days": 30,
			"construction_phase": "demolition",
			"construction_progress_percent": 12,
			"construction_days_remaining": 26.4,
			"started_at_game_date_unix": 1577836800.0,
			"completes_at_game_date_unix": 1580428800.0
		},
		898000000.0
	)
	await process_frame
	var pending_level_two_button := dashboard.find_child("SelectFenceUpgradeButton_02", true, false) as Button
	if pending_level_two_button == null or not pending_level_two_button.disabled or not pending_level_two_button.text.contains("CONSTRUCTION"):
		_fail("A paid fence upgrade must remain queued and must not allow a duplicate purchase.")
		return
	if int(dashboard.get_meta("current_fence_level", 0)) != 1:
		_fail("Recording an upgrade payment must not instantly change the installed fence level.")
		return

	back_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("The Utilities back control did not return to marketplace categories.")
		return
	back_button.emit_signal("pressed")
	await process_frame
	if back_requests[0] != 1:
		_fail("The Project back control did not request a return to the campus.")
		return

	print("PROJECT_DASHBOARD_SMOKE_TEST: PASS")
	dashboard.queue_free()
	await process_frame
	quit(0)


func _has_centered_marketplace_preview(dashboard: Control, preview_name: String) -> bool:
	var columns := dashboard.find_child("MarketplaceWorksiteColumns", true, false) as BoxContainer
	var preview_region := dashboard.find_child("MarketplacePreviewRegion", true, false) as Control
	var center := dashboard.find_child("MarketplacePreviewCenter", true, false) as CenterContainer
	var preview := dashboard.find_child(preview_name, true, false) as SubViewportContainer
	var details := dashboard.find_child("MarketplaceSelectionDetails", true, false) as PanelContainer
	var top_bar := dashboard.find_child("ProjectDevelopmentTopBar", true, false) as HBoxContainer
	var header := dashboard.find_child("MarketplaceWorksiteTitle", true, false) as Label
	if columns == null or preview_region == null or center == null or preview == null or details == null or top_bar == null or header == null:
		return false
	if preview_region.get_parent() != columns or details.get_parent() != columns:
		return false
	if center.get_parent() != preview_region or preview.get_parent() != center:
		return false
	if top_bar.get_child_count() != 3 or header.get_parent() != top_bar:
		return false
	var expected_title := str(dashboard.get_meta("active_category", "")).replace("_", " ").to_upper()
	if header.text != expected_title:
		return false
	if not bool(preview.get_meta("marketplace_centered_preview", false)):
		return false
	if not columns.vertical:
		if not is_equal_approx(preview_region.size_flags_stretch_ratio, 1.5):
			return false
		if not is_equal_approx(details.size_flags_stretch_ratio, 1.0):
			return false
		if str(dashboard.get_meta("marketplace_preview_layout", "")) != "60:40":
			return false
	return true

func _has_valid_3d_preview(container: SubViewportContainer, design_id: String) -> bool:
	if not bool(container.get_meta("actual_3d_preview", false)):
		return false
	if str(container.get_meta("fence_design_id", "")) != design_id:
		return false
	var viewport := container.get_child(0) as SubViewport
	if viewport == null or not viewport.own_world_3d:
		return false
	var model := viewport.find_child("FencePreviewModel_" + design_id, true, false) as Node3D
	if model == null or str(model.get_meta("fence_design_id", "")) != design_id:
		return false
	var mesh_nodes := model.find_children("*", "MeshInstance3D", true, false)
	return mesh_nodes.size() >= 8


func _fail(message: String) -> void:
	push_error(message)
	print("PROJECT_DASHBOARD_SMOKE_TEST: FAIL: " + message)
	quit(1)
