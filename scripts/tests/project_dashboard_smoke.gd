extends SceneTree

const ProjectDashboardScene: PackedScene = preload("res://scenes/project_dashboard.tscn")
const SecurityBuildingAssetsScript = preload("res://scripts/world/security_building_assets.gd")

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
	var empty_preview := dashboard.find_child("MarketplaceEmpty3DPreview", true, false) as SubViewportContainer
	if empty_preview == null or empty_preview.get_child_count() != 1:
		_fail("The building preview must remain an isolated 3D viewport without showroom scenery.")
		return
	var empty_viewport := empty_preview.get_child(0) as SubViewport
	if empty_viewport == null or not empty_viewport.transparent_bg:
		_fail("The building preview must share the page background through a transparent 3D viewport.")
		return
	if empty_preview.find_child("MarketplaceShowroomFloor", true, false) != null or empty_preview.find_child("MarketplaceEmptyDisplayPlinth", true, false) != null:
		_fail("The empty building preview must not add a floor, plinth or showroom scenery.")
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

	dashboard.call("configure_security_building_state", "LAND-01", {}, {}, 900000000.0)
	var security_button := dashboard.find_child("OpenProjectCategory_security_buildingButton", true, false) as Button
	security_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "security_building" or dashboard.find_child("MarketplaceEmptyState", true, false) != null:
		_fail("Security Building should open the populated six-design catalogue, not an empty placeholder.")
		return
	if int(dashboard.get_meta("marketplace_design_count", 0)) != 6 or int(dashboard.get_meta("security_building_catalogue_count", 0)) != 6:
		_fail("Security Building must expose all six approved independent designs.")
		return
	if not _has_centered_marketplace_preview(dashboard, "SecurityBuilding3DPreview"):
		_fail("Security Building must use the same centered worksite preview layout as the other catalogues.")
		return
	var security_preview := dashboard.find_child("SecurityBuilding3DPreview", true, false) as SubViewportContainer
	if security_preview == null or not _has_valid_security_building_preview(security_preview, "standard_security_post"):
		_fail("The Standard Security Post must preview as a detailed walk-in 3D building with an interior and physical collision.")
		return
	var security_designs := SecurityBuildingAssetsScript.get_designs()
	var expected_security := [
		{"id":"standard_security_post","price":8000000,"days":25},
		{"id":"modern_security_post","price":15000000,"days":35},
		{"id":"executive_security_building","price":28000000,"days":45},
		{"id":"high_security_facility","price":45000000,"days":60},
		{"id":"advanced_surveillance_centre","price":65000000,"days":75},
		{"id":"command_control_centre","price":95000000,"days":90}
	]
	if security_designs.size() != expected_security.size():
		_fail("The security building library must contain exactly six original designs.")
		return
	for design_index in range(expected_security.size()):
		var design: Dictionary = security_designs[design_index]
		if str(design.get("id", "")) != str(expected_security[design_index]["id"]) or int(design.get("price", -1)) != int(expected_security[design_index]["price"]) or int(design.get("duration_days", -1)) != int(expected_security[design_index]["days"]):
			_fail("Security Building design %d does not match its approved price and construction duration." % (design_index + 1))
			return
	var security_cost_label := dashboard.find_child("SecurityBuildingCost_standard_security_post", true, false) as Label
	var security_purchase_button := dashboard.find_child("SelectSecurityBuildingButton_standard_security_post", true, false) as Button
	if security_cost_label == null or not security_cost_label.text.contains("$8,000,000") or not security_cost_label.text.contains("25 DAYS"):
		_fail("The Standard Security Post must display its $8,000,000 price and 25-day construction schedule.")
		return
	if security_purchase_button == null or security_purchase_button.disabled:
		_fail("The Standard Security Post must be purchasable when the plot is free and the company can afford it.")
		return
	var security_purchase_requests: Array[Dictionary] = []
	dashboard.connect("security_building_purchase_requested", func(design_id: String, cost: int, duration_days: int, plot_id: String):
		security_purchase_requests.append({"id":design_id,"cost":cost,"days":duration_days,"plot_id":plot_id})
	)
	security_purchase_button.emit_signal("pressed")
	if security_purchase_requests.size() != 1 or str(security_purchase_requests[0].get("id", "")) != "standard_security_post" or int(security_purchase_requests[0].get("cost", 0)) != 8000000 or int(security_purchase_requests[0].get("days", 0)) != 25 or str(security_purchase_requests[0].get("plot_id", "")) != "LAND-01":
		_fail("Purchasing the Standard Security Post must emit the correct design, price, duration and active plot.")
		return
	dashboard.call("configure_security_building_state", "LAND-01", {}, {
		"plot_id":"LAND-01",
		"design_id":"standard_security_post",
		"construction_progress_percent":43,
		"construction_days_remaining":14.25,
		"duration_days":25
	}, 892000000.0)
	await process_frame
	security_cost_label = dashboard.find_child("SecurityBuildingCost_standard_security_post", true, false) as Label
	security_purchase_button = dashboard.find_child("SelectSecurityBuildingButton_standard_security_post", true, false) as Button
	if security_cost_label == null or not security_cost_label.text.contains("43%") or not security_purchase_button.disabled or not security_purchase_button.text.contains("CONSTRUCTION"):
		_fail("A pending Security Building must show saved construction progress and prevent duplicate purchases.")
		return
	dashboard.call("configure_security_building_state", "LAND-01", {"LAND-01":"standard_security_post"}, {}, 892000000.0)
	await process_frame
	security_cost_label = dashboard.find_child("SecurityBuildingCost_standard_security_post", true, false) as Label
	security_purchase_button = dashboard.find_child("SelectSecurityBuildingButton_standard_security_post", true, false) as Button
	if security_cost_label == null or not security_cost_label.text.contains("ALREADY INSTALLED") or security_purchase_button == null or not security_purchase_button.disabled:
		_fail("A completed Security Building must remain recorded on its plot and block a duplicate installation.")
		return
	var security_next_arrow := dashboard.find_child("MarketplaceNextButton", true, false) as Button
	security_next_arrow.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_security_design_id", "")) != "modern_security_post":
		_fail("The Security Building marketplace arrows must navigate independently through all six building designs.")
		return
	security_preview = dashboard.find_child("SecurityBuilding3DPreview", true, false) as SubViewportContainer
	if security_preview == null or not _has_valid_security_building_preview(security_preview, "modern_security_post"):
		_fail("Selecting the Modern Security Post must replace the 3D preview with the correct building model.")
		return
	back_button = dashboard.find_child("ProjectBackButton", true, false) as Button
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
	if str(dashboard.get_meta("marketplace_navigation", "")) != "bottom_edge_previous_next_glass_arrows":
		_fail("Project navigation must stay docked to the bottom edges of the full worksite page.")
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

	if int(dashboard.get_meta("gate_catalogue_count", 0)) != 4:
		_fail("Utilities must expose four separate owned-plot gate designs.")
		return
	var expected_gates := [
		{"id":"standard","price":10000,"days":15},
		{"id":"modern","price":15000,"days":20},
		{"id":"premium","price":24000,"days":25},
		{"id":"high_security","price":35000,"days":30}
	]
	var gate_purchase_requests: Array[Dictionary] = []
	dashboard.connect("gate_purchase_requested", func(design_id: String, cost: int, duration_days: int, plot_id: String):
		gate_purchase_requests.append({"id":design_id,"cost":cost,"days":duration_days,"plot_id":plot_id})
	)
	# The concrete fence is selected. Three next-arrow presses reach the first
	# gate without changing the ordering of the four legacy fence entries.
	for _step in range(3):
		next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
		next_arrow.emit_signal("pressed")
		await process_frame
	for expected_gate in expected_gates:
		var gate_id := str(expected_gate["id"])
		if str(dashboard.get_meta("current_utilities_design_id", "")) != gate_id or str(dashboard.get_meta("current_utilities_design_type", "")) != "gate":
			_fail("Utilities gate navigation did not select the expected " + gate_id + " design.")
			return
		var gate_preview := dashboard.find_child("UtilityGate3DPreview", true, false) as SubViewportContainer
		if gate_preview == null or not _has_valid_gate_3d_preview(gate_preview, gate_id):
			_fail("The " + gate_id + " product does not render its own original 3D entrance-gate preview.")
			return
		var gate_cost_label := dashboard.find_child("GatePurchaseCost_" + gate_id, true, false) as Label
		if gate_cost_label == null or not gate_cost_label.text.contains(_format_test_cost(int(expected_gate["price"]))) or not gate_cost_label.text.contains("%d DAYS" % int(expected_gate["days"])):
			_fail("The " + gate_id + " gate must display its approved purchase price and installation days.")
			return
		var gate_button := dashboard.find_child("SelectGatePurchaseButton_" + gate_id, true, false) as Button
		if gate_button == null or gate_button.disabled or gate_button.text != "PURCHASE GATE":
			_fail("The " + gate_id + " gate must have an active purchase control when no gate installation is pending.")
			return
		if gate_id == "standard":
			gate_button.emit_signal("pressed")
			if gate_purchase_requests.size() != 1 or str(gate_purchase_requests[0].get("id", "")) != "standard" or int(gate_purchase_requests[0].get("cost", 0)) != 10000 or int(gate_purchase_requests[0].get("days", 0)) != 15 or str(gate_purchase_requests[0].get("plot_id", "")) != "LAND-01":
				_fail("The Standard Gate purchase action did not emit its exact price, schedule and active plot.")
				return
		if gate_id != "high_security":
			next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
			next_arrow.emit_signal("pressed")
			await process_frame

	dashboard.call(
		"configure_gate_purchase_state",
		"LAND-01",
		{},
		{"plot_id":"LAND-01","design_id":"standard","duration_days":15,"construction_progress_percent":25,"construction_days_remaining":11.25},
		899990000.0
	)
	await process_frame
	var pending_gate_button := dashboard.find_child("SelectGatePurchaseButton_high_security", true, false) as Button
	var pending_gate_cost := dashboard.find_child("GatePurchaseCost_high_security", true, false) as Label
	if pending_gate_button == null or not pending_gate_button.disabled or not pending_gate_button.text.contains("IN PROGRESS"):
		_fail("A pending installation must block a second gate purchase on the same plot.")
		return
	if pending_gate_cost == null or not pending_gate_cost.text.contains("25%") or not pending_gate_cost.text.contains("11.3 DAYS"):
		_fail("The Utilities gate catalogue must display live installation progress and remaining days.")
		return

	if int(dashboard.get_meta("ground_catalogue_count", 0)) != 4:
		_fail("Utilities must expose exactly four independent Ground finishes.")
		return
	var expected_grounds := [
		{"id":"natural_grass","price":0,"days":0},
		{"id":"concrete_ground","price":10000000,"days":60},
		{"id":"asphalt_ground","price":14500000,"days":65},
		{"id":"interlock_tiles","price":20000000,"days":70}
	]
	var ground_purchase_requests: Array[Dictionary] = []
	dashboard.connect("ground_upgrade_requested", func(ground_id: String, cost: int, duration_days: int, plot_id: String):
		ground_purchase_requests.append({"id":ground_id,"cost":cost,"days":duration_days,"plot_id":plot_id})
	)
	dashboard.call(
		"configure_ground_upgrade_state",
		"LAND-01",
		[{"id":"LAND-01","ground_type":"natural_grass"}],
		{},
		899990000.0
	)
	await process_frame
	# The four Ground options follow the four fences and four gates.
	next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
	next_arrow.emit_signal("pressed")
	await process_frame
	for ground_index in range(expected_grounds.size()):
		var expected_ground: Dictionary = expected_grounds[ground_index]
		var ground_id := str(expected_ground["id"])
		if str(dashboard.get_meta("current_utilities_design_id", "")) != ground_id or str(dashboard.get_meta("current_utilities_design_type", "")) != "ground":
			_fail("Utilities Ground navigation did not select " + ground_id + " in the expected catalogue position.")
			return
		var ground_preview := dashboard.find_child("UtilityGround3DPreview", true, false) as SubViewportContainer
		if ground_preview == null or not _has_valid_ground_3d_preview(ground_preview, ground_id):
			_fail("The " + ground_id + " item does not display its own 3D ground surface.")
			return
		var ground_cost_label := dashboard.find_child("GroundUpgradeCost_" + ground_id, true, false) as Label
		var expected_ground_price_text := "$0" if int(expected_ground["price"]) == 0 else _format_test_cost(int(expected_ground["price"]))
		if ground_cost_label == null or not ground_cost_label.text.contains(expected_ground_price_text):
			_fail("The " + ground_id + " item must display its exact approved price.")
			return
		if int(expected_ground["days"]) > 0 and not ground_cost_label.text.contains("%d DAYS" % int(expected_ground["days"])):
			_fail("The " + ground_id + " item must display its approved construction duration.")
			return
		if int(expected_ground["days"]) == 0 and not ground_cost_label.text.contains("INSTANT"):
			_fail("Natural Grass must be listed as an instant restoration.")
			return
		var ground_button := dashboard.find_child("SelectGroundUpgradeButton_" + ground_id, true, false) as Button
		if ground_button == null:
			_fail("The " + ground_id + " item is missing its own Ground action.")
			return
		if ground_id == "natural_grass":
			if not ground_button.disabled or ground_button.text != "CURRENT PLOT GROUND":
				_fail("Natural Grass must be marked as the current surface on a grass plot.")
				return
		else:
			if ground_button.disabled or ground_button.text != "UPGRADE GROUND":
				_fail("The " + ground_id + " upgrade action should be available when it is not installed.")
				return
			ground_button.emit_signal("pressed")
			await process_frame
		if ground_index < expected_grounds.size() - 1:
			next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
			next_arrow.emit_signal("pressed")
			await process_frame

	if ground_purchase_requests.size() != 3:
		_fail("The three paid Ground items must each emit one commissioning request.")
		return
	var expected_paid_requests := [
		{"id":"concrete_ground","cost":10000000,"days":60},
		{"id":"asphalt_ground","cost":14500000,"days":65},
		{"id":"interlock_tiles","cost":20000000,"days":70}
	]
	for request_index in range(expected_paid_requests.size()):
		var actual_request: Dictionary = ground_purchase_requests[request_index]
		var expected_request: Dictionary = expected_paid_requests[request_index]
		if str(actual_request.get("id", "")) != str(expected_request["id"]) or int(actual_request.get("cost", -1)) != int(expected_request["cost"]) or int(actual_request.get("days", -1)) != int(expected_request["days"]) or str(actual_request.get("plot_id", "")) != "LAND-01":
			_fail("A Ground purchase request did not emit its exact design, price, duration and selected plot.")
			return

	# Verify that Natural Grass can be selected as a free restoration from a paved plot.
	dashboard.call(
		"configure_ground_upgrade_state",
		"LAND-01",
		[{"id":"LAND-01","ground_type":"interlock_tiles"}],
		{},
		899990000.0
	)
	await process_frame
	for _step in range(3):
		previous_arrow = dashboard.find_child("MarketplacePreviousButton", true, false) as Button
		previous_arrow.emit_signal("pressed")
		await process_frame
	var grass_restore_button := dashboard.find_child("SelectGroundUpgradeButton_natural_grass", true, false) as Button
	if grass_restore_button == null or grass_restore_button.disabled or grass_restore_button.text != "RESTORE NATURAL GRASS":
		_fail("Natural Grass must be available as a free restoration when a plot has a different finish.")
		return
	grass_restore_button.emit_signal("pressed")
	await process_frame
	var grass_request: Dictionary = ground_purchase_requests.back()
	if str(grass_request.get("id", "")) != "natural_grass" or int(grass_request.get("cost", -1)) != 0 or int(grass_request.get("days", -1)) != 0:
		_fail("Natural Grass restoration must emit a zero-cost, instant request.")
		return

	# A pending Ground project must show progress and block a duplicate job.
	dashboard.call(
		"configure_ground_upgrade_state",
		"LAND-01",
		[{"id":"LAND-01","ground_type":"natural_grass"}],
		{"plot_id":"LAND-01","ground_id":"concrete_ground","duration_days":60,"construction_progress_percent":40,"construction_days_remaining":36.0},
		889990000.0
	)
	await process_frame
	next_arrow = dashboard.find_child("MarketplaceNextButton", true, false) as Button
	next_arrow.emit_signal("pressed")
	await process_frame
	var pending_ground_button := dashboard.find_child("SelectGroundUpgradeButton_concrete_ground", true, false) as Button
	var pending_ground_cost := dashboard.find_child("GroundUpgradeCost_concrete_ground", true, false) as Label
	if pending_ground_button == null or not pending_ground_button.disabled or not pending_ground_button.text.contains("IN PROGRESS"):
		_fail("A pending Ground installation must block a duplicate Ground purchase.")
		return
	if pending_ground_cost == null or not pending_ground_cost.text.contains("40%") or not pending_ground_cost.text.contains("36.0 DAYS"):
		_fail("The Utilities Ground catalogue must display live progress and remaining construction days.")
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
	var back := dashboard.find_child("ProjectBackButton", true, false) as Button
	var header_spacer := dashboard.find_child("MarketplaceHeaderBalanceSpacer", true, false) as Control
	var canvas := dashboard.find_child("MarketplaceWorksiteCanvas", true, false) as Control
	var navigation := dashboard.find_child("MarketplaceWorksiteNavigation", true, false) as HBoxContainer
	var previous := dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	var next := dashboard.find_child("MarketplaceNextButton", true, false) as Button
	var counter := dashboard.find_child("MarketplaceSelectionCounter", true, false) as Label
	if columns == null or preview_region == null or center == null or preview == null or details == null or top_bar == null or header == null:
		return false
	if back == null or header_spacer == null or canvas == null or navigation == null or previous == null or next == null or counter == null:
		return false
	if preview_region.get_parent() != columns or details.get_parent() != columns:
		return false
	if center.get_parent() != preview_region or preview.get_parent() != center:
		return false
	if top_bar.get_child_count() != 3 or top_bar.get_child(0) != back or top_bar.get_child(1) != header_spacer or top_bar.get_child(2) != header:
		return false
	if header.horizontal_alignment != HORIZONTAL_ALIGNMENT_RIGHT:
		return false
	if (header_spacer.size_flags_horizontal & Control.SIZE_EXPAND) == 0:
		return false
	if navigation.get_parent() != canvas or previous.get_parent() != navigation or next.get_parent() != navigation or counter.get_parent() != navigation:
		return false
	if navigation.get_child_count() != 5 or navigation.get_child(0) != previous or navigation.get_child(2) != counter or navigation.get_child(4) != next:
		return false
	if not is_equal_approx(navigation.anchor_left, 0.0) or not is_equal_approx(navigation.anchor_right, 1.0):
		return false
	if not is_equal_approx(navigation.anchor_top, 1.0) or not is_equal_approx(navigation.anchor_bottom, 1.0):
		return false
	if not is_equal_approx(navigation.offset_left, 0.0) or not is_equal_approx(navigation.offset_right, 0.0):
		return false
	if not is_equal_approx(navigation.offset_top, -58.0):
		return false
	if not bool(details.get_meta("shared_background_no_card", false)):
		return false
	var details_style := details.get_theme_stylebox("panel") as StyleBoxFlat
	if details_style == null or details_style.bg_color.a > 0.001 or details_style.border_color.a > 0.001:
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

