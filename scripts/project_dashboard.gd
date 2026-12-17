extends Control

const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")
const FenceMaterialLibraryScript = preload("res://scripts/world/fence_material_library.gd")

signal back_requested
signal fence_upgrade_requested(level: int, cost: int)
signal gate_purchase_requested(design_id: String, cost: int, duration_days: int, plot_id: String)
signal ground_upgrade_requested(ground_id: String, cost: int, duration_days: int, plot_id: String)
signal building_creation_requested(configuration: Dictionary)

const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const OwnedPlotGateConstructionManagerScript = preload("res://scripts/world/owned_plot_gate_construction_manager.gd")
const GroundSurfaceLibraryScript = preload("res://scripts/world/ground_surface_library.gd")
const CAMPUS_PLOT_GROUND_SIZE := Vector2(94.0, 138.0)
const GROUND_PREVIEW_SIZE := Vector2(8.0, 11.75)
const BUILDING_WORKSITE_SCENE_PATH := "res://scenes/building_worksite.tscn"
const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
const ConfirmModalScript = preload("res://scripts/ui/digitalworld_confirm_modal.gd")

const TEXT_MAIN := Color("#EEE9DF")
const TEXT_MUTED := Color("#AAA49A")
const ACCENT := Color("#C58A3A")
const ACCENT_SOFT := Color("#D2A15C")
const CARD_BACKGROUND := Color("#142019")
const CARD_BORDER := Color("#80663F")

const FENCE_DESIGNS := [
	{
		"id": "wooden",
		"level": "LEVEL 01",
		"name": "Wooden Fence",
		"descriptor": "TREATED TIMBER",
		"description": "Treated timber posts and closely spaced vertical boards form the basic perimeter boundary."
	},
	{
		"id": "concrete_block",
		"level": "LEVEL 02",
		"name": "Concrete Block Wall",
		"descriptor": "SOLID MASONRY",
		"upgrade_cost": 2000000,
		"description": "Layered concrete masonry with reinforced piers, a solid base and a protective top cap."
	},
	{
		"id": "modern_steel",
		"level": "LEVEL 03",
		"name": "Modern Steel Security Fence",
		"descriptor": "POWDER-COATED STEEL",
		"upgrade_cost": 3500000,
		"description": "Heavy steel posts, horizontal rails and evenly spaced vertical security bars."
	},
	{
		"id": "premium_architectural",
		"level": "LEVEL 04",
		"name": "Premium Architectural Security Fence",
		"descriptor": "ARCHITECTURAL SECURITY",
		"upgrade_cost": 5000000,
		"description": "A premium perimeter design combining architectural piers, glazed panels and precision-finished metal details."
	}

]

@onready var frame_container: MarginContainer = $ProjectDevelopmentFrame
@onready var top_bar: HBoxContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectDevelopmentTopBar
@onready var content_body: VBoxContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody
@onready var back_button: Button = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectDevelopmentTopBar/ProjectBackButton
@onready var page_vignette: ColorRect = $ProjectDevelopmentVignette
@onready var worksite_backdrop: ColorRect = $ProjectWorksiteBackdrop
@onready var marketplace_header_spacer: Control = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectDevelopmentTopBar/MarketplaceHeaderBalanceSpacer
@onready var marketplace_header_progress: VBoxContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectDevelopmentTopBar/MarketplaceWorksiteProgress
@onready var marketplace_header_title: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectDevelopmentTopBar/MarketplaceWorksiteProgress/MarketplaceWorksiteProgressLabel
@onready var marketplace_header_progress_bar: ProgressBar = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectDevelopmentTopBar/MarketplaceWorksiteProgress/MarketplaceWorksiteProgressBar
@onready var category_grid: GridContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid
@onready var marketplace_worksite_canvas: Control = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas
@onready var marketplace_worksite_layout: BoxContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns
@onready var marketplace_preview_region: Control = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion
@onready var marketplace_preview: SubViewportContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion/MarketplacePreviewCenter/MarketplacePreview
@onready var preview_environment: WorldEnvironment = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion/MarketplacePreviewCenter/MarketplacePreview/PreviewViewport/PreviewWorldEnvironment
@onready var preview_key_light: DirectionalLight3D = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion/MarketplacePreviewCenter/MarketplacePreview/PreviewViewport/PreviewKeyLight
@onready var preview_fill_light: OmniLight3D = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion/MarketplacePreviewCenter/MarketplacePreview/PreviewViewport/PreviewFillLight
@onready var preview_model_root: Node3D = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion/MarketplacePreviewCenter/MarketplacePreview/PreviewViewport/PreviewModelRoot
@onready var preview_camera: Camera3D = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplacePreviewRegion/MarketplacePreviewCenter/MarketplacePreview/PreviewViewport/PreviewCamera
@onready var marketplace_details_panel: PanelContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails
@onready var marketplace_details_scroll: ScrollContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll
@onready var marketplace_empty_state: VBoxContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceEmptyState
@onready var marketplace_design_details: VBoxContainer = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails
@onready var marketplace_empty_title: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceEmptyState/MarketplaceEmptyStateTitle
@onready var marketplace_empty_description: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceEmptyState/MarketplaceEmptyStateDescription
@onready var marketplace_design_title: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails/MarketplaceDesignTitle
@onready var marketplace_design_descriptor: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails/MarketplaceDesignDescriptor
@onready var marketplace_design_description: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails/MarketplaceDesignDescription
@onready var marketplace_cost_label: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails/MarketplaceDesignCost
@onready var marketplace_balance_label: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails/MarketplaceAvailableBalance
@onready var marketplace_action_button: Button = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteColumns/MarketplaceSelectionDetails/MarketplaceSelectionScroll/MarketplaceSelectionDetailsContent/MarketplaceDesignDetails/MarketplaceDesignActionButton
@onready var marketplace_navigation_bar: Control = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteNavigation
@onready var marketplace_previous_button: Button = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteNavigation/MarketplacePreviousButton
@onready var marketplace_next_button: Button = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteNavigation/MarketplaceNextButton
@onready var marketplace_selection_counter: Label = $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/MarketplaceWorksiteCanvas/MarketplaceWorksiteNavigation/MarketplaceSelectionCounter

