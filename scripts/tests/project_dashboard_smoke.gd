extends SceneTree

const ProjectDashboardScene: PackedScene = preload("res://scenes/project_dashboard.tscn")
const EXPECTED_GATES := ["standard", "modern", "premium", "high_security"]
const EXPECTED_FENCES := ["wooden", "concrete_block", "modern_steel", "premium_architectural"]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var dashboard := ProjectDashboardScene.instantiate() as Control
	if dashboard == null:
		_fail("The Project screen could not be instantiated.")
		return
	root.add_child(dashboard)
	var back_requests := [0]
	dashboard.back_requested.connect(func(): back_requests[0] += 1)
	await process_frame

	if str(dashboard.get_meta("project_dashboard_version", "")) != "campus_project_three_destinations_v2":
		_fail("The Project screen is not using the three-destination campus layout.")
		return
	if str(dashboard.get_meta("active_page", "")) != "projects" or int(dashboard.get_meta("marketplace_category_count", 0)) != 3:
		_fail("The Project screen must open on exactly three destinations.")
		return
	var category_grid := dashboard.find_child("ProjectCategoryGrid", true, false) as GridContainer
	if category_grid == null or category_grid.get_child_count() != 3:
		_fail("The Project home must contain only Building, Gates and Fence.")
		return
	var expected_columns := 3 if dashboard.get_viewport_rect().size.x >= dashboard.get_viewport_rect().size.y else 1
	if category_grid.columns != expected_columns:
		_fail("The three Project destinations must use the responsive landscape/portrait layout.")
		return

	for category_id in ["building", "gates", "fence"]:
		var card := dashboard.find_child("ProjectCategory_" + category_id, true, false) as PanelContainer
		var button := dashboard.find_child("OpenProjectCategory_" + category_id + "Button", true, false) as Button
		var title := dashboard.find_child("ProjectCategoryTitle_" + category_id, true, false) as Label
		if card == null or button == null or title == null:
			_fail("The " + category_id + " destination is missing its card, title or action.")
			return
		if str(card.get_meta("marketplace_card_pattern", "")) != "campus_project_three_destination_card":
			_fail("The " + category_id + " destination does not use the new Project card component.")
			return
	for obsolete_id in ["main_building", "hotels", "utilities"]:
		if dashboard.find_child("ProjectCategory_" + obsolete_id, true, false) != null:
			_fail("The obsolete " + obsolete_id + " Project destination must not remain.")
			return

	# Building opens the exact Worksite scene used by Test Factory.
	var building_button := dashboard.find_child("OpenProjectCategory_buildingButton", true, false) as Button
	building_button.emit_signal("pressed")
	await process_frame
	var worksite := dashboard.find_child("BuildingWorksite", true, false) as CanvasLayer
	if worksite == null or worksite.find_child("BuildingWorksiteScreen", true, false) == null:
		_fail("Building must open the shared Building Worksite scene.")
		return
	if not bool(worksite.get_meta("opened_from_project_dashboard", false)) or str(worksite.get_meta("shared_building_worksite_scene", "")) != "res://scenes/building_worksite.tscn":
		_fail("Campus Building must instantiate the same Worksite scene as Test Factory.")
		return
	var worksite_screen := worksite.find_child("BuildingWorksiteScreen", true, false) as Control
	if worksite_screen.theme == null or not bool(worksite_screen.get_meta("custom_worksite_theme_applied", false)):
		_fail("The shared Building Worksite must retain its custom theme.")
		return
	if int(worksite.get("selected_floor_count")) != 10 or int(worksite.get("selected_rooms_per_floor")) != 12:
		_fail("The campus Building Worksite must start with the Test Factory's default dimensions.")
		return
	if not bool(dashboard.get_meta("building_worksite_open", false)) or str(dashboard.get_meta("active_page", "")) != "building_worksite":
		_fail("The Project screen must track its active Building Worksite.")
		return

	var create_button := worksite.find_child("CreateBuildingButton", true, false) as Button
	if create_button == null:
		_fail("The shared Worksite is missing its Create Building action.")
		return
	create_button.emit_signal("pressed")
	await process_frame
	var captured_configuration: Dictionary = dashboard.get_meta("last_building_configuration", {})
	if captured_configuration.is_empty() or int(captured_configuration.get("floor_count", 0)) != 10 or int(captured_configuration.get("rooms_per_floor", 0)) != 12:
		_fail("Submitting the Building Worksite must capture its full configuration.")
		return
	if str(dashboard.get_meta("campus_building_creation_status", "")) != "awaiting_campus_construction_pipeline":
		_fail("A captured campus design must not be reported as a completed construction.")
		return
	var notice_modal := dashboard.find_child("ProjectDashboard_Confirm_Modal", true, false) as CanvasLayer
	if notice_modal != null:
		notice_modal.call("dismiss")
	await process_frame

	var worksite_back := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	if worksite_back == null:
		_fail("The shared Building Worksite is missing its Back control.")
		return
	worksite_back.emit_signal("pressed")
	await process_frame
	if bool(dashboard.get_meta("building_worksite_open", true)) or str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("Building Worksite Back must return to the three Project choices.")
		return

	# Gates contains only the four gate designs and keeps purchase routing.
	dashboard.call("configure_gate_purchase_state", "LAND-01", {}, {}, 1000000.0)
	var gates_button := dashboard.find_child("OpenProjectCategory_gatesButton", true, false) as Button
	gates_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "gates":
		_fail("The Gates destination did not open its dedicated page.")
		return
	var gate_designs: Array = dashboard.get("current_catalogue_designs")
	if gate_designs.size() != EXPECTED_GATES.size():
		_fail("Gates must contain exactly four designs, with no fence or Ground items.")
		return
	var gate_requests: Array[Dictionary] = []
	dashboard.gate_purchase_requested.connect(func(id: String, cost: int, days: int, plot_id: String):
		gate_requests.append({"id": id, "cost": cost, "days": days, "plot_id": plot_id})
	)
	for gate_index in range(EXPECTED_GATES.size()):
		var gate_id: String = EXPECTED_GATES[gate_index]
		if str(dashboard.get_meta("current_catalogue_design_id", "")) != gate_id or str(dashboard.get_meta("current_catalogue_design_type", "")) != "gate":
			_fail("Gates navigation selected the wrong design: " + gate_id)
			return
		var gate_preview := dashboard.find_child("GatesGate3DPreview", true, false) as SubViewportContainer
		if gate_preview == null or str(gate_preview.get_meta("gate_design_id", "")) != gate_id:
			_fail("The " + gate_id + " item must show its own gate preview.")
			return
		if dashboard.find_child("Fence3DPreview", true, false) != null:
			_fail("Fence previews must not appear on the Gates page.")
			return
		var gate_action := dashboard.find_child("SelectGatePurchaseButton_" + gate_id, true, false) as Button
		if gate_action == null or gate_action.disabled or gate_action.text != "PURCHASE GATE":
			_fail("The " + gate_id + " purchase action is missing or disabled.")
			return
		if gate_id == "standard":
			gate_action.emit_signal("pressed")
			if gate_requests.size() != 1 or str(gate_requests[0].get("id", "")) != "standard" or int(gate_requests[0].get("cost", 0)) != 10000 or int(gate_requests[0].get("days", 0)) != 15 or str(gate_requests[0].get("plot_id", "")) != "LAND-01":
				_fail("Standard Gate must preserve its exact price, installation duration and plot.")
				return
		if gate_index < EXPECTED_GATES.size() - 1:
			var next_gate := dashboard.find_child("MarketplaceNextButton", true, false) as Button
			next_gate.emit_signal("pressed")
			await process_frame

	dashboard.call(
		"configure_gate_purchase_state",
		"LAND-01",
		{},
		{"plot_id": "LAND-01", "design_id": "standard", "duration_days": 15, "construction_progress_percent": 25, "construction_days_remaining": 11.25},
		1000000.0
	)
	await process_frame
	var pending_gate := dashboard.find_child("SelectGatePurchaseButton_high_security", true, false) as Button
	if pending_gate == null or not pending_gate.disabled or not pending_gate.text.contains("IN PROGRESS"):
		_fail("A pending gate installation must continue to block duplicate purchases.")
		return
	var page_back := dashboard.find_child("ProjectBackButton", true, false) as Button
	page_back.emit_signal("pressed")
	await process_frame

	# Fence contains only the four fence tiers and keeps sequential upgrades.
	dashboard.call("configure_fence_upgrade_state", 1, {}, 9000000.0)
	var fence_button := dashboard.find_child("OpenProjectCategory_fenceButton", true, false) as Button
	fence_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "fence":
		_fail("The Fence destination did not open its dedicated page.")
		return
	var fence_designs: Array = dashboard.get("current_catalogue_designs")
	if fence_designs.size() != EXPECTED_FENCES.size():
		_fail("Fence must contain exactly four fence designs, with no gate or Ground items.")
		return
	for fence_index in range(EXPECTED_FENCES.size()):
		var fence_id: String = EXPECTED_FENCES[fence_index]
		if str(dashboard.get_meta("current_catalogue_design_id", "")) != fence_id or str(dashboard.get_meta("current_catalogue_design_type", "")) != "fence":
			_fail("Fence navigation selected the wrong design: " + fence_id)
			return
		var fence_preview := dashboard.find_child("Fence3DPreview", true, false) as SubViewportContainer
		if fence_preview == null or str(fence_preview.get_meta("fence_design_id", "")) != fence_id:
			_fail("The " + fence_id + " item must show its own fence preview.")
			return
		if dashboard.find_child("GatesGate3DPreview", true, false) != null:
			_fail("Gate previews must not appear on the Fence page.")
			return
		if fence_index < EXPECTED_FENCES.size() - 1:
			var next_fence := dashboard.find_child("MarketplaceNextButton", true, false) as Button
			next_fence.emit_signal("pressed")
			await process_frame

	var previous_fence := dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	previous_fence.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_catalogue_design_id", "")) != "modern_steel":
		_fail("Fence previous navigation must remain within the fence catalogue.")
		return
	previous_fence = dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	previous_fence.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("current_catalogue_design_id", "")) != "concrete_block":
		_fail("Fence previous navigation did not select the concrete Level 2 design.")
		return

	var fence_requests: Array[Dictionary] = []
	dashboard.fence_upgrade_requested.connect(func(level: int, cost: int):
		fence_requests.append({"level": level, "cost": cost})
	)
	var level_two_action := dashboard.find_child("SelectFenceUpgradeButton_02", true, false) as Button
	if level_two_action == null or level_two_action.disabled:
		_fail("Concrete Level 2 must remain the next available Fence upgrade.")
		return
	level_two_action.emit_signal("pressed")
	if fence_requests.size() != 1 or int(fence_requests[0].get("level", 0)) != 2 or int(fence_requests[0].get("cost", 0)) != 2000000:
		_fail("Concrete Fence must emit the existing Level 2 upgrade request.")
		return

	dashboard.call(
		"configure_fence_upgrade_state",
		1,
		{"level": 2, "cost": 2000000, "status": "upgrade_in_progress", "duration_days": 30, "construction_phase": "demolition", "construction_progress_percent": 12, "construction_days_remaining": 26.4},
		9000000.0
	)
	await process_frame
	var pending_fence := dashboard.find_child("SelectFenceUpgradeButton_02", true, false) as Button
	if pending_fence == null or not pending_fence.disabled or not pending_fence.text.contains("CONSTRUCTION"):
		_fail("A pending Fence upgrade must continue to block duplicate requests.")
		return

	page_back = dashboard.find_child("ProjectBackButton", true, false) as Button
	page_back.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("Fence Back must return to the three Project destinations.")
		return
	page_back.emit_signal("pressed")
	await process_frame
	if back_requests[0] != 1:
		_fail("Project Back must request a return to the campus.")
		return

	print("PROJECT_DASHBOARD_SMOKE_TEST: PASS")
	dashboard.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("[ProjectDashboardSmoke] " + message)
	print("PROJECT_DASHBOARD_SMOKE_TEST: FAIL")
	quit(1)