func _format_test_cost(value: int) -> String:
	var digits := str(maxi(value, 0))
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits.substr(index, 1)
	return "$" + formatted


func _has_valid_ground_3d_preview(container: SubViewportContainer, design_id: String) -> bool:
	if not bool(container.get_meta("actual_3d_preview", false)) or str(container.get_meta("ground_design_id", "")) != design_id:
		return false
	var viewport := container.get_child(0) as SubViewport
	if viewport == null or not viewport.own_world_3d or not viewport.transparent_bg:
		return false
	var model := viewport.find_child("GroundPreviewModel_" + design_id, true, false) as Node3D
	if model == null or str(model.get_meta("ground_design_id", "")) != design_id:
		return false
	var surface := model.find_child("GroundPreviewSurface_" + design_id, true, false) as MeshInstance3D
	if surface == null or surface.mesh == null:
		return false
	var material := surface.material_override as StandardMaterial3D
	return material != null and material.albedo_texture != null


func _has_valid_gate_3d_preview(container: SubViewportContainer, design_id: String) -> bool:
	if not bool(container.get_meta("actual_3d_preview", false)) or str(container.get_meta("gate_design_id", "")) != design_id:
		return false
	var viewport := container.get_child(0) as SubViewport
	if viewport == null or not viewport.own_world_3d or not viewport.transparent_bg:
		return false
	var model := viewport.find_child("GatePreviewModel_" + design_id, true, false) as Node3D
	if model == null or str(model.get_meta("gate_design_id", "")) != design_id:
		return false
	var gate_model := model.find_child("GateModel_" + design_id, true, false) as Node3D
	if gate_model == null:
		return false
	return gate_model.find_children("*", "MeshInstance3D", true, false).size() >= 20