@onready var category_open_buttons: Dictionary = {
	"building": $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryBuilding/CategoryBuildingContent/OpenBuildingWorksiteButton,
	"gates": $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryGates/CategoryGatesContent/OpenGatesWorksiteButton,
	"fence": $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryFence/CategoryFenceContent/OpenFenceWorksiteButton,
	"ground": $ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryGround/CategoryGroundContent/OpenGroundWorksiteButton
}

var building_worksite: CanvasLayer
var confirm_modal: CanvasLayer
var current_catalogue_category_id := ""
var current_catalogue_designs: Array[Dictionary] = []
var current_marketplace_design_index := 0
var current_page := "projects"
var current_fence_level := 1
var pending_fence_upgrade: Dictionary = {}
var owned_plot_gates: Dictionary = {}
var pending_owned_plot_gate: Dictionary = {}
var plot_ground_types: Dictionary = {}
var pending_ground_upgrade: Dictionary = {}
var active_plot_id := "LAND-01"
var available_balance := 0.0
var ground_preview_grass_material: StandardMaterial3D


func configure_fence_upgrade_state(installed_level: int, pending_upgrade: Dictionary, balance: float) -> void:
	current_fence_level = clampi(installed_level, 1, 4)
	pending_fence_upgrade = pending_upgrade.duplicate(true)
	available_balance = maxf(balance, 0.0)
	set_meta("current_fence_level", current_fence_level)
	set_meta("pending_fence_upgrade", pending_fence_upgrade.duplicate(true))
	set_meta("available_balance", available_balance)
	if current_page == "fence" and is_instance_valid(content_body):
		_show_catalogue_worksite("fence")


func configure_gate_purchase_state(plot_id: String, installed_gates: Dictionary, pending_gate: Dictionary, balance: float) -> void:
	active_plot_id = plot_id if plot_id.begins_with("LAND-") else "LAND-01"
	owned_plot_gates = installed_gates.duplicate(true)
	pending_owned_plot_gate = pending_gate.duplicate(true)
	available_balance = maxf(balance, 0.0)
	set_meta("active_plot_id", active_plot_id)
	set_meta("owned_plot_gates", owned_plot_gates.duplicate(true))
	set_meta("pending_owned_plot_gate", pending_owned_plot_gate.duplicate(true))
	set_meta("available_balance", available_balance)
	if current_page == "gates" and is_instance_valid(content_body):
		_show_catalogue_worksite("gates")

func configure_ground_upgrade_state(plot_id: String, parcel_values: Array, pending_ground: Dictionary, balance: float) -> void:
	active_plot_id = plot_id if plot_id.begins_with("LAND-") else "LAND-01"
	plot_ground_types.clear()
	for parcel_value in parcel_values:
		if parcel_value is Dictionary:
			var parcel: Dictionary = parcel_value
			var parcel_id := str(parcel.get("id", ""))
			var ground_id := str(parcel.get("ground_type", "natural_grass"))
			if not GroundSurfaceLibraryScript.get_design(ground_id).is_empty():
				plot_ground_types[parcel_id] = ground_id
	pending_ground_upgrade = pending_ground.duplicate(true)
	available_balance = maxf(balance, 0.0)
	set_meta("active_plot_id", active_plot_id)
	set_meta("plot_ground_types", plot_ground_types.duplicate(true))
	set_meta("pending_ground_upgrade", pending_ground_upgrade.duplicate(true))
	set_meta("available_balance", available_balance)
	if current_page == "ground" and is_instance_valid(content_body):
		_show_catalogue_worksite("ground")


func configure_ground_preview_grass_material(campus_grass_surface_material: StandardMaterial3D) -> void:
	ground_preview_grass_material = campus_grass_surface_material
	set_meta("ground_preview_campus_grass_material_configured", is_instance_valid(campus_grass_surface_material))
	if current_page == "ground" and is_instance_valid(content_body):
		_show_catalogue_worksite("ground")


func _ready() -> void:
	set_meta("project_dashboard_version", "campus_project_four_destinations_authored_scene_v4")
	set_meta("project_worksite_layout_version", "phone_creation_worksite_preview_controls_independent_navigation_v4")
	set_meta("project_worksite_shell_pattern", "phone_creation_worksite")
	set_meta("marketplace_category_count", 4)
	set_meta("fence_catalogue_count", FENCE_DESIGNS.size())
	set_meta("gate_catalogue_count", GateAssetsScript.get_designs().size())
	set_meta("ground_catalogue_count", GroundSurfaceLibraryScript.get_designs().size())
	mouse_filter = Control.MOUSE_FILTER_STOP

	back_button.pressed.connect(_on_back_pressed)
	for category_id in category_open_buttons:
		var category_button: Button = category_open_buttons[category_id]
		category_button.pressed.connect(_on_marketplace_category_selected.bind(str(category_id)))
	marketplace_previous_button.pressed.connect(_on_marketplace_previous_pressed)
	marketplace_next_button.pressed.connect(_on_marketplace_next_pressed)
	marketplace_action_button.pressed.connect(_on_marketplace_action_pressed)
	resized.connect(_on_dashboard_resized)

	_apply_dashboard_typography()
	_style_category_cards()
	for category_button_value in category_open_buttons.values():
		var category_button: Button = category_button_value
		_style_marketplace_action_button(category_button, true, 15)
	_style_marketplace_action_button(back_button, false, 14)
	_style_marketplace_action_button(marketplace_action_button, true, 11)
	marketplace_details_panel.add_theme_stylebox_override("panel", _make_panel_style())
	var progress_fill := StyleBoxFlat.new()
	progress_fill.bg_color = ACCENT
	progress_fill.set_corner_radius_all(3)
	var progress_track := StyleBoxFlat.new()
	progress_track.bg_color = Color("#17191B")
	progress_track.set_corner_radius_all(3)
	marketplace_header_progress_bar.add_theme_stylebox_override("fill", progress_fill)
	marketplace_header_progress_bar.add_theme_stylebox_override("background", progress_track)
	var scroll_bar := marketplace_details_scroll.get_v_scroll_bar()
	scroll_bar.modulate = Color(1.0, 1.0, 1.0, 0.0)
	scroll_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_apply_shell_layout()
	preview_camera.look_at_from_position(Vector3(4.4, 2.7, 6.0), Vector3(0.0, 0.82, 0.0), Vector3.UP)
	_show_category_page()


