extends SceneTree

const ProjectDashboardScene: PackedScene = preload("res://scenes/project_dashboard.tscn")
const BuildingCostEngineScript = preload("res://scripts/world/building_cost_engine.gd")
const EXPECTED_GATES := ["standard", "modern", "premium", "high_security"]
const EXPECTED_GATE_NAMES := ["Standard", "Premium", "Luxury", "Elite"]
const EXPECTED_FENCES := ["wooden", "concrete_block", "modern_steel", "premium_architectural"]
const EXPECTED_GROUNDS := ["natural_grass", "concrete_ground", "asphalt_ground", "interlock_tiles"]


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

	if str(dashboard.get_meta("project_dashboard_version", "")) != "campus_project_four_destinations_authored_scene_v4":
		_fail("The Project screen is not using the four-destination campus layout.")
		return
	if str(dashboard.get_meta("active_page", "")) != "projects" or int(dashboard.get_meta("marketplace_category_count", 0)) != 4:
		_fail("The Project screen must open on exactly four destinations.")
		return
	var category_grid := dashboard.find_child("ProjectCategoryGrid", true, false) as GridContainer
	if category_grid == null or category_grid.get_child_count() != 4:
		_fail("The Project home must contain Building, Gates, Fence and Ground.")
		return
	var expected_columns := 2 if dashboard.get_viewport_rect().size.x >= 360.0 else 1
	if category_grid.columns != expected_columns:
		_fail("The four Project destinations must use the responsive two-column mobile layout.")
		return

	var category_nodes := {
		"building": "ProjectCategoryBuilding",
		"gates": "ProjectCategoryGates",
		"fence": "ProjectCategoryFence",
		"ground": "ProjectCategoryGround"
	}
	var category_buttons := {
		"building": "OpenBuildingWorksiteButton",
		"gates": "OpenGatesWorksiteButton",
		"fence": "OpenFenceWorksiteButton",
		"ground": "OpenGroundWorksiteButton"
	}
	var category_titles := {
		"building": "BuildingTitle",
		"gates": "GatesTitle",
		"fence": "FenceTitle",
		"ground": "GroundTitle"
	}
	for category_id in ["building", "gates", "fence", "ground"]:
		var card := dashboard.find_child(str(category_nodes[category_id]), true, false) as PanelContainer
		var button := dashboard.find_child(str(category_buttons[category_id]), true, false) as Button
		var title := dashboard.find_child(str(category_titles[category_id]), true, false) as Label
		if card == null or button == null or title == null:
			_fail("The " + category_id + " destination is missing its authored card, title or action.")
			return
	for obsolete_name in ["ProjectCategoryMainBuilding", "ProjectCategoryHotels", "ProjectCategoryUtilities"]:
		if dashboard.find_child(obsolete_name, true, false) != null:
			_fail("The obsolete " + obsolete_name + " Project destination must not remain.")
			return

	# Building opens the exact Worksite scene used by Test Factory.
	var building_button := dashboard.find_child("OpenBuildingWorksiteButton", true, false) as Button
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
	var live_cost_label := worksite.find_child("BuildingPreviewLiveCost", true, false) as Label
	var initial_cost_breakdown := BuildingCostEngineScript.get_building_total_cost_breakdown(worksite.call("_get_building_preview_configuration"))
	if live_cost_label == null or int(worksite.get_meta("building_total_cost", -1)) != int(initial_cost_breakdown.get("total", -2)) or not live_cost_label.text.contains("$"):
		_fail("The 3D preview must show the complete live building cost calculated from the current Worksite configuration.")
		return
	var initial_live_cost := int(worksite.get_meta("building_total_cost", -1))
	worksite.set("building_width_metres", 50.0)
	worksite.call("_update_floor_count_display")
	var updated_cost_breakdown := BuildingCostEngineScript.get_building_total_cost_breakdown(worksite.call("_get_building_preview_configuration"))
	if int(worksite.get_meta("building_total_cost", -1)) != int(updated_cost_breakdown.get("total", -2)) or int(worksite.get_meta("building_total_cost", -1)) == initial_live_cost:
		_fail("Changing a building dimension must immediately update the live total inside the 3D preview.")
		return
	if not bool(dashboard.get_meta("building_worksite_open", false)) or str(dashboard.get_meta("active_page", "")) != "building_worksite":
		_fail("The Project screen must track its active Building Worksite.")
		return

	var worksite_back := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	var worksite_frame := worksite.find_child("BuildingWorksiteFrame", true, false) as MarginContainer
	if worksite_back == null or worksite_frame == null or worksite_frame.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_fail("The shared Building Worksite must expose a touch-accessible Back control above a non-blocking content frame.")
		return
	worksite_back.pressed.emit()
	await process_frame
	if dashboard.find_child("BuildingWorksite", true, false) != null or bool(dashboard.get_meta("building_worksite_open", true)) or str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("Pressing Building Worksite Back must close the overlay and restore the Project choices.")
		return
	dashboard.call("_open_building_worksite")
	await process_frame
	worksite = dashboard.find_child("BuildingWorksite", true, false) as CanvasLayer
	if worksite == null:
		_fail("The Building Worksite must be reopenable after using Back.")
		return

	var emitted_building_configurations: Array[Dictionary] = []
	dashboard.connect("building_creation_requested", func(configuration: Dictionary) -> void:
		emitted_building_configurations.append(configuration.duplicate(true))
	)
	var create_button := worksite.find_child("CreateBuildingButton", true, false) as Button
	if create_button != null and create_button.text != "CREATE BUILDING":
		_fail("The Create action must be visibly labeled CREATE BUILDING.")
		return
	if create_button == null:
		_fail("The shared Worksite is missing its Create Building action.")
		return
	create_button.emit_signal("pressed")
	await process_frame
	var captured_configuration: Dictionary = dashboard.get_meta("last_building_configuration", {})
	if captured_configuration.is_empty() or int(captured_configuration.get("floor_count", 0)) != 10 or int(captured_configuration.get("rooms_per_floor", 0)) != 12:
		_fail("Submitting the Building Worksite must capture its full configuration.")
		return
	if str(dashboard.get_meta("campus_building_creation_status", "")) != "awaiting_first_flag":
		_fail("Submitting a campus building design must advance to first-flag placement, not construction.")
		return
	if emitted_building_configurations.size() != 1 or emitted_building_configurations[0] != captured_configuration:
		_fail("The Project screen did not emit the exact full Building Worksite configuration back to Campus, including both footprint dimensions.")
		return
	if int(captured_configuration.get("building_total_cost", -1)) != int(BuildingCostEngineScript.get_building_total_cost_breakdown(captured_configuration).get("total", -2)):
		_fail("The submitted building configuration must carry the same authoritative total shown live in the 3D preview.")
		return
	await process_frame
	if bool(dashboard.get_meta("building_worksite_open", true)) or str(dashboard.get_meta("active_page", "")) != "projects" or dashboard.find_child("BuildingWorksite", true, false) != null:
		_fail("Submitting the Building Worksite must close it and return to the Project choices.")
		return

	# Gates contains only the four gate designs and keeps purchase routing.
	dashboard.call("configure_gate_purchase_state", "LAND-01", {}, {}, 1000000.0)
	var gates_button := dashboard.find_child("OpenGatesWorksiteButton", true, false) as Button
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
		var gate_title := dashboard.find_child("MarketplaceDesignTitle", true, false) as Label
		if gate_title == null or gate_title.text != EXPECTED_GATE_NAMES[gate_index]:
			_fail("The " + gate_id + " catalogue item must display " + EXPECTED_GATE_NAMES[gate_index] + " as its exact tier name.")
			return
		var gate_preview := dashboard.find_child("MarketplacePreview", true, false) as SubViewportContainer
		var gate_preview_root := dashboard.find_child("PreviewModelRoot", true, false) as Node3D
		if gate_preview == null or str(gate_preview.get_meta("selected_design_id", "")) != gate_id:
			_fail("The " + gate_id + " item must show its own authored 3D gate preview.")
			return
		if gate_preview_root == null or gate_preview_root.get_node_or_null("GatePreview_" + gate_id) == null:
			_fail("The " + gate_id + " authored gate scene is missing from the shared preview viewport.")
			return
		if gate_preview_root.find_child("FencePreviewGround", true, false) != null:
			_fail("Fence preview geometry must not appear on the Gates page.")
			return
		var gate_action := dashboard.find_child("MarketplaceDesignActionButton", true, false) as Button
		if gate_action == null or gate_action.disabled or gate_action.text != "PURCHASE GATE":
			_fail("The " + gate_id + " purchase action is missing or disabled.")
			return
		if gate_id == "standard":
			gate_action.emit_signal("pressed")
			if gate_requests.size() != 1 or str(gate_requests[0].get("id", "")) != "standard" or int(gate_requests[0].get("cost", 0)) != 5000 or int(gate_requests[0].get("days", 0)) != 15 or str(gate_requests[0].get("plot_id", "")) != "LAND-01":
				_fail("Standard Gate must preserve its exact price, installation duration and plot.")
				return
		if gate_index < EXPECTED_GATES.size() - 1:
			var next_gate := dashboard.find_child("MarketplaceNextButton", true, false) as Button
			next_gate.emit_signal("pressed")
			await process_frame

	dashboard.set("current_marketplace_design_index", 0)
	dashboard.call(
		"configure_gate_purchase_state",
		"LAND-01",
		{},
		{"plot_id": "LAND-01", "design_id": "standard", "duration_days": 15, "construction_progress_percent": 25, "construction_days_remaining": 11.25},
		1000000.0
	)
	await process_frame
	var pending_gate := dashboard.find_child("MarketplaceDesignActionButton", true, false) as Button
	if pending_gate == null or not pending_gate.disabled or pending_gate.text != "GATE INSTALLATION IN PROGRESS":
		_fail("A pending gate installation must block duplicate purchases for its selected design.")
		return
	var page_back := dashboard.find_child("ProjectBackButton", true, false) as Button
	page_back.emit_signal("pressed")
	await process_frame

	# Fence contains only the four fence tiers and keeps sequential upgrades.
	dashboard.call("configure_fence_upgrade_state", 1, {}, 9000000.0)
	var fence_button := dashboard.find_child("OpenFenceWorksiteButton", true, false) as Button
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
		var fence_preview := dashboard.find_child("MarketplacePreview", true, false) as SubViewportContainer
		var fence_preview_root := dashboard.find_child("PreviewModelRoot", true, false) as Node3D
		if fence_preview == null or str(fence_preview.get_meta("selected_design_id", "")) != fence_id:
			_fail("The " + fence_id + " item must show its own 3D fence preview.")
			return
		if fence_preview_root == null or fence_preview_root.find_child("FencePreviewGround", true, false) == null:
			_fail("Fence previews must include their ground plane.")
			return
		if fence_preview_root.find_child("GatePreview_standard", true, false) != null:
			_fail("Gate preview geometry must not appear on the Fence page.")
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
	var level_two_action := dashboard.find_child("MarketplaceDesignActionButton", true, false) as Button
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
	var pending_fence := dashboard.find_child("MarketplaceDesignActionButton", true, false) as Button
	if pending_fence == null or not pending_fence.disabled or not pending_fence.text.contains("CONSTRUCTION"):
		_fail("A pending Fence upgrade must continue to block duplicate requests.")
		return

	page_back = dashboard.find_child("ProjectBackButton", true, false) as Button
	page_back.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("Fence Back must return to the four Project destinations.")
		return

	# Ground is its own catalogue and reuses the original plot-ground workflow.
	dashboard.call(
		"configure_ground_upgrade_state",
		"LAND-01",
		[{"id": "LAND-01", "ground_type": "natural_grass"}],
		{},
		30000000.0
	)
	var campus_grass_preview_material := StandardMaterial3D.new()
	campus_grass_preview_material.albedo_color = Color("#274B20")
	campus_grass_preview_material.uv1_scale = Vector3(5.0, 7.0, 1.0)
	dashboard.call("configure_ground_preview_grass_material", campus_grass_preview_material)
	var ground_button := dashboard.find_child("OpenGroundWorksiteButton", true, false) as Button
	ground_button.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "ground":
		_fail("The Ground destination did not open its dedicated page.")
		return
	if str(dashboard.get_meta("project_worksite_shell_pattern", "")) != "phone_creation_worksite":
		_fail("Project catalogues must use the shared Create Worksite shell pattern.")
		return
	var worksite_progress := dashboard.find_child("MarketplaceWorksiteProgress", true, false) as VBoxContainer
	var worksite_progress_bar := dashboard.find_child("MarketplaceWorksiteProgressBar", true, false) as ProgressBar
	var selection_scroll := dashboard.find_child("MarketplaceSelectionScroll", true, false) as ScrollContainer
	var preview_region := dashboard.find_child("MarketplacePreviewRegion", true, false) as Control
	var navigation_overlay := dashboard.find_child("MarketplaceWorksiteNavigation", true, false) as Control
	var ground_previous := dashboard.find_child("MarketplacePreviousButton", true, false) as Button
	var ground_next := dashboard.find_child("MarketplaceNextButton", true, false) as Button
	if worksite_progress == null or worksite_progress_bar == null or selection_scroll == null or preview_region == null or navigation_overlay == null or ground_previous == null or ground_next == null:
		_fail("Project Worksite must retain Create Worksite's top progress, preview/control split and independent lower navigation.")
		return
	if ground_previous.get_parent() != navigation_overlay or ground_next.get_parent() != navigation_overlay or navigation_overlay is HBoxContainer:
		_fail("Project Worksite arrows must be independent overlay controls, not part of a shared footer row.")
		return
	if not is_equal_approx(ground_previous.anchor_top, 1.0) or not is_equal_approx(ground_next.anchor_top, 1.0):
		_fail("Project Worksite navigation arrows must remain independently anchored to the bottom corners.")
		return

	var ground_designs: Array = dashboard.get("current_catalogue_designs")
	if ground_designs.size() != EXPECTED_GROUNDS.size():
		_fail("Ground must contain exactly the four original ground finishes.")
		return
	var ground_requests: Array[Dictionary] = []
	dashboard.ground_upgrade_requested.connect(func(id: String, cost: int, days: int, plot_id: String):
		ground_requests.append({"id": id, "cost": cost, "days": days, "plot_id": plot_id})
	)
	for ground_index in range(EXPECTED_GROUNDS.size()):
		var ground_id: String = EXPECTED_GROUNDS[ground_index]
		if str(dashboard.get_meta("current_catalogue_design_id", "")) != ground_id or str(dashboard.get_meta("current_catalogue_design_type", "")) != "ground":
			_fail("Ground navigation selected the wrong design or asset type: " + ground_id)
			return
		var ground_preview := dashboard.find_child("MarketplacePreview", true, false) as SubViewportContainer
		if ground_preview == null or str(ground_preview.get_meta("selected_design_id", "")) != ground_id:
			_fail("The " + ground_id + " item must show its matching 3D Ground preview.")
			return
		var ground_surface := ground_preview.find_child("GroundPreviewSurface_" + ground_id, true, false) as MeshInstance3D
		var ground_surface_mesh := ground_surface.mesh as PlaneMesh if is_instance_valid(ground_surface) else null
		var ground_surface_material := ground_surface.material_override as StandardMaterial3D if is_instance_valid(ground_surface) else null
		if ground_surface_mesh == null or ground_surface_mesh.size != Vector2(8.0, 12.5454545):
			_fail("Ground previews must use the slightly enlarged campus plot proportions.")
			return
		if ground_surface_material == null or not bool(ground_surface_material.get_meta("ground_preview_texture_scale_matches_campus", false)):
			_fail("Ground previews must preserve the campus finish material and physical texture scale.")
			return
		if ground_id == "natural_grass":
			var expected_grass_uv := Vector3(5.0 * 8.0 / 88.0, 7.0 * 12.5454545 / 138.0, 1.0)
			if str(ground_surface_material.get_meta("ground_preview_source", "")) != "campus_plot_grass_material" or ground_surface_material.uv1_scale.distance_to(expected_grass_uv) > 0.001:
				_fail("Natural Grass must reuse the campus grass material and preserve its texture density.")
				return
		var ground_preview_root := dashboard.find_child("PreviewModelRoot", true, false) as Node3D
		if ground_preview_root == null or ground_preview_root.find_child("FencePreviewGround", true, false) != null or ground_preview_root.find_child("GatePreview_standard", true, false) != null:
			_fail("Ground must show only its selected surface, not Fence or Gates preview geometry.")
			return
		var ground_action := dashboard.find_child("MarketplaceDesignActionButton", true, false) as Button
		if ground_action == null:
			_fail("The " + ground_id + " Ground action is missing.")
			return
		if ground_id == "natural_grass" and (not ground_action.disabled or ground_action.text != "CURRENT PLOT GROUND"):
			_fail("Natural Grass must be identified as the currently installed plot finish.")
			return
		if ground_id == "concrete_ground":
			if ground_action.disabled or ground_action.text != "UPGRADE GROUND":
				_fail("Concrete Ground must keep its existing upgrade action.")
				return
			ground_action.emit_signal("pressed")
			if ground_requests.size() != 1 or str(ground_requests[0].get("id", "")) != "concrete_ground" or int(ground_requests[0].get("cost", 0)) != 10000000 or int(ground_requests[0].get("days", 0)) != 60 or str(ground_requests[0].get("plot_id", "")) != "LAND-01":
				_fail("Concrete Ground must preserve its configured price, duration and selected plot.")
				return
		if ground_index < EXPECTED_GROUNDS.size() - 1:
			ground_next = dashboard.find_child("MarketplaceNextButton", true, false) as Button
			ground_next.emit_signal("pressed")
			await process_frame

	# Live career-state refresh must redraw the open Ground catalogue and stop a duplicate order.
	var ground_reset_button := dashboard.find_child("ProjectBackButton", true, false) as Button
	ground_reset_button.emit_signal("pressed")
	await process_frame
	ground_button = dashboard.find_child("OpenGroundWorksiteButton", true, false) as Button
	ground_button.emit_signal("pressed")
	await process_frame
	ground_next = dashboard.find_child("MarketplaceNextButton", true, false) as Button
	ground_next.emit_signal("pressed")
	await process_frame
	dashboard.call(
		"configure_ground_upgrade_state",
		"LAND-01",
		[{"id": "LAND-01", "ground_type": "natural_grass"}],
		{"plot_id": "LAND-01", "ground_id": "concrete_ground", "duration_days": 60, "construction_progress_percent": 25, "construction_days_remaining": 45.0},
		20000000.0
	)
	await process_frame
	var pending_ground := dashboard.find_child("MarketplaceDesignActionButton", true, false) as Button
	if pending_ground == null or not pending_ground.disabled or pending_ground.text != "GROUND WORK IN PROGRESS":
		_fail("A pending Ground installation must refresh the open catalogue and block duplicate requests.")
		return

	page_back = dashboard.find_child("ProjectBackButton", true, false) as Button
	page_back.emit_signal("pressed")
	await process_frame
	if str(dashboard.get_meta("active_page", "")) != "projects":
		_fail("Ground Back must return to the four Project destinations.")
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
