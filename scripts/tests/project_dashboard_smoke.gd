extends SceneTree

const ProjectDashboardScene: PackedScene = preload("res://scenes/project_dashboard.tscn")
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

	if str(dashboard.get_meta("project_dashboard_version", "")) != "world_project_ground_only_authored_scene_v6":
		_fail("The Project screen is not using the ground-only catalogue while the legacy Building Worksite is retired.")
		return
	if str(dashboard.get_meta("active_page", "")) != "projects" or int(dashboard.get_meta("marketplace_category_count", 0)) != 1:
		_fail("The Project home must expose only the retained Ground destination.")
		return
	var category_grid := dashboard.find_child("ProjectCategoryGrid", true, false) as GridContainer
	if category_grid == null or category_grid.get_child_count() != 1 or category_grid.columns != 1:
		_fail("The Project home must contain one responsive Ground destination.")
		return
	var ground_card := dashboard.find_child("ProjectCategoryGround", true, false) as PanelContainer
	var ground_entry_button := dashboard.find_child("OpenGroundWorksiteButton", true, false) as Button
	var ground_title := dashboard.find_child("GroundTitle", true, false) as Label
	if ground_card == null or ground_entry_button == null or ground_title == null:
		_fail("The retained Ground destination is missing its authored card, title or action.")
		return
	if dashboard.find_child("ProjectCategoryBuilding", true, false) != null or dashboard.find_child("OpenBuildingWorksiteButton", true, false) != null:
		_fail("The retired Building Worksite destination must not remain in the Project scene.")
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
		if ground_preview_root == null:
			_fail("Ground must show its selected surface.")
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

	var page_back := dashboard.find_child("ProjectBackButton", true, false) as Button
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