func _apply_dashboard_typography() -> void:
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 0.7
	for node in find_children("*", "Control", true, false):
		var control := node as Control
		control.add_theme_font_override("font", stix_font)
	_apply_menu_3d_label($ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryBuilding/CategoryBuildingContent/BuildingTitle as Label, 1)
	_apply_menu_3d_label($ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryGates/CategoryGatesContent/GatesTitle as Label, 1)
	_apply_menu_3d_label($ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryFence/CategoryFenceContent/FenceTitle as Label, 1)
	_apply_menu_3d_label($ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/ProjectCategoryGround/CategoryGroundContent/GroundTitle as Label, 1)
	_apply_menu_3d_label(marketplace_design_title, 1)


func _style_category_cards() -> void:
	var card_names := [
		"ProjectCategoryBuilding",
		"ProjectCategoryGates",
		"ProjectCategoryFence",
		"ProjectCategoryGround"
	]
	for card_name in card_names:
		var card := get_node("ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/" + card_name) as PanelContainer
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.018, 0.065, 0.039, 0.84)
		style.border_color = Color(0.58, 0.46, 0.29, 0.62)
		style.set_border_width_all(1)
		style.border_width_top = 2
		style.set_corner_radius_all(18)
		style.shadow_color = Color(0.0, 0.025, 0.008, 0.48)
		style.shadow_size = 14
		style.shadow_offset = Vector2(0.0, 5.0)
		style.anti_aliasing = true
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", style)


func _on_dashboard_resized() -> void:
	_apply_shell_layout()
	_apply_marketplace_worksite_layout()


func _apply_shell_layout() -> void:
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var horizontal_margin := 14 if compact else 48
	var vertical_margin := 12 if compact else 24
	frame_container.add_theme_constant_override("margin_left", horizontal_margin)
	frame_container.add_theme_constant_override("margin_right", horizontal_margin)
	frame_container.add_theme_constant_override("margin_top", vertical_margin)
	frame_container.add_theme_constant_override("margin_bottom", vertical_margin)
	category_grid.columns = 2 if viewport_size.x >= 360.0 else 1
	category_grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	category_grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	top_bar.add_theme_constant_override("separation", 8 if compact else 12)
	content_body.add_theme_constant_override("separation", 10 if compact else 16)
	back_button.custom_minimum_size = Vector2(94.0, 40.0) if compact else Vector2(124.0, 48.0)
	marketplace_header_progress.custom_minimum_size.x = 142.0 if compact else 194.0
	marketplace_details_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	for card_name in ["ProjectCategoryBuilding", "ProjectCategoryGates", "ProjectCategoryFence", "ProjectCategoryGround"]:
		var card := get_node("ProjectDevelopmentFrame/ProjectDevelopmentPage/ProjectContentBody/ProjectCategoryGrid/" + card_name) as PanelContainer
		card.custom_minimum_size.y = 108.0 if compact else 170.0


func _show_category_page() -> void:
	_set_worksite_page_mode(false)
	current_page = "projects"
	set_meta("active_page", current_page)
	set_meta("active_category", "")
	set_meta("building_worksite_open", false)
	_clear_content()
	category_grid.show()
	marketplace_worksite_canvas.hide()
	set_meta("marketplace_design_count", 0)
	set_meta("current_marketplace_design_index", 0)


func _on_marketplace_category_selected(category_id: String) -> void:
	current_marketplace_design_index = 0
	match category_id:
		"building":
			_open_building_worksite()
		"gates", "fence", "ground":
			_show_catalogue_worksite(category_id)
		_:
			_show_category_page()


func _open_building_worksite() -> void:
	if is_instance_valid(building_worksite):
		return
	current_page = "building_worksite"
	set_meta("active_page", current_page)
	set_meta("active_category", "building")
	set_meta("building_worksite_open", true)

	var overlay := AuthoredSceneLoader.instantiate_scene(BUILDING_WORKSITE_SCENE_PATH, "Building Worksite") as CanvasLayer
	if overlay == null:
		set_meta("building_worksite_open", false)
		push_error("[ProjectDashboard] The shared Building Worksite scene could not be instantiated.")
		return
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		confirm_modal = ConfirmModalScript.new() as CanvasLayer
		confirm_modal.name = "ProjectDashboard_Confirm_Modal"
		add_child(confirm_modal)

	overlay.name = "BuildingWorksite"
	overlay.set_meta("opened_from_project_dashboard", true)
	overlay.set_meta("shared_building_worksite_scene", "res://scenes/building_worksite.tscn")
	overlay.call(
		"configure",
		confirm_modal,
		10,
		12,
		"Push/Pull",
		"#C4C1B8",
		"#E5E1D8",
		"Square Grid",
		"#C9C6BD",
		"Metal",
		48.0,
		32.0,
		false,
		"Conventional Body",
		false,
		"#536DFE",
		0,
		false,
		"#536DFE",
		0,
		true,
		true,
		1,
		2
	)
	overlay.connect("back_requested", Callable(self, "_close_building_worksite"))
	overlay.connect("create_building_requested", Callable(self, "_on_building_creation_requested"))
	building_worksite = overlay
	add_child(building_worksite)


func _close_building_worksite() -> void:
	if not is_instance_valid(building_worksite):
		building_worksite = null
		set_meta("building_worksite_open", false)
		if current_page == "building_worksite":
			current_page = "projects"
			set_meta("active_page", current_page)
		return
	var overlay := building_worksite
	building_worksite = null
	overlay.queue_free()
	set_meta("building_worksite_open", false)
	current_page = "projects"
	set_meta("active_page", current_page)
	set_meta("active_category", "")


func _on_building_creation_requested(configuration: Dictionary) -> void:
	var captured_configuration := configuration.duplicate(true)
	set_meta("last_building_configuration", captured_configuration)
	set_meta("campus_building_creation_status", "awaiting_first_flag")
	if is_instance_valid(building_worksite):
		building_worksite.call("set_creation_pending", false)
		_close_building_worksite()
	building_creation_requested.emit(captured_configuration)


func _show_empty_category(category_id: String) -> void:
	_show_catalogue_worksite(category_id)