func _has_valid_security_building_preview(container: SubViewportContainer, design_id: String) -> bool:
	if not bool(container.get_meta("actual_3d_preview", false)) or not bool(container.get_meta("actual_walk_in_building", false)) or str(container.get_meta("security_building_design_id", "")) != design_id:
		return false
	var viewport := container.get_child(0) as SubViewport
	if viewport == null or not viewport.own_world_3d or not viewport.transparent_bg:
		return false
	var model := viewport.find_child("SecurityBuildingPreviewModel", true, false) as Node3D
	if model == null or str(model.get_meta("security_building_design_id", "")) != design_id:
		return false
	if not bool(model.get_meta("actual_walk_in_building", false)):
		return false

	var floor_collision: CollisionShape3D = null
	var is_legacy_standard_post := design_id == "standard_security_post"
	if is_legacy_standard_post:
		var floor_body := model.find_child("InteriorFloor_CollisionBody", true, false) as StaticBody3D
		floor_collision = floor_body.get_node_or_null("InteriorFloor_Collision") as CollisionShape3D if floor_body != null else null
	else:
		var foundation_stage := model.get_node_or_null("Stage_Foundations") as Node3D
		var foundation_body := foundation_stage.get_node_or_null("SharedCollisionBody") as StaticBody3D if foundation_stage != null else null
		floor_collision = foundation_body.get_node_or_null("InteriorFloor_Collision") as CollisionShape3D if foundation_body != null else null
	if floor_collision == null or not (floor_collision.shape is BoxShape3D):
		return false

	var mesh_nodes := model.find_children("*", "MeshInstance3D", true, false)
	var collision_bodies := model.find_children("*", "StaticBody3D", true, false)
	if is_legacy_standard_post:
		var hinge := model.find_child("DoorHinge", true, false) as Node3D
		var door_leaf := model.find_child("DoorLeaf", true, false) as AnimatableBody3D
		var door_collision := door_leaf.get_node_or_null("DoorCollision") as CollisionShape3D if is_instance_valid(door_leaf) else null
		return (
			float(model.get_meta("doorway_clear_width_metres", 0.0)) >= 0.90
			and model.find_child("OpenDoorFrameLeft", true, false) != null
			and is_instance_valid(hinge)
			and is_instance_valid(door_collision)
			and collision_bodies.size() >= 8
			and mesh_nodes.size() >= 24
			and mesh_nodes.size() < 55
		)

	if float(model.get_meta("doorway_clear_width_metres", 0.0)) < 1.5:
		return false
	if model.find_child("OpenDoorFrameLeft", true, false) == null:
		return false
	var glazing_collision := model.find_child("GlazedWindow_Collision", true, false) as CollisionShape3D
	var shared_collision_bodies := model.find_children("SharedCollisionBody", "StaticBody3D", true, false)
	return (
		glazing_collision != null
		and glazing_collision.shape is BoxShape3D
		and collision_bodies.size() >= 4
		and collision_bodies.size() <= 8
		and shared_collision_bodies.size() >= 4
		and mesh_nodes.size() >= 45
	)

func _has_valid_3d_preview(container: SubViewportContainer, design_id: String) -> bool:
	if not bool(container.get_meta("actual_3d_preview", false)):
		return false
	if str(container.get_meta("fence_design_id", "")) != design_id:
		return false
	var viewport := container.get_child(0) as SubViewport
	if viewport == null or not viewport.own_world_3d or not viewport.transparent_bg:
		return false
	var environment_nodes := viewport.find_children("*", "WorldEnvironment", true, false)
	if environment_nodes.is_empty():
		return false
	var environment_node := environment_nodes[0] as WorldEnvironment
	if environment_node == null or environment_node.environment == null or environment_node.environment.background_mode != Environment.BG_COLOR or environment_node.environment.background_color.a > 0.001:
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