func _set_worksite_page_mode(enabled: bool) -> void:
	page_vignette.visible = not enabled
	worksite_backdrop.visible = enabled
	marketplace_header_spacer.visible = enabled
	marketplace_header_progress.visible = enabled
	if enabled:
		top_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
		top_bar.custom_minimum_size.y = 48.0 if _is_compact_viewport() else 56.0
		back_button.text = "BACK"
		back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back_button.custom_minimum_size = Vector2(82.0, 40.0 if _is_compact_viewport() else 48.0)
		_style_catalogue_worksite_button(back_button, false)
	else:
		top_bar.alignment = BoxContainer.ALIGNMENT_END
		top_bar.custom_minimum_size.y = 40.0 if _is_compact_viewport() else 48.0
		back_button.text = "BACK  ‹"
		back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		back_button.custom_minimum_size = Vector2(94.0, 40.0) if _is_compact_viewport() else Vector2(124.0, 48.0)
		_style_marketplace_action_button(back_button, false, 14)


func _is_compact_viewport() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.x < 820.0 or viewport_size.y < 560.0


func _show_catalogue_worksite(category_id: String) -> void:
	current_page = category_id
	current_catalogue_category_id = category_id
	set_meta("active_page", current_page)
	set_meta("active_category", category_id)
	_set_worksite_page_mode(true)
	category_grid.hide()
	marketplace_worksite_canvas.show()

	current_catalogue_designs.clear()
	match category_id:
		"fence":
			for design_value in FENCE_DESIGNS:
				var fence_design: Dictionary = design_value.duplicate(true)
				fence_design["asset_type"] = "fence"
				current_catalogue_designs.append(fence_design)
		"gates":
			for gate_design_value in GateAssetsScript.get_designs():
				var gate_design: Dictionary = gate_design_value.duplicate(true)
				gate_design["asset_type"] = "gate"
				current_catalogue_designs.append(gate_design)
		"ground":
			for ground_design_value in GroundSurfaceLibraryScript.get_designs():
				var ground_design: Dictionary = ground_design_value.duplicate(true)
				ground_design["asset_type"] = "ground"
				current_catalogue_designs.append(ground_design)

	current_marketplace_design_index = clampi(current_marketplace_design_index, 0, maxi(0, current_catalogue_designs.size() - 1))
	set_meta("marketplace_design_count", current_catalogue_designs.size())
	set_meta("current_marketplace_design_index", current_marketplace_design_index)

	if current_catalogue_designs.is_empty():
		marketplace_empty_state.show()
		marketplace_design_details.hide()
		_clear_preview_model()
		marketplace_selection_counter.text = "DESIGN 00 / 00"
	else:
		var selected_design: Dictionary = current_catalogue_designs[current_marketplace_design_index]
		var design_number := current_marketplace_design_index + 1
		var design_id := str(selected_design.get("id", ""))
		var asset_type := str(selected_design.get("asset_type", "fence"))
		var is_gate_design := asset_type == "gate"
		var is_ground_design := asset_type == "ground"
		marketplace_empty_state.hide()
		marketplace_design_details.show()
		marketplace_design_title.text = str(selected_design.get("name", "Design"))
		marketplace_design_descriptor.text = str(selected_design.get("descriptor", ""))
		marketplace_design_description.text = str(selected_design.get("description", ""))
		marketplace_cost_label.text = ""
		marketplace_balance_label.text = "AVAILABLE BALANCE  " + _format_upgrade_cost(int(available_balance))

		var upgrade_cost := int(selected_design.get("upgrade_cost", 0))
		var cost_text := ""
		var action_text := ""
		var action_enabled := false
		var gate_duration_days := int(selected_design.get("duration_days", 0))
		var gate_entrance_count := maxi(1, OwnedPlotGateConstructionManagerScript.get_plot_entrance_count(active_plot_id))
		var gate_total_price := int(selected_design.get("price", 0))

		if is_ground_design:
			var ground_price := int(selected_design.get("price", 0))
			var ground_duration_days := int(selected_design.get("duration_days", 0))
			var installed_ground_id := str(plot_ground_types.get(active_plot_id, "natural_grass"))
			var pending_ground_plot_id := str(pending_ground_upgrade.get("plot_id", ""))
			var pending_ground_id := str(pending_ground_upgrade.get("ground_id", ""))
			if not pending_ground_upgrade.is_empty():
				if pending_ground_plot_id == active_plot_id and pending_ground_id == design_id:
					var ground_progress := clampi(int(pending_ground_upgrade.get("construction_progress_percent", 0)), 0, 100)
					var ground_days_remaining := maxf(float(pending_ground_upgrade.get("construction_days_remaining", ground_duration_days)), 0.0)
					cost_text = "PAID  " + _format_upgrade_cost(ground_price) + "  ·  GROUND INSTALLATION  %d%%  ·  %.1f DAYS LEFT" % [ground_progress, ground_days_remaining]
					action_text = "GROUND WORK IN PROGRESS"
				elif installed_ground_id == design_id:
					cost_text = "PRICE  " + _format_upgrade_cost(ground_price) + ("  ·  INSTANT" if ground_duration_days == 0 else "  ·  WORK " + str(ground_duration_days) + " DAYS") + "  ·  CURRENT GROUND ON THIS PLOT"
					action_text = "CURRENT PLOT GROUND"
				else:
					cost_text = "PRICE  " + _format_upgrade_cost(ground_price) + "  ·  ANOTHER PLOT GROUND PROJECT IS IN PROGRESS"
					action_text = "GROUND PROJECT PENDING"
			elif installed_ground_id == design_id:
				cost_text = "PRICE  " + _format_upgrade_cost(ground_price) + ("  ·  INSTANT" if ground_duration_days == 0 else "  ·  WORK " + str(ground_duration_days) + " DAYS") + "  ·  CURRENT GROUND ON THIS PLOT"
				action_text = "CURRENT PLOT GROUND"
			elif ground_duration_days == 0:
				cost_text = "RESTORE PRICE  $0  ·  INSTANT"
				action_text = "RESTORE NATURAL GRASS"
				action_enabled = true
			else:
				cost_text = "FULL GROUND COST  " + _format_upgrade_cost(ground_price) + "  ·  WORK " + str(ground_duration_days) + " DAYS"
				action_text = "UPGRADE GROUND"
				action_enabled = ground_price > 0 and ground_duration_days > 0
		elif is_gate_design:
			var installed_gate_id := str(owned_plot_gates.get(active_plot_id, ""))
			var pending_plot_id := str(pending_owned_plot_gate.get("plot_id", ""))
			if not pending_owned_plot_gate.is_empty():
				if pending_plot_id == active_plot_id:
					var pending_design_name := str(pending_owned_plot_gate.get("design_name", "SELECTED GATE")).to_upper()
					var progress_percent := clampi(int(pending_owned_plot_gate.get("construction_progress_percent", 0)), 0, 100)
					var days_remaining := maxf(float(pending_owned_plot_gate.get("construction_days_remaining", gate_duration_days)), 0.0)
					var display_days_remaining := floorf(days_remaining * 10.0 + 0.5) / 10.0
					var pending_entrance_count := maxi(1, int(pending_owned_plot_gate.get("entrance_count", gate_entrance_count)))
					cost_text = "%s · %d ENTRANCES · %d%% · %.1f DAYS LEFT" % [pending_design_name, pending_entrance_count, progress_percent, display_days_remaining]
					action_text = "GATE INSTALLATION IN PROGRESS"
				elif installed_gate_id == design_id:
					cost_text = "INSTALLED AT ALL %d ENTRANCES" % gate_entrance_count
					action_text = "CURRENT PLOT GATES"
				else:
					cost_text = "ANOTHER PLOT GATE INSTALLATION IS IN PROGRESS"
					action_text = "ANOTHER INSTALLATION IS PENDING"
			elif installed_gate_id == design_id:
				cost_text = "INSTALLED AT ALL %d ENTRANCES" % gate_entrance_count
				action_text = "CURRENT PLOT GATES"
			else:
				cost_text = "PLOT UPGRADE PRICE  " + _format_upgrade_cost(gate_total_price) + "  ·  " + str(gate_entrance_count) + " ENTRANCES INCLUDED  ·  INSTALLATION " + str(gate_duration_days) + " DAYS"
				action_text = "PURCHASE GATE"
				action_enabled = gate_total_price > 0 and gate_duration_days > 0
		else:
			upgrade_cost = int(selected_design.get("upgrade_cost", 0))
			cost_text = "CURRENTLY INSTALLED" if design_number == current_fence_level else "FULL UPGRADE COST  " + _format_upgrade_cost(upgrade_cost)
			action_text = "CURRENT FENCE"
			if not pending_fence_upgrade.is_empty():
				if int(pending_fence_upgrade.get("level", 0)) == design_number:
					var stage_name := str(pending_fence_upgrade.get("construction_phase", "demolition")).to_upper()
					var progress_percent := clampi(int(pending_fence_upgrade.get("construction_progress_percent", 0)), 0, 100)
					var days_remaining := maxf(float(pending_fence_upgrade.get("construction_days_remaining", pending_fence_upgrade.get("duration_days", 0))), 0.0)
					cost_text = "%s · %d%% · %.1f DAYS LEFT" % [stage_name, progress_percent, days_remaining]
					action_text = "CONSTRUCTION IN PROGRESS"
				elif design_number == current_fence_level:
					cost_text = "CURRENTLY INSTALLED"
					action_text = "CURRENT FENCE"
				elif design_number < current_fence_level:
					cost_text = "ALREADY INSTALLED PREVIOUSLY"
					action_text = "PREVIOUS DESIGN"
				else:
					cost_text = "ANOTHER FENCE UPGRADE IS PENDING"
					action_text = "UPGRADE PENDING"
			elif design_number < current_fence_level:
				cost_text = "ALREADY INSTALLED PREVIOUSLY"
				action_text = "PREVIOUS DESIGN"
			elif design_number == current_fence_level:
				cost_text = "CURRENTLY INSTALLED"
				action_text = "CURRENT FENCE"
			elif design_number == current_fence_level + 1:
				action_text = "SELECT UPGRADE"
				action_enabled = true
			else:
				action_text = "LOCKED · SELECT THE NEXT FENCE DESIGN"

		marketplace_cost_label.text = cost_text
		marketplace_action_button.text = action_text
		marketplace_action_button.disabled = not action_enabled
		_style_marketplace_action_button(marketplace_action_button, action_enabled, 11 if _is_compact_viewport() else 12)
		_set_catalogue_design_metadata(design_id, current_marketplace_design_index)
		_populate_marketplace_preview(selected_design)

	marketplace_previous_button.disabled = current_catalogue_designs.size() <= 1
	marketplace_next_button.disabled = current_catalogue_designs.size() <= 1
	_update_worksite_header_progress()
	_apply_marketplace_worksite_layout()
	set_meta("marketplace_preview_centered", true)
	set_meta("marketplace_navigation", "independent_bottom_corner_glass_arrows")
	set_meta("marketplace_worksite_header_alignment", "back_left_progress_right")
	set_meta("marketplace_details_background", "shared_page_background")
	set_meta("marketplace_selection_panel_scrollable", true)
	set_meta("project_worksite_shell_pattern", "phone_creation_worksite")


func _on_marketplace_action_pressed() -> void:
	if current_catalogue_designs.is_empty() or marketplace_action_button.disabled:
		return
	var selected_design: Dictionary = current_catalogue_designs[current_marketplace_design_index]
	var design_id := str(selected_design.get("id", ""))
	match current_catalogue_category_id:
		"ground":
			_emit_ground_upgrade_request(design_id, int(selected_design.get("price", 0)), int(selected_design.get("duration_days", 0)), active_plot_id)
		"gates":
			_emit_gate_purchase_request(design_id, int(selected_design.get("price", 0)), int(selected_design.get("duration_days", 0)), active_plot_id)
		"fence":
			_emit_fence_upgrade_request(current_marketplace_design_index + 1, int(selected_design.get("upgrade_cost", 0)))


func _populate_marketplace_preview(selected_design: Dictionary) -> void:
	_clear_preview_model()
	var design_id := str(selected_design.get("id", ""))
	var asset_type := str(selected_design.get("asset_type", "fence"))
	var environment := preview_environment.environment
	if asset_type == "ground":
		environment.ambient_light_color = Color("#A9C7D8")
		environment.ambient_light_energy = 0.72
		preview_key_light.rotation_degrees = Vector3(-43.0, -32.0, 0.0)
		preview_key_light.light_energy = 1.24
		preview_fill_light.visible = false
		preview_camera.look_at_from_position(Vector3(9.4, 6.8, 10.6), Vector3.ZERO, Vector3.UP)
		var surface := MeshInstance3D.new()
		surface.name = "GroundPreviewSurface_" + design_id
		var surface_mesh := PlaneMesh.new()
		surface_mesh.size = GROUND_PREVIEW_SIZE
		surface_mesh.subdivide_width = 1
		surface_mesh.subdivide_depth = 1
		surface.mesh = surface_mesh
		surface.position.y = 0.02
		surface.material_override = _create_ground_preview_material(design_id)
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		surface.set_meta("ground_type", design_id)
		surface.set_meta("ground_preview_matches_campus_surface", true)
		preview_model_root.add_child(surface)
	elif asset_type == "gate":
		environment.ambient_light_color = Color("#D8D0BE")
		environment.ambient_light_energy = 0.68
		preview_key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
		preview_key_light.light_energy = 1.1
		preview_fill_light.visible = false
		preview_camera.look_at_from_position(Vector3(9.5, 5.6, 11.5), Vector3(0.0, 1.3, 0.0), Vector3.UP)
		var gate_ground := MeshInstance3D.new()
		gate_ground.name = "GatePreviewGround"
		var gate_ground_mesh := PlaneMesh.new()
		gate_ground_mesh.size = Vector2(12.0, 5.5)
		gate_ground.mesh = gate_ground_mesh
		gate_ground.position.y = -0.06
		gate_ground.material_override = _preview_material(Color("#304237"), 0.96)
		preview_model_root.add_child(gate_ground)
		var gate_design: Dictionary = GateAssetsScript.get_design(design_id)
		var gate_scene_path := str(gate_design.get("scene_path", ""))
		var gate_model := AuthoredSceneLoader.instantiate_scene(gate_scene_path, "Gate design preview") as StaticBody3D
		if is_instance_valid(gate_model):
			gate_model.name = "GatePreview_" + design_id
			gate_model.collision_layer = 0
			gate_model.collision_mask = 0
			preview_model_root.add_child(gate_model)
			var authored_model := gate_model.get_node_or_null("GateModel_" + design_id) as Node3D
			if is_instance_valid(authored_model):
				var left_pivot := authored_model.get_node_or_null("GateLeafPivot_Left") as Node3D
				var right_pivot := authored_model.get_node_or_null("GateLeafPivot_Right") as Node3D
				if is_instance_valid(left_pivot):
					left_pivot.rotation.y = PI * 0.5
				if is_instance_valid(right_pivot):
					right_pivot.rotation.y = -PI * 0.5
	else:
		environment.ambient_light_color = Color("#D8D0BE")
		environment.ambient_light_energy = 0.68
		preview_key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
		preview_key_light.light_energy = 1.15
		preview_fill_light.visible = true
		preview_fill_light.position = Vector3(-2.8, 2.1, 3.0)
		preview_fill_light.light_color = Color("#B8D4D5")
		preview_fill_light.light_energy = 0.42
		preview_fill_light.omni_range = 8.0
		preview_camera.look_at_from_position(Vector3(4.4, 2.7, 6.0), Vector3(0.0, 0.82, 0.0), Vector3.UP)
		_add_preview_ground(preview_model_root)
		match design_id:
			"wooden":
				_build_wooden_fence_preview(preview_model_root)
			"concrete_block":
				_build_concrete_block_fence_preview(preview_model_root)
			"modern_steel":
				_build_modern_steel_fence_preview(preview_model_root)
			"premium_architectural":
				_build_premium_fence_preview(preview_model_root)
			_:
				_build_wooden_fence_preview(preview_model_root)
	marketplace_preview.set_meta("selected_design_id", design_id)
	marketplace_preview.set_meta("marketplace_centered_preview", true)


func _clear_preview_model() -> void:
	for child in preview_model_root.get_children():
		preview_model_root.remove_child(child)
		child.queue_free()


func _apply_marketplace_worksite_layout() -> void:
	var viewport_size := get_viewport_rect().size
	var is_wide := viewport_size.x >= viewport_size.y and viewport_size.x >= 700.0
	marketplace_worksite_layout.vertical = not is_wide
	marketplace_preview.custom_minimum_size = Vector2(
		maxf(260.0, viewport_size.x * 0.36),
		maxf(180.0, viewport_size.y * 0.42)
	)
	marketplace_preview.stretch = true
	if is_wide:
		marketplace_preview_region.size_flags_stretch_ratio = 1.12
		marketplace_details_panel.size_flags_stretch_ratio = 0.88
		marketplace_preview_region.custom_minimum_size = Vector2.ZERO
		marketplace_details_panel.custom_minimum_size = Vector2(280.0, 0.0)
		set_meta("marketplace_preview_layout", "56:44")
		set_meta("marketplace_preview_ratio", 1.12)
		set_meta("marketplace_details_ratio", 0.88)
	else:
		marketplace_preview_region.size_flags_stretch_ratio = 0.82
		marketplace_details_panel.size_flags_stretch_ratio = 1.18
		marketplace_preview_region.custom_minimum_size = Vector2(0.0, maxf(140.0, viewport_size.y * 0.24))
		marketplace_details_panel.custom_minimum_size = Vector2(0.0, maxf(300.0, viewport_size.y * 0.52))
		set_meta("marketplace_preview_layout", "stacked")
		set_meta("marketplace_preview_ratio", 0.82)
		set_meta("marketplace_details_ratio", 1.18)


func _marketplace_category_title(category_id: String) -> String:
	match category_id:
		"building":
			return "BUILDING"
		"gates":
			return "GATES"
		"fence":
			return "FENCE"
		"ground":
			return "GROUND"
	return "MARKETPLACE"


func _set_catalogue_design_metadata(design_id: String, design_index: int) -> void:
	set_meta("current_catalogue_design_id", design_id)
	set_meta("current_catalogue_design_index", design_index)
	var design_type := "fence"
	if current_catalogue_category_id == "gates":
		design_type = "gate"
	elif current_catalogue_category_id == "ground":
		design_type = "ground"
	set_meta("current_catalogue_design_type", design_type)
	marketplace_preview.set_meta("selected_design_id", design_id)
	marketplace_preview.set_meta("marketplace_centered_preview", true)


func _update_worksite_header_progress() -> void:
	var design_count := current_catalogue_designs.size()
	var design_number := current_marketplace_design_index + 1 if design_count > 0 else 0
	marketplace_header_title.text = "%s  ·  DESIGN %02d / %02d" % [
		_marketplace_category_title(current_page),
		design_number,
		design_count
	]
	marketplace_header_progress_bar.max_value = float(maxi(design_count, 1))
	marketplace_header_progress_bar.value = float(design_number)
	marketplace_selection_counter.text = "DESIGN %02d / %02d" % [design_number, design_count]


func _emit_fence_upgrade_request(level: int, cost: int) -> void:
	fence_upgrade_requested.emit(level, cost)


func _emit_gate_purchase_request(design_id: String, cost: int, duration_days: int, plot_id: String) -> void:
	gate_purchase_requested.emit(design_id, cost, duration_days, plot_id)


func _emit_ground_upgrade_request(ground_id: String, cost: int, duration_days: int, plot_id: String) -> void:
	ground_upgrade_requested.emit(ground_id, cost, duration_days, plot_id)


func _on_marketplace_previous_pressed() -> void:
	_navigate_marketplace_design(-1)


func _on_marketplace_next_pressed() -> void:
	_navigate_marketplace_design(1)


func _navigate_marketplace_design(direction: int) -> void:
	if current_catalogue_designs.size() <= 1:
		return
	current_marketplace_design_index = posmod(current_marketplace_design_index + direction, current_catalogue_designs.size())
	_show_catalogue_worksite(current_catalogue_category_id)


func _create_ground_preview_material(design_id: String) -> StandardMaterial3D:
	var uses_campus_grass_material := (
		design_id == "natural_grass"
		and is_instance_valid(ground_preview_grass_material)
	)
	var source_material: StandardMaterial3D = (
		ground_preview_grass_material
		if uses_campus_grass_material
		else GroundSurfaceLibraryScript.create_material(design_id)
	)
	if not is_instance_valid(source_material):
		return null

	# The preview is a scaled sample of the real 94 x 138 m plot. Scale only
	# the UV repeat counts so every finish keeps the same physical texture size.
	var preview_material := source_material.duplicate() as StandardMaterial3D
	var source_uv_scale := source_material.uv1_scale
	preview_material.uv1_scale = Vector3(
		source_uv_scale.x * GROUND_PREVIEW_SIZE.x / CAMPUS_PLOT_GROUND_SIZE.x,
		source_uv_scale.y * GROUND_PREVIEW_SIZE.y / CAMPUS_PLOT_GROUND_SIZE.y,
		source_uv_scale.z
	)
	preview_material.set_meta("ground_type", design_id)
	preview_material.set_meta(
		"ground_preview_source",
		"campus_plot_grass_material" if uses_campus_grass_material else "ground_surface_library"
	)
	preview_material.set_meta("ground_preview_texture_scale_matches_campus", true)
	return preview_material


func _add_preview_ground(parent: Node3D) -> void:
	var ground := MeshInstance3D.new()
	ground.name = "FencePreviewGround"
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(12.0, 5.5)
	ground.mesh = ground_mesh
	ground.position.y = -0.06
	ground.material_override = _preview_material(Color("#304237"), 0.96)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ground.set_meta("fence_preview_ground", true)
	parent.add_child(ground)


func _build_wooden_fence_preview(parent: Node3D) -> void:
	var post_material := _preview_fence_material(1, "posts", Color("#765039"))
	var board_material := _preview_fence_material(1, "pickets", Color("#AC794B"))
	var dark_board_material := _preview_fence_material(1, "pickets", Color("#87603F"))

	for post_index in range(3):
		var x := -2.0 + float(post_index) * 2.0
		_add_preview_box(parent, "WoodPost_%02d" % post_index, Vector3(0.17, 1.62, 0.17), Vector3(x, 0.82, 0.0), post_material)

	for board_index in range(21):
		var x := -1.92 + float(board_index) * 0.192
		var board_surface := board_material if board_index % 3 != 1 else dark_board_material
		_add_preview_box(parent, "WoodBoard_%02d" % board_index, Vector3(0.105, 1.16, 0.075), Vector3(x, 0.86, 0.105), board_surface)


func _build_concrete_block_fence_preview(parent: Node3D) -> void:
	var block_material := _preview_fence_material(2, "panels", Color("#B6B6AE"))
	var alternate_block_material := _preview_fence_material(2, "panels", Color("#999F99"))
	var pier_material := _preview_fence_material(2, "posts", Color("#777A75"))
	var cap_material := _preview_fence_material(2, "details", Color("#B8B7AE"))

	_add_preview_box(parent, "MasonryWallBase", Vector3(4.28, 0.18, 0.38), Vector3(0.0, 0.13, 0.0), pier_material)
	for course in range(6):
		var block_width := 0.55
		var gap := 0.025
		var total_width := 7.0 * block_width + 6.0 * gap
		for block_index in range(7):
			var offset := 0.0
			if course % 2 == 1:
				offset = 0.27
			var x := -total_width * 0.5 + block_width * 0.5 + float(block_index) * (block_width + gap) + offset
			if x > 1.92:
				continue
			var block_surface := block_material if (block_index + course) % 2 == 0 else alternate_block_material
			_add_preview_box(
				parent,
				"MasonryBlock_%02d_%02d" % [course, block_index],
				Vector3(block_width, 0.245, 0.32),
				Vector3(x, 0.34 + float(course) * 0.25, 0.0),
				block_surface
			)

	for pier_index in range(3):
		var x := -2.0 + float(pier_index) * 2.0
		_add_preview_box(parent, "MasonryPier_%02d" % pier_index, Vector3(0.29, 1.62, 0.40), Vector3(x, 0.92, 0.0), pier_material)

	_add_preview_box(parent, "MasonryTopCap", Vector3(4.35, 0.12, 0.44), Vector3(0.0, 1.77, 0.0), cap_material)


func _build_modern_steel_fence_preview(parent: Node3D) -> void:
	var steel_material := _preview_fence_material(3, "panels", Color("#35474F"))
	var post_material := _preview_fence_material(3, "posts", Color("#202B30"))
	var rail_material := _preview_fence_material(3, "details", Color("#A2AFB0"))
	var concrete_material := _preview_fence_material(2, "posts", Color("#777970"))

	for post_index in range(3):
		var x := -2.0 + float(post_index) * 2.0
		_add_preview_box(parent, "SteelPostFooting_%02d" % post_index, Vector3(0.34, 0.18, 0.34), Vector3(x, 0.12, 0.0), concrete_material)
		_add_preview_box(parent, "SteelPost_%02d" % post_index, Vector3(0.13, 1.65, 0.13), Vector3(x, 0.94, 0.0), post_material)

	_add_preview_box(parent, "SteelTopRail", Vector3(4.15, 0.11, 0.14), Vector3(0.0, 1.67, 0.0), rail_material)
	_add_preview_box(parent, "SteelBottomRail", Vector3(4.15, 0.10, 0.14), Vector3(0.0, 0.34, 0.0), rail_material)

	for bar_index in range(25):
		var x := -1.91 + float(bar_index) * 0.159
		_add_preview_box(parent, "SteelSecurityBar_%02d" % bar_index, Vector3(0.052, 1.27, 0.075), Vector3(x, 1.0, 0.0), steel_material)


func _build_premium_fence_preview(parent: Node3D) -> void:
	var plinth_material := _preview_fence_material(2, "posts", Color("#555C5A"))
	var frame_material := _preview_fence_material(4, "posts", Color("#A7A99F"))
	var glass_material: Material = ArchitecturalGlassLibrary.create_material()
	var slat_material := _preview_fence_material(4, "details", Color("#303A3C"))
	var accent_material := _preview_fence_material(4, "details", Color("#D2A15C"))

	_add_preview_box(parent, "ArchitecturalStonePlinth", Vector3(4.42, 0.48, 0.44), Vector3(0.0, 0.28, 0.0), plinth_material)
	for pier_index in range(4):
		var x := -2.1 + float(pier_index) * 1.4
		_add_preview_box(parent, "ArchitecturalPier_%02d" % pier_index, Vector3(0.14, 1.52, 0.20), Vector3(x, 1.24, 0.0), frame_material)

	for panel_index in range(3):
		var x := -1.4 + float(panel_index) * 1.4
		_add_preview_box(parent, "ArchitecturalGlassPanel_%02d" % panel_index, Vector3(1.22, 1.04, 0.055), Vector3(x, 1.20, 0.0), glass_material)
		for slat_index in range(5):
			var slat_x := x - 0.48 + float(slat_index) * 0.24
			_add_preview_box(parent, "ArchitecturalMetalSlat_%02d_%02d" % [panel_index, slat_index], Vector3(0.035, 1.02, 0.11), Vector3(slat_x, 1.20, 0.085), slat_material)

	_add_preview_box(parent, "ArchitecturalTopBeam", Vector3(4.38, 0.12, 0.22), Vector3(0.0, 2.02, 0.0), frame_material)
	_add_preview_box(parent, "ArchitecturalAccentLine", Vector3(4.24, 0.025, 0.235), Vector3(0.0, 1.94, 0.0), accent_material)


func _add_preview_box(
	parent: Node3D,
	node_name: String,
	box_size: Vector3,
	box_position: Vector3,
	surface_material: Material
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	instance.mesh = mesh
	instance.position = box_position
	instance.material_override = surface_material
	parent.add_child(instance)
	return instance


func _preview_fence_material(level: int, component: String, tint: Color) -> StandardMaterial3D:
	var preview_surface := FenceMaterialLibraryScript.create_material(level, component, false)
	preview_surface.albedo_color = tint
	preview_surface.set_meta("fence_catalogue_preview_material", true)
	return preview_surface


func _preview_material(color: Color, roughness: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
	var new_material := StandardMaterial3D.new()
	new_material.albedo_color = color
	new_material.roughness = roughness
	new_material.metallic = metallic
	return new_material


func _style_catalogue_worksite_button(button: Button, primary: bool) -> void:
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#805821") if primary else Color("#252A2D")
		if state == "hover":
			style.bg_color = Color("#956A2E") if primary else Color("#34393C")
		elif state == "pressed":
			style.bg_color = Color("#61431C") if primary else Color("#1C2022")
		elif state == "disabled":
			style.bg_color = Color("#292D2F")
		style.border_color = Color("#A17A42") if primary else Color("#55524A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 9
		style.content_margin_bottom = 9
		style.anti_aliasing = true
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#EEE9DF"))
	button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	button.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))
	button.add_theme_color_override("font_disabled_color", Color("#8A867E"))
	_apply_shared_page_typography(button, 13)


func _style_marketplace_action_button(button: Button, primary: bool, font_size: int) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var base_fill := Color("#805821") if primary else Color("#202326")
	var base_edge := Color("#C99347") if primary else Color("#45484A")
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = base_fill
		if state == "hover":
			style.bg_color = Color("#956A2E") if primary else Color("#2A2E30")
		elif state == "pressed":
			style.bg_color = Color("#61431C") if primary else Color("#181A1C")
		elif state == "disabled":
			style.bg_color = Color("#34302A")
		style.border_color = base_edge
		style.set_border_width_all(1)
		style.border_width_top = 2
		style.set_corner_radius_all(11)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
		style.shadow_size = 8 if primary else 4
		style.shadow_offset = Vector2(0, 3)
		style.anti_aliasing = true
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		button.add_theme_stylebox_override(state, style)
	var text_color := Color("#F2EDE4")
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_focus_color", text_color)
	button.add_theme_color_override("font_disabled_color", Color("#A19A8F"))
	_apply_shared_page_typography(button, font_size)
	button.add_theme_color_override("font_outline_color", Color("#090A0B"))
	button.add_theme_constant_override("outline_size", 1)


func _apply_shared_page_typography(control: Control, font_size: int) -> void:
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 0.7
	control.add_theme_font_override("font", stix_font)
	control.add_theme_font_size_override("font_size", font_size)


func _apply_menu_3d_label(label: Label, depth: int = 3) -> void:
	label.add_theme_color_override("font_outline_color", Color("#2D261C"))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.025, 0.012, 0.92))
	label.add_theme_constant_override("shadow_offset_x", depth)
	label.add_theme_constant_override("shadow_offset_y", depth + 2)


func _make_panel_style() -> StyleBoxFlat:
	# Details sit directly on the worksite page; this empty style only preserves
	# readable content insets and does not draw a separate card or background.
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color(0.0, 0.0, 0.0, 0.0)
	style.set_border_width_all(0)
	style.set_corner_radius_all(0)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	style.shadow_size = 0
	style.shadow_offset = Vector2.ZERO
	style.anti_aliasing = false
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


func _format_upgrade_cost(amount: int) -> String:
	var digits := str(maxi(amount, 0))
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits.substr(index, 1)
	return "$" + formatted


func _clear_content() -> void:
	marketplace_empty_state.hide()
	marketplace_design_details.hide()
	_clear_preview_model()


func _is_portrait() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.x < viewport_size.y * 1.25


func _on_back_pressed() -> void:
	if is_instance_valid(building_worksite):
		_close_building_worksite()
		return
	if current_page != "projects":
		_show_category_page()
	else:
		back_requested.emit()
