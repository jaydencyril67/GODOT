extends Control

const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")

signal back_requested
signal fence_upgrade_requested(level: int, cost: int)
signal gate_purchase_requested(design_id: String, cost: int, duration_days: int, plot_id: String)
signal ground_upgrade_requested(ground_id: String, cost: int, duration_days: int, plot_id: String)
signal security_building_purchase_requested(design_id: String, cost: int, duration_days: int, plot_id: String)

const SecurityBuildingAssetsScript = preload("res://scripts/world/security_building_assets.gd")
const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const GroundSurfaceLibraryScript = preload("res://scripts/world/ground_surface_library.gd")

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

class GlassArrowButton extends Button:
	var points_right := true

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(54.0, 54.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var centre := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 2.0
		var fill := Color("#292D2F") if disabled else (Color("#6F4B20") if is_hovered() else Color("#15191C"))
		if is_pressed():
			fill = Color("#24282A") if disabled else Color("#523817")
		draw_circle(centre + Vector2(0.0, 2.0), radius + 1.0, Color(0.0, 0.0, 0.0, 0.42))
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius - 1.0, PI * 1.08, PI * 1.92, 48, Color(0.94, 0.91, 0.84, 0.78 if not disabled else 0.24), 1.5, true)
		draw_arc(centre, radius - 1.5, -PI * 0.08, PI * 0.88, 48, Color(0.79, 0.61, 0.35, 0.36 if not disabled else 0.10), 1.0, true)
		var direction := 1.0 if points_right else -1.0
		var arrow_color := Color("#F2EDE4") if not disabled else Color("#8C8983")
		var tip := centre + Vector2(direction * 7.0, 0.0)
		var upper := centre + Vector2(-direction * 4.5, -7.0)
		var lower := centre + Vector2(-direction * 4.5, 7.0)
		draw_line(upper, tip, arrow_color, 2.8, true)
		draw_line(tip, lower, arrow_color, 2.8, true)
		draw_line(centre + Vector2(-direction * 5.0, 0.0), centre + Vector2(direction * 6.0, 0.0), arrow_color, 2.8, true)


var frame_container: MarginContainer
var page_root: VBoxContainer
var top_bar: HBoxContainer
var content_body: VBoxContainer
var back_button: Button
var page_vignette: ColorRect
var worksite_backdrop: ColorRect
var marketplace_preview_center: CenterContainer
var marketplace_preview: SubViewportContainer
var marketplace_previous_button: GlassArrowButton
var marketplace_next_button: GlassArrowButton
var marketplace_navigation_bar: HBoxContainer
var marketplace_selection_counter: Label
var marketplace_header_title: Label
var marketplace_header_spacer: Control
var marketplace_worksite_layout: BoxContainer
var marketplace_preview_region: Control
var marketplace_details_panel: PanelContainer
var current_catalogue_category_id := ""
var current_catalogue_designs: Array[Dictionary] = []
var current_marketplace_design_index := 0
var category_grid: GridContainer
var utility_design_selector: GridContainer
var current_page := "projects"
var current_fence_level := 1
var current_utilities_design_index := 0
var pending_fence_upgrade: Dictionary = {}
var owned_plot_gates: Dictionary = {}
var pending_owned_plot_gate: Dictionary = {}
var plot_ground_types: Dictionary = {}
var pending_ground_upgrade: Dictionary = {}
var owned_security_buildings: Dictionary = {}
var pending_security_building: Dictionary = {}
var current_security_design_index := 0
var active_plot_id := "LAND-01"
var available_balance := 0.0


func configure_fence_upgrade_state(installed_level: int, pending_upgrade: Dictionary, balance: float) -> void:
	current_fence_level = clampi(installed_level, 1, 4)
	pending_fence_upgrade = pending_upgrade.duplicate(true)
	available_balance = maxf(balance, 0.0)
	set_meta("current_fence_level", current_fence_level)
	set_meta("pending_fence_upgrade", pending_fence_upgrade.duplicate(true))
	set_meta("available_balance", available_balance)
	if current_page == "utilities" and is_instance_valid(content_body):
		_show_utilities_catalogue()


func configure_gate_purchase_state(plot_id: String, installed_gates: Dictionary, pending_gate: Dictionary, balance: float) -> void:
	active_plot_id = plot_id if plot_id.begins_with("LAND-") else "LAND-01"
	owned_plot_gates = installed_gates.duplicate(true)
	pending_owned_plot_gate = pending_gate.duplicate(true)
	available_balance = maxf(balance, 0.0)
	set_meta("active_plot_id", active_plot_id)
	set_meta("owned_plot_gates", owned_plot_gates.duplicate(true))
	set_meta("pending_owned_plot_gate", pending_owned_plot_gate.duplicate(true))
	set_meta("available_balance", available_balance)
	if current_page == "utilities" and is_instance_valid(content_body):
		_show_utilities_catalogue()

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
	if current_page == "utilities" and is_instance_valid(content_body):
		_show_utilities_catalogue()


func configure_security_building_state(plot_id: String, installed_buildings: Dictionary, pending_building: Dictionary, balance: float) -> void:
	active_plot_id = plot_id if plot_id.begins_with("LAND-") else "LAND-01"
	owned_security_buildings = installed_buildings.duplicate(true)
	pending_security_building = pending_building.duplicate(true)
	available_balance = maxf(balance, 0.0)
	set_meta("active_plot_id", active_plot_id)
	set_meta("owned_security_buildings", owned_security_buildings.duplicate(true))
	set_meta("pending_security_building", pending_security_building.duplicate(true))
	set_meta("available_balance", available_balance)
	set_meta("security_building_catalogue_count", SecurityBuildingAssetsScript.get_designs().size())
	if current_page == "security_building" and is_instance_valid(content_body):
		_show_catalogue_worksite("security_building")


func _ready() -> void:
	set_meta("project_dashboard_version", "four_category_marketplace_stage_one")
	set_meta("project_worksite_layout_version", "category_header_bottom_navigation_shared_surface_v2")
	set_meta("marketplace_category_count", 4)
	set_meta("fence_catalogue_count", FENCE_DESIGNS.size())
	set_meta("gate_catalogue_count", GateAssetsScript.get_designs().size())
	set_meta("ground_catalogue_count", GroundSurfaceLibraryScript.get_designs().size())
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()
	_show_category_page()
	resized.connect(_on_dashboard_resized)


func _build_shell() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Match the Create and Research category pages: preserve the existing
	# scene backdrop and apply only their shared photographic vignette.
	page_vignette = ColorRect.new()
	page_vignette.name = "ProjectDevelopmentVignette"
	page_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_vignette.set_meta("shared_background_pattern", "create_research_photographic_vignette")
	var vignette_shader := Shader.new()
	vignette_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.22, 0.88, length(p));
	float top_shade = smoothstep(0.0, 0.75, SCREEN_UV.y) * 0.12;
	COLOR = vec4(vec3(0.0), edge * 0.42 + top_shade);
}
"""
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	page_vignette.material = vignette_material
	add_child(page_vignette)

	frame_container = MarginContainer.new()
	frame_container.name = "ProjectDevelopmentFrame"
	frame_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame_container)

	page_root = VBoxContainer.new()
	page_root.name = "ProjectDevelopmentPage"
	page_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	page_root.add_theme_constant_override("separation", 10 if compact else 16)
	frame_container.add_child(page_root)

	top_bar = HBoxContainer.new()
	top_bar.name = "ProjectDevelopmentTopBar"
	top_bar.custom_minimum_size.y = 40.0 if compact else 48.0
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	page_root.add_child(top_bar)

	back_button = _make_button("BACK  ‹", false)
	back_button.name = "ProjectBackButton"
	back_button.custom_minimum_size = Vector2(94.0, 40.0) if compact else Vector2(124.0, 48.0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_button.pressed.connect(_on_back_pressed)
	_style_marketplace_action_button(back_button, false, 13 if compact else 15)
	top_bar.add_child(back_button)

	content_body = VBoxContainer.new()
	content_body.name = "ProjectContentBody"
	content_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_body.add_theme_constant_override("separation", 10 if compact else 16)
	page_root.add_child(content_body)

	_apply_shell_layout()


func _on_dashboard_resized() -> void:
	_apply_shell_layout()


func _apply_shell_layout() -> void:
	if not is_instance_valid(frame_container):
		return
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var horizontal_margin := 14 if compact else 48
	var vertical_margin := 12 if compact else 24
	frame_container.add_theme_constant_override("margin_left", horizontal_margin)
	frame_container.add_theme_constant_override("margin_right", horizontal_margin)
	frame_container.add_theme_constant_override("margin_top", vertical_margin)
	frame_container.add_theme_constant_override("margin_bottom", vertical_margin)
	if is_instance_valid(category_grid):
		category_grid.columns = 2
	if is_instance_valid(utility_design_selector):
		utility_design_selector.columns = FENCE_DESIGNS.size()


func _show_category_page() -> void:
	_set_worksite_page_mode(false)
	current_page = "projects"
	set_meta("active_page", current_page)
	set_meta("active_category", "")
	_clear_content()

	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var horizontal_margin := 14 if compact else 48
	var vertical_margin := 12 if compact else 24
	var horizontal_page_width := maxf(0.0, viewport_size.x - float(horizontal_margin * 2))
	var card_width := maxf(1.0, (horizontal_page_width - (10.0 if compact else 18.0)) * 0.5)
	var top_bar_height := 40.0 if compact else 48.0
	var page_separation := 10.0 if compact else 16.0
	var grid_separation := 10.0 if compact else 18.0
	var available_grid_height := viewport_size.y - float(vertical_margin * 2) - top_bar_height - page_separation - grid_separation
	var card_height := maxf(108.0 if compact else 170.0, available_grid_height * 0.5)

	category_grid = GridContainer.new()
	category_grid.name = "ProjectCategoryGrid"
	category_grid.columns = 2
	category_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	category_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	category_grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	category_grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	content_body.add_child(category_grid)

	var categories := [
		{
			"id": "main_building",
			"name": "MAIN BUILDING",
			"number": "01",
			"descriptor": "OFFICES  /  WORKSHOPS  /  TOWERS",
			"description": "Office buildings, workshops, skyscrapers, headquarters and other company structures."
		},
		{
			"id": "hotels",
			"name": "HOTELS",
			"number": "02",
			"descriptor": "LODGES  /  BUSINESS  /  LUXURY",
			"description": "Different lodge and hotel designs, in a range of sizes and architectural styles."
		},
		{
			"id": "security_building",
			"name": "SECURITY BUILDING",
			"number": "03",
			"descriptor": "GUARDHOUSES  /  SECURITY OFFICES",
			"description": "Guardhouses, security offices and monitoring buildings for the company campus."
		},
		{
			"id": "utilities",
			"name": "UTILITIES",
			"number": "04",
			"descriptor": "FENCES  /  ROADS  /  GATES",
			"description": "Campus infrastructure and boundary designs, including the existing fence collection."
		}
	]

	for category_value in categories:
		var category: Dictionary = category_value
		_add_marketplace_category_card(category, card_width, card_height, compact)


func _add_marketplace_category_card(
	category: Dictionary,
	card_width: float,
	card_height: float,
	compact: bool
) -> void:
	var category_id := str(category.get("id", ""))
	var card := PanelContainer.new()
	card.name = "ProjectCategory_" + category_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(card_width, card_height)
	card.set_meta("marketplace_card_pattern", "create_research_four_card")
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.018, 0.065, 0.039, 0.84)
	card_style.border_color = Color(0.58, 0.46, 0.29, 0.62)
	card_style.set_border_width_all(1)
	card_style.border_width_top = 2
	card_style.set_corner_radius_all(18)
	card_style.shadow_color = Color(0.0, 0.025, 0.008, 0.48)
	card_style.shadow_size = 14
	card_style.shadow_offset = Vector2(0.0, 5.0)
	card_style.anti_aliasing = true
	card_style.content_margin_left = 12 if compact else 22
	card_style.content_margin_right = 12 if compact else 22
	card_style.content_margin_top = 10 if compact else 20
	card_style.content_margin_bottom = 10 if compact else 20
	card.add_theme_stylebox_override("panel", card_style)
	category_grid.add_child(card)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 4 if compact else 7)
	card.add_child(content)

	var top_line := HBoxContainer.new()
	top_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(top_line)
	var index := _label(str(category.get("number", "00")) + "  /  CAMPUS MARKETPLACE", 8 if compact else 10, ACCENT_SOFT)
	index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_shared_page_typography(index, (8 if compact else 10) + 2)
	top_line.add_child(index)
	top_line.add_child(_label("✦", 12, ACCENT_SOFT))

	var category_title := _label(str(category.get("name", "")), 15 if compact else 22, TEXT_MAIN)
	category_title.name = "ProjectCategoryTitle_" + category_id
	_apply_shared_page_typography(category_title, (15 if compact else 22) + 2)
	category_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_menu_3d_label(category_title, 1)
	content.add_child(category_title)

	var descriptor := _label(str(category.get("descriptor", "")), 8 if compact else 10, Color("#BFA579"))
	descriptor.name = "ProjectCategoryDescriptor_" + category_id
	_apply_shared_page_typography(descriptor, (8 if compact else 10) + 2)
	content.add_child(descriptor)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = Color(0.58, 0.46, 0.29, 0.30)
	content.add_child(divider)

	var description := _label(str(category.get("description", "")), 9 if compact else 13, Color("#CFC7BA"))
	description.name = "ProjectCategoryDescription_" + category_id
	_apply_shared_page_typography(description, (9 if compact else 13) + 2)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(description)

	var button_caption := "EXPLORE CATEGORY  ›"
	if category_id == "utilities":
		button_caption = "OPEN UTILITIES  ›"
	var choose := _make_button(button_caption, true)
	choose.name = "OpenProjectCategory_" + category_id + "Button"
	choose.custom_minimum_size = Vector2(0, 34 if compact else 48)
	choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_marketplace_action_button(choose, true, 10 if compact else 13)
	choose.pressed.connect(_on_marketplace_category_selected.bind(category_id))
	content.add_child(choose)


func _on_marketplace_category_selected(category_id: String) -> void:
	match category_id:
		"utilities":
			current_utilities_design_index = clampi(current_utilities_design_index, 0, FENCE_DESIGNS.size() + GateAssetsScript.get_designs().size() - 1)
			_show_utilities_catalogue()
		"main_building", "hotels", "security_building":
			_show_empty_category(category_id)
		_:
			_show_category_page()


func _show_empty_category(category_id: String) -> void:
	_show_catalogue_worksite(category_id)


func _show_utilities_catalogue() -> void:
	_show_catalogue_worksite("utilities")


func _set_worksite_page_mode(enabled: bool) -> void:
	if is_instance_valid(page_vignette):
		page_vignette.visible = not enabled
	if enabled:
		if not is_instance_valid(worksite_backdrop):
			worksite_backdrop = ColorRect.new()
			worksite_backdrop.name = "ProjectWorksiteBackdrop"
			worksite_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			worksite_backdrop.color = Color("#292B2D")
			worksite_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(worksite_backdrop)
			move_child(worksite_backdrop, 0)
		var viewport_size := get_viewport_rect().size
		var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
		if is_instance_valid(top_bar):
			top_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
			top_bar.custom_minimum_size.y = 40.0 if compact else 48.0
		if is_instance_valid(back_button):
			back_button.text = "BACK"
			back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			back_button.custom_minimum_size = Vector2(82.0, 40.0 if compact else 48.0)
			_style_catalogue_worksite_button(back_button, false)
		if is_instance_valid(top_bar):
			# Keep BACK at the far left and the active category name at the far
			# right. The expanding spacer is deliberately between those controls.
			if not is_instance_valid(marketplace_header_spacer):
				marketplace_header_spacer = Control.new()
				marketplace_header_spacer.name = "MarketplaceHeaderBalanceSpacer"
				marketplace_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				marketplace_header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
				top_bar.add_child(marketplace_header_spacer)
			if not is_instance_valid(marketplace_header_title):
				marketplace_header_title = _label(
					_marketplace_category_title(current_page),
					18 if compact else 23,
					TEXT_MAIN,
					HORIZONTAL_ALIGNMENT_RIGHT
				)
				marketplace_header_title.name = "MarketplaceWorksiteTitle"
				marketplace_header_title.size_flags_horizontal = Control.SIZE_SHRINK_END
				marketplace_header_title.size_flags_vertical = Control.SIZE_EXPAND_FILL
				marketplace_header_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				_apply_menu_3d_label(marketplace_header_title, 1)
				top_bar.add_child(marketplace_header_title)
			else:
				marketplace_header_title.text = _marketplace_category_title(current_page)
				marketplace_header_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				marketplace_header_title.add_theme_font_size_override("font_size", 18 if compact else 23)
	else:
		if is_instance_valid(worksite_backdrop):
			worksite_backdrop.queue_free()
			worksite_backdrop = null
		if is_instance_valid(marketplace_header_title):
			if is_instance_valid(top_bar):
				top_bar.remove_child(marketplace_header_title)
			marketplace_header_title.queue_free()
			marketplace_header_title = null
		if is_instance_valid(marketplace_header_spacer):
			if is_instance_valid(top_bar):
				top_bar.remove_child(marketplace_header_spacer)
			marketplace_header_spacer.queue_free()
			marketplace_header_spacer = null
		if is_instance_valid(top_bar):
			top_bar.alignment = BoxContainer.ALIGNMENT_END
			var viewport_size := get_viewport_rect().size
			var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
			top_bar.custom_minimum_size.y = 40.0 if compact else 48.0
		if is_instance_valid(back_button):
			back_button.text = "BACK  ‹"
			back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
			var viewport_size := get_viewport_rect().size
			var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
			back_button.custom_minimum_size = Vector2(94.0, 40.0) if compact else Vector2(124.0, 48.0)
			_style_marketplace_action_button(back_button, false, 13 if compact else 15)


func _show_catalogue_worksite(category_id: String) -> void:
	current_page = category_id
	current_catalogue_category_id = category_id
	set_meta("active_page", current_page)
	set_meta("active_category", category_id)
	_set_worksite_page_mode(true)
	_clear_content()

	current_catalogue_designs.clear()
	if category_id == "utilities":
		for design_value in FENCE_DESIGNS:
			var fence_design: Dictionary = design_value.duplicate(true)
			fence_design["asset_type"] = "fence"
			current_catalogue_designs.append(fence_design)
		for gate_design_value in GateAssetsScript.get_designs():
			var gate_design: Dictionary = gate_design_value.duplicate(true)
			gate_design["asset_type"] = "gate"
			current_catalogue_designs.append(gate_design)
		for ground_design_value in GroundSurfaceLibraryScript.get_designs():
			var ground_design: Dictionary = ground_design_value.duplicate(true)
			ground_design["asset_type"] = "ground"
			current_catalogue_designs.append(ground_design)
		current_marketplace_design_index = clampi(current_utilities_design_index, 0, current_catalogue_designs.size() - 1)
	elif category_id == "security_building":
		for design_value in SecurityBuildingAssetsScript.get_designs():
			var security_design: Dictionary = design_value.duplicate(true)
			security_design["asset_type"] = "security"
			current_catalogue_designs.append(security_design)
		current_marketplace_design_index = clampi(current_security_design_index, 0, current_catalogue_designs.size() - 1)
	else:
		current_marketplace_design_index = 0

	var selected_design: Dictionary = {}
	if not current_catalogue_designs.is_empty():
		selected_design = current_catalogue_designs[current_marketplace_design_index]

	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var canvas := Control.new()
	canvas.name = "MarketplaceWorksiteCanvas"
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_body.add_child(canvas)

	# The catalogue title lives in the same top bar as BACK. The canvas below
	# is reserved for the model and its details so neither can cover the header.
	var columns := BoxContainer.new()
	columns.name = "MarketplaceWorksiteColumns"
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Reserve a page-level footer for navigation; controls must never flank the 3D model.
	columns.offset_bottom = -68.0
	columns.add_theme_constant_override("separation", 16 if not compact else 10)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.add_child(columns)
	marketplace_worksite_layout = columns

	var preview_region := Control.new()
	preview_region.name = "MarketplacePreviewRegion"
	preview_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_region.mouse_filter = Control.MOUSE_FILTER_PASS
	columns.add_child(preview_region)
	marketplace_preview_region = preview_region

	var preview_center := CenterContainer.new()
	preview_center.name = "MarketplacePreviewCenter"
	preview_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_center.offset_left = 8.0
	preview_center.offset_right = -8.0
	preview_center.offset_top = 8.0
	preview_center.offset_bottom = -8.0
	preview_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_center.set_meta("marketplace_preview_centered_in_left_region", true)
	preview_region.add_child(preview_center)
	marketplace_preview_center = preview_center

	if category_id == "utilities" and not selected_design.is_empty():
		var design_id := str(selected_design.get("id", "wooden"))
		var asset_type := str(selected_design.get("asset_type", "fence"))
		if asset_type == "gate":
			marketplace_preview = _create_gate_preview(design_id)
			marketplace_preview.name = "UtilityGate3DPreview"
			marketplace_preview.set_meta("gate_design_id", design_id)
		elif asset_type == "ground":
			marketplace_preview = _create_ground_preview(design_id)
			marketplace_preview.name = "UtilityGround3DPreview"
			marketplace_preview.set_meta("ground_design_id", design_id)
		else:
			marketplace_preview = _create_fence_preview(design_id)
			marketplace_preview.name = "UtilityFence3DPreview"
			marketplace_preview.set_meta("fence_design_id", design_id)
		marketplace_preview.set_meta("selected_design_id", design_id)
		marketplace_preview.set_meta("marketplace_centered_preview", true)
		marketplace_preview.set_meta("marketplace_preview_column", "left_60_percent")
		if current_catalogue_category_id == "utilities":
			_set_utility_design_metadata(design_id, current_marketplace_design_index)
		elif current_catalogue_category_id == "security_building":
			_set_security_design_metadata(design_id, current_marketplace_design_index)
	elif category_id == "security_building" and not selected_design.is_empty():
		var design_id := str(selected_design.get("id", ""))
		marketplace_preview = _create_security_building_preview(design_id)
		marketplace_preview.name = "SecurityBuilding3DPreview"
		marketplace_preview.set_meta("security_building_design_id", design_id)
		marketplace_preview.set_meta("marketplace_centered_preview", true)
		marketplace_preview.set_meta("marketplace_preview_column", "left_60_percent")
		_set_security_design_metadata(design_id, current_marketplace_design_index)
	else:
		marketplace_preview = _create_empty_marketplace_preview(category_id)
		marketplace_preview.name = "MarketplaceEmpty3DPreview"
		marketplace_preview.set_meta("marketplace_centered_preview", true)
		marketplace_preview.set_meta("marketplace_preview_column", "left_60_percent")
	preview_center.add_child(marketplace_preview)

	marketplace_preview.custom_minimum_size = Vector2(
		maxf(260.0, viewport_size.x * 0.36),
		maxf(180.0, viewport_size.y * 0.42)
	)
	marketplace_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marketplace_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marketplace_preview.stretch = true

	var details_panel := PanelContainer.new()
	details_panel.name = "MarketplaceSelectionDetails"
	details_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	details_panel.add_theme_stylebox_override("panel", _make_panel_style())
	details_panel.set_meta("shared_background_no_card", true)
	columns.add_child(details_panel)
	marketplace_details_panel = details_panel

	var details := VBoxContainer.new()
	details.name = "MarketplaceSelectionDetailsContent"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 3 if compact else 6)
	details_panel.add_child(details)

	if current_catalogue_designs.is_empty():
		var empty_panel := VBoxContainer.new()
		empty_panel.name = "MarketplaceEmptyState"
		empty_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_panel.add_theme_constant_override("separation", 4 if compact else 7)
		details.add_child(empty_panel)
		var empty_title := _label("NO DESIGNS ADDED YET", 14 if compact else 17, TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
		empty_title.name = "MarketplaceEmptyStateTitle"
		empty_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_panel.add_child(empty_title)
		var empty_description := _label(
			"Original 3D designs will appear here as separate marketplace items once they are created.",
			9 if compact else 11,
			TEXT_MUTED,
			HORIZONTAL_ALIGNMENT_CENTER
		)
		empty_description.name = "MarketplaceEmptyStateDescription"
		empty_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_panel.add_child(empty_description)
	else:
		var design_number := current_marketplace_design_index + 1
		var design_id := str(selected_design.get("id", ""))
		var asset_type := str(selected_design.get("asset_type", "fence"))
		var is_gate_design := asset_type == "gate"
		var is_ground_design := asset_type == "ground"
		var is_security_design := asset_type == "security"
		var title := _label(
			str(selected_design.get("name", "Design")),
			14 if compact else 18,
			TEXT_MAIN,
			HORIZONTAL_ALIGNMENT_CENTER
		)
		title.name = ("SecurityBuildingTitle_" if is_security_design else ("GroundTitle_" if is_ground_design else ("GateTitle_" if is_gate_design else "FenceTitle_"))) + design_id
		title.set_meta("marketplace_selected_design_title", true)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_apply_menu_3d_label(title, 1)
		details.add_child(title)

		var descriptor := _label(
			str(selected_design.get("descriptor", "")),
			8 if compact else 9,
			ACCENT_SOFT,
			HORIZONTAL_ALIGNMENT_CENTER
		)
		descriptor.name = "MarketplaceSelectedDesignDescriptor"
		descriptor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(descriptor)

		var description := _label(
			str(selected_design.get("description", "")),
			8 if compact else 10,
			TEXT_MUTED,
			HORIZONTAL_ALIGNMENT_CENTER
		)
		description.name = ("SecurityBuildingDescription_" if is_security_design else ("GroundDescription_" if is_ground_design else ("GateDescription_" if is_gate_design else "FenceDescription_"))) + design_id
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.max_lines_visible = 3
		details.add_child(description)

		var upgrade_cost := int(selected_design.get("upgrade_cost", 0))
		var cost_text := ""
		var action_text := ""
		var action_enabled := false
		var gate_duration_days := int(selected_design.get("duration_days", 0))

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
			var gate_price := int(selected_design.get("price", 0))
			var installed_gate_id := str(owned_plot_gates.get(active_plot_id, ""))
			var pending_plot_id := str(pending_owned_plot_gate.get("plot_id", ""))
			if not pending_owned_plot_gate.is_empty():
				if pending_plot_id == active_plot_id:
					var pending_design_name := str(pending_owned_plot_gate.get("design_name", "SELECTED GATE")).to_upper()
					var progress_percent := clampi(int(pending_owned_plot_gate.get("construction_progress_percent", 0)), 0, 100)
					var days_remaining := maxf(float(pending_owned_plot_gate.get("construction_days_remaining", gate_duration_days)), 0.0)
					var display_days_remaining := floorf(days_remaining * 10.0 + 0.5) / 10.0
					cost_text = "%s INSTALLATION · %d%% · %.1f DAYS LEFT" % [pending_design_name, progress_percent, display_days_remaining]
					action_text = "GATE INSTALLATION IN PROGRESS"
				elif installed_gate_id == design_id:
					cost_text = "INSTALLED ON THIS PLOT"
					action_text = "CURRENT PLOT GATE"
				else:
					cost_text = "ANOTHER PLOT GATE INSTALLATION IS IN PROGRESS"
					action_text = "ANOTHER INSTALLATION IS PENDING"
			elif installed_gate_id == design_id:
				cost_text = "INSTALLED ON THIS PLOT"
				action_text = "CURRENT PLOT GATE"
			else:
				cost_text = "PURCHASE PRICE  " + _format_upgrade_cost(gate_price) + "  ·  INSTALLATION " + str(gate_duration_days) + " DAYS"
				action_text = "PURCHASE GATE"
				action_enabled = gate_price > 0 and gate_duration_days > 0
		elif is_security_design:
			var security_price := int(selected_design.get("price", 0))
			var security_duration := int(selected_design.get("duration_days", 0))
			var installed_security_id := str(owned_security_buildings.get(active_plot_id, ""))
			var pending_security_plot_id := str(pending_security_building.get("plot_id", ""))
			var pending_security_id := str(pending_security_building.get("design_id", ""))
			if not pending_security_building.is_empty():
				if pending_security_plot_id == active_plot_id and pending_security_id == design_id:
					var security_progress := clampi(int(pending_security_building.get("construction_progress_percent", 0)), 0, 100)
					var security_days_left := maxf(float(pending_security_building.get("construction_days_remaining", security_duration)), 0.0)
					cost_text = "CONSTRUCTION · %d%% · %.1f DAYS LEFT" % [security_progress, security_days_left]
					action_text = "BUILDING UNDER CONSTRUCTION"
				elif installed_security_id == design_id:
					cost_text = "COMPLETED ON THIS PLOT"
					action_text = "SECURITY BUILDING COMPLETE"
				else:
					cost_text = "ANOTHER SECURITY BUILDING PROJECT IS IN PROGRESS"
					action_text = "CONSTRUCTION ALREADY ACTIVE"
			elif not installed_security_id.is_empty():
				cost_text = "A SECURITY BUILDING IS ALREADY INSTALLED ON THIS PLOT"
				action_text = "PLOT ALREADY HAS A SECURITY BUILDING"
			elif security_price > available_balance:
				cost_text = "PRICE  " + _format_upgrade_cost(security_price) + "  ·  INSUFFICIENT FUNDS"
				action_text = "INSUFFICIENT COMPANY FUNDS"
			else:
				cost_text = "PURCHASE PRICE  " + _format_upgrade_cost(security_price) + "  ·  CONSTRUCTION " + str(security_duration) + " DAYS"
				action_text = "BUILD SECURITY BUILDING"
				action_enabled = security_price > 0 and security_duration > 0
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

		var cost_label := _label(cost_text, 8 if compact else 9, ACCENT_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		cost_label.name = ("SecurityBuildingCost_" if is_security_design else ("GroundUpgradeCost_" if is_ground_design else ("GatePurchaseCost_" if is_gate_design else "FenceUpgradeCost_"))) + design_id
		cost_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(cost_label)
		var balance_label := _label(
			"AVAILABLE BALANCE  " + _format_upgrade_cost(int(available_balance)),
			8 if compact else 9,
			TEXT_MAIN,
			HORIZONTAL_ALIGNMENT_CENTER
		)
		balance_label.name = "FenceAvailableBalance"
		details.add_child(balance_label)

		var upgrade_button := _make_button(action_text, action_enabled)
		upgrade_button.name = ("SelectSecurityBuildingButton_" + design_id) if is_security_design else (("SelectGroundUpgradeButton_" + design_id) if is_ground_design else (("SelectGatePurchaseButton_" + design_id) if is_gate_design else ("SelectFenceUpgradeButton_%02d" % design_number)))
		upgrade_button.custom_minimum_size = Vector2(0.0, 34.0 if compact else 42.0)
		upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		upgrade_button.disabled = not action_enabled
		upgrade_button.add_theme_font_size_override("font_size", 10 if compact else 11)
		_style_marketplace_action_button(upgrade_button, action_enabled, 10 if compact else 11)
		if action_enabled:
			if is_ground_design:
				upgrade_button.pressed.connect(_emit_ground_upgrade_request.bind(design_id, int(selected_design.get("price", 0)), int(selected_design.get("duration_days", 0)), active_plot_id))
			elif is_gate_design:
				upgrade_button.pressed.connect(_emit_gate_purchase_request.bind(design_id, int(selected_design.get("price", 0)), gate_duration_days, active_plot_id))
			elif is_security_design:
				upgrade_button.pressed.connect(_emit_security_building_purchase_request.bind(design_id, int(selected_design.get("price", 0)), gate_duration_days, active_plot_id))
			else:
				upgrade_button.pressed.connect(_emit_fence_upgrade_request.bind(design_number, upgrade_cost))
		details.add_child(upgrade_button)

		if current_catalogue_category_id == "utilities":
			_set_utility_design_metadata(design_id, current_marketplace_design_index)
		elif current_catalogue_category_id == "security_building":
			_set_security_design_metadata(design_id, current_marketplace_design_index)

	marketplace_navigation_bar = HBoxContainer.new()
	marketplace_navigation_bar.name = "MarketplaceWorksiteNavigation"
	marketplace_navigation_bar.anchor_left = 0.0
	marketplace_navigation_bar.anchor_right = 1.0
	marketplace_navigation_bar.anchor_top = 1.0
	marketplace_navigation_bar.anchor_bottom = 1.0
	marketplace_navigation_bar.offset_left = 0.0
	marketplace_navigation_bar.offset_right = 0.0
	marketplace_navigation_bar.offset_top = -58.0
	marketplace_navigation_bar.offset_bottom = 0.0
	marketplace_navigation_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marketplace_navigation_bar.add_theme_constant_override("separation", 0)
	canvas.add_child(marketplace_navigation_bar)

	marketplace_previous_button = GlassArrowButton.new()
	marketplace_previous_button.name = "MarketplacePreviousButton"
	marketplace_previous_button.points_right = false
	marketplace_previous_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	marketplace_previous_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marketplace_previous_button.disabled = current_catalogue_designs.size() <= 1
	marketplace_previous_button.pressed.connect(_on_marketplace_previous_pressed)
	marketplace_navigation_bar.add_child(marketplace_previous_button)

	var left_navigation_spacer := Control.new()
	left_navigation_spacer.name = "MarketplaceNavigationLeftSpacer"
	left_navigation_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_navigation_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marketplace_navigation_bar.add_child(left_navigation_spacer)

	marketplace_selection_counter = _label(
		"DESIGN %02d / %02d" % [current_marketplace_design_index + 1, current_catalogue_designs.size()] if not current_catalogue_designs.is_empty() else "DESIGN 00 / 00",
		8 if compact else 9,
		ACCENT_SOFT,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	marketplace_selection_counter.name = "MarketplaceSelectionCounter"
	marketplace_selection_counter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	marketplace_navigation_bar.add_child(marketplace_selection_counter)

	var right_navigation_spacer := Control.new()
	right_navigation_spacer.name = "MarketplaceNavigationRightSpacer"
	right_navigation_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_navigation_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marketplace_navigation_bar.add_child(right_navigation_spacer)

	marketplace_next_button = GlassArrowButton.new()
	marketplace_next_button.name = "MarketplaceNextButton"
	marketplace_next_button.points_right = true
	marketplace_next_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	marketplace_next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marketplace_next_button.disabled = current_catalogue_designs.size() <= 1
	marketplace_next_button.pressed.connect(_on_marketplace_next_pressed)
	marketplace_navigation_bar.add_child(marketplace_next_button)

	canvas.resized.connect(_apply_marketplace_worksite_layout)
	_apply_marketplace_worksite_layout()
	set_meta("marketplace_design_count", current_catalogue_designs.size())
	set_meta("current_marketplace_design_index", current_marketplace_design_index)
	set_meta("marketplace_preview_centered", true)
	set_meta("marketplace_preview_layout", "60:40")
	set_meta("marketplace_navigation", "bottom_edge_previous_next_glass_arrows")
	set_meta("marketplace_worksite_header_alignment", "back_left_category_right")
	set_meta("marketplace_details_background", "shared_page_background")


func _apply_marketplace_worksite_layout(_canvas_size: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(marketplace_worksite_layout):
		return
	if not is_instance_valid(marketplace_preview_region) or not is_instance_valid(marketplace_details_panel):
		return
	var viewport_size := get_viewport_rect().size
	var is_wide := viewport_size.x >= viewport_size.y and viewport_size.x >= 700.0
	marketplace_worksite_layout.vertical = not is_wide
	if is_wide:
		marketplace_preview_region.size_flags_stretch_ratio = 1.5
		marketplace_details_panel.size_flags_stretch_ratio = 1.0
		marketplace_preview_region.custom_minimum_size = Vector2.ZERO
		marketplace_details_panel.custom_minimum_size = Vector2(280.0, 0.0)
		set_meta("marketplace_preview_layout", "60:40")
		set_meta("marketplace_preview_ratio", 1.5)
		set_meta("marketplace_details_ratio", 1.0)
	else:
		marketplace_preview_region.size_flags_stretch_ratio = 1.0
		marketplace_details_panel.size_flags_stretch_ratio = 0.92
		marketplace_preview_region.custom_minimum_size = Vector2(0.0, maxf(150.0, viewport_size.y * 0.22))
		marketplace_details_panel.custom_minimum_size = Vector2(0.0, maxf(220.0, viewport_size.y * 0.30))
		set_meta("marketplace_preview_layout", "stacked")
		set_meta("marketplace_preview_ratio", 1.0)
		set_meta("marketplace_details_ratio", 0.92)


func _marketplace_category_title(category_id: String) -> String:
	match category_id:
		"main_building":
			return "MAIN BUILDING"
		"hotels":
			return "HOTELS"
		"security_building":
			return "SECURITY BUILDING"
		"utilities":
			return "UTILITIES"
	return "MARKETPLACE"


func _set_utility_design_metadata(design_id: String, design_index: int) -> void:
	if category_id_is_utilities():
		set_meta("current_utilities_design_id", design_id)
		set_meta("current_utilities_design_index", design_index)
	if is_instance_valid(marketplace_preview):
		marketplace_preview.set_meta("selected_design_id", design_id)
		marketplace_preview.set_meta("marketplace_centered_preview", true)
		if current_catalogue_category_id == "utilities":
			var ground_design := not GroundSurfaceLibraryScript.get_design(design_id).is_empty()
			var gate_design := not GateAssetsScript.get_design(design_id).is_empty()
			marketplace_preview.name = "UtilityGround3DPreview" if ground_design else ("UtilityGate3DPreview" if gate_design else "UtilityFence3DPreview")
			set_meta("current_utilities_design_type", "ground" if ground_design else ("gate" if gate_design else "fence"))


func _emit_gate_purchase_request(design_id: String, cost: int, duration_days: int, plot_id: String) -> void:
	gate_purchase_requested.emit(design_id, cost, duration_days, plot_id)


func _emit_ground_upgrade_request(ground_id: String, cost: int, duration_days: int, plot_id: String) -> void:
	ground_upgrade_requested.emit(ground_id, cost, duration_days, plot_id)


func _set_security_design_metadata(design_id: String, design_index: int) -> void:
	current_security_design_index = design_index
	set_meta("current_security_design_id", design_id)
	set_meta("current_security_design_index", design_index)
	if is_instance_valid(marketplace_preview):
		marketplace_preview.set_meta("security_building_design_id", design_id)
		marketplace_preview.set_meta("actual_walk_in_building", true)


func _emit_security_building_purchase_request(design_id: String, cost: int, duration_days: int, plot_id: String) -> void:
	security_building_purchase_requested.emit(design_id, cost, duration_days, plot_id)


func category_id_is_utilities() -> bool:
	return current_catalogue_category_id == "utilities"


func _on_marketplace_previous_pressed() -> void:
	_navigate_marketplace_design(-1)


func _on_marketplace_next_pressed() -> void:
	_navigate_marketplace_design(1)


func _navigate_marketplace_design(direction: int) -> void:
	if current_catalogue_designs.size() <= 1:
		return
	current_marketplace_design_index = posmod(current_marketplace_design_index + direction, current_catalogue_designs.size())
	if current_catalogue_category_id == "utilities":
		current_utilities_design_index = current_marketplace_design_index
	elif current_catalogue_category_id == "security_building":
		current_security_design_index = current_marketplace_design_index
	_show_catalogue_worksite(current_catalogue_category_id)


func _create_empty_marketplace_preview(category_id: String) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.name = "MarketplaceEmpty3DPreview"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_meta("actual_3d_preview", true)
	container.set_meta("empty_design_stage", true)
	container.set_meta("category_id", category_id)

	var viewport := SubViewport.new()
	viewport.name = "MarketplaceEmpty3DViewport"
	viewport.size = Vector2i(640, 420)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#C8C1B5")
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	viewport.add_child(environment_node)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, -26.0, 0.0)
	key_light.light_color = Color("#F4EBDD")
	key_light.light_energy = 1.0
	key_light.shadow_enabled = false
	viewport.add_child(key_light)

	var isolated_model_stage := Node3D.new()
	isolated_model_stage.name = "MarketplaceIsolatedModelStage"
	viewport.add_child(isolated_model_stage)

	var camera := Camera3D.new()
	camera.name = "MarketplaceEmptyShowroomCamera"
	camera.position = Vector3(4.8, 3.2, 6.5)
	camera.fov = 42.0
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.55, 0.0), Vector3.UP)
	viewport.add_child(camera)
	camera.current = true
	return container


func _create_gate_preview(design_id: String) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.name = "UtilityGate3DPreview"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_meta("gate_design_id", design_id)
	container.set_meta("actual_3d_preview", true)

	var viewport := SubViewport.new()
	viewport.name = "GatePreviewViewport_" + design_id
	viewport.size = Vector2i(640, 360)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D8D0BE")
	environment.ambient_light_energy = 0.68
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	viewport.add_child(environment_node)

	var key_light := DirectionalLight3D.new()
	key_light.name = "GatePreviewKeyLight"
	key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key_light.light_color = Color("#FFF0D9")
	key_light.light_energy = 1.1
	key_light.shadow_enabled = false
	viewport.add_child(key_light)

	var model_root := Node3D.new()
	model_root.name = "GatePreviewModel_" + design_id
	model_root.set_meta("gate_design_id", design_id)
	viewport.add_child(model_root)

	var ground := MeshInstance3D.new()
	ground.name = "GatePreviewGround"
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(12.0, 5.5)
	ground.mesh = ground_mesh
	ground.position.y = -0.06
	ground.material_override = _preview_material(Color("#304237"), 0.96)
	model_root.add_child(ground)
	var gate_model := GateAssetsScript.create_gate_model(design_id, false)
	if is_instance_valid(gate_model):
		model_root.add_child(gate_model)

	var camera := Camera3D.new()
	camera.name = "GatePreviewCamera"
	camera.position = Vector3(9.5, 5.6, 11.5)
	camera.fov = 42.0
	camera.near = 0.05
	camera.far = 80.0
	camera.look_at_from_position(camera.position, Vector3(0.0, 1.30, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)
	viewport.set_meta("gate_design_id", design_id)
	return container


func _create_security_building_preview(design_id: String) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.name = "SecurityBuilding3DPreview"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_meta("actual_3d_preview", true)
	container.set_meta("actual_walk_in_building", true)
	container.set_meta("security_building_design_id", design_id)
	var viewport := SubViewport.new()
	viewport.name = "SecurityBuildingPreviewViewport_" + design_id
	viewport.size = Vector2i(720, 480)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D8D0BE")
	environment.ambient_light_energy = 0.78
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	viewport.add_child(environment_node)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	key_light.light_color = Color("#FFF0D9")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = false
	viewport.add_child(key_light)
	var model: Node3D = SecurityBuildingAssetsScript.create_building_model(design_id, 1.0, false)
	if is_instance_valid(model):
		model.name = "SecurityBuildingPreviewModel"
		viewport.add_child(model)
	var design: Dictionary = SecurityBuildingAssetsScript.get_design(design_id)
	var preview_span := maxf(float(design.get("width", 10.0)), float(design.get("depth", 8.0)))
	var camera := Camera3D.new()
	camera.name = "SecurityBuildingPreviewCamera"
	camera.position = Vector3(preview_span * 1.15, preview_span * 0.82, preview_span * 1.35)
	camera.fov = 43.0
	camera.near = 0.05
	camera.far = 120.0
	camera.look_at_from_position(camera.position, Vector3(0.0, 2.0, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)
	return container


func _create_ground_preview(design_id: String) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_meta("ground_design_id", design_id)
	container.set_meta("actual_3d_preview", true)

	var viewport := SubViewport.new()
	viewport.name = "GroundPreviewViewport_" + design_id
	viewport.size = Vector2i(640, 360)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D8D0BE")
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	viewport.add_child(environment_node)

	var key_light := DirectionalLight3D.new()
	key_light.name = "GroundPreviewKeyLight"
	key_light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	key_light.light_color = Color("#FFF0D9")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = false
	viewport.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "GroundPreviewFillLight"
	fill_light.position = Vector3(-3.0, 3.0, 4.0)
	fill_light.light_color = Color("#C7D8D8")
	fill_light.light_energy = 0.34
	fill_light.omni_range = 9.0
	fill_light.shadow_enabled = false
	viewport.add_child(fill_light)

	var model_root := Node3D.new()
	model_root.name = "GroundPreviewModel_" + design_id
	model_root.set_meta("ground_design_id", design_id)
	viewport.add_child(model_root)

	var surface := MeshInstance3D.new()
	surface.name = "GroundPreviewSurface_" + design_id
	var surface_mesh := PlaneMesh.new()
	surface_mesh.size = Vector2(11.0, 7.2)
	surface_mesh.subdivide_width = 1
	surface_mesh.subdivide_depth = 1
	surface.mesh = surface_mesh
	surface.position.y = 0.06
	surface.material_override = GroundSurfaceLibraryScript.create_material(design_id)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(surface)

	var edge_material := _preview_material(Color("#383B3C"), 0.96)
	var edge_specs := [
		{"size": Vector3(11.0, 0.10, 0.12), "position": Vector3(0.0, 0.0, -3.62)},
		{"size": Vector3(11.0, 0.10, 0.12), "position": Vector3(0.0, 0.0, 3.62)},
		{"size": Vector3(0.12, 0.10, 7.2), "position": Vector3(-5.5, 0.0, 0.0)},
		{"size": Vector3(0.12, 0.10, 7.2), "position": Vector3(5.5, 0.0, 0.0)}
	]
	for edge_index in range(edge_specs.size()):
		var edge := MeshInstance3D.new()
		edge.name = "GroundPreviewEdge_%02d" % edge_index
		var edge_mesh := BoxMesh.new()
		edge_mesh.size = edge_specs[edge_index]["size"]
		edge.mesh = edge_mesh
		edge.position = edge_specs[edge_index]["position"]
		edge.material_override = edge_material
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model_root.add_child(edge)

	var camera := Camera3D.new()
	camera.name = "GroundPreviewCamera"
	camera.position = Vector3(9.4, 6.8, 10.6)
	camera.fov = 43.0
	camera.near = 0.05
	camera.far = 80.0
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.0, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)
	viewport.set_meta("ground_design_id", design_id)
	return container


func _create_fence_preview(design_id: String) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_meta("fence_design_id", design_id)
	container.set_meta("actual_3d_preview", true)

	var viewport := SubViewport.new()
	viewport.name = "FencePreviewViewport_" + design_id
	viewport.size = Vector2i(640, 360)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D8D0BE")
	environment.ambient_light_energy = 0.68
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	viewport.add_child(environment_node)

	var key_light := DirectionalLight3D.new()
	key_light.name = "FencePreviewKeyLight"
	key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key_light.light_color = Color("#FFF0D9")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = false
	viewport.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "FencePreviewFillLight"
	fill_light.position = Vector3(-2.8, 2.1, 3.0)
	fill_light.light_color = Color("#B8D4D5")
	fill_light.light_energy = 0.42
	fill_light.omni_range = 8.0
	fill_light.shadow_enabled = false
	viewport.add_child(fill_light)

	var model_root := Node3D.new()
	model_root.name = "FencePreviewModel_" + design_id
	model_root.set_meta("fence_design_id", design_id)
	viewport.add_child(model_root)

	_add_preview_ground(model_root)
	match design_id:
		"wooden":
			_build_wooden_fence_preview(model_root)
		"concrete_block":
			_build_concrete_block_fence_preview(model_root)
		"modern_steel":
			_build_modern_steel_fence_preview(model_root)
		"premium_architectural":
			_build_premium_fence_preview(model_root)
		_:
			_build_wooden_fence_preview(model_root)

	var camera := Camera3D.new()
	camera.name = "FencePreviewCamera"
	camera.position = Vector3(4.4, 2.7, 6.0)
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 80.0
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.82, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	viewport.set_meta("fence_design_id", design_id)
	return container


func _add_preview_ground(parent: Node3D) -> void:
	var ground := MeshInstance3D.new()
	ground.name = "PreviewGround"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(6.0, 3.8)
	ground.mesh = mesh
	ground.position = Vector3(0.0, -0.055, 0.0)
	ground.material_override = _preview_material(Color("#304237"), 0.96)
	parent.add_child(ground)

	var concrete_strip := MeshInstance3D.new()
	concrete_strip.name = "FenceDisplayFoundation"
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(4.55, 0.10, 0.48)
	concrete_strip.mesh = strip_mesh
	concrete_strip.position = Vector3(0.0, 0.0, 0.0)
	concrete_strip.material_override = _preview_material(Color("#77766D"), 0.88)
	parent.add_child(concrete_strip)


func _build_wooden_fence_preview(parent: Node3D) -> void:
	var post_material := _preview_material(Color("#69472F"), 0.92)
	var rail_material := _preview_material(Color("#96683F"), 0.9)
	var board_material := _preview_material(Color("#B4814E"), 0.88)
	var dark_board_material := _preview_material(Color("#986A40"), 0.9)

	for post_index in range(3):
		var x := -2.0 + float(post_index) * 2.0
		_add_preview_box(parent, "WoodPost_%02d" % post_index, Vector3(0.17, 1.62, 0.17), Vector3(x, 0.82, 0.0), post_material)

	for rail_index in range(3):
		var y := 0.38 + float(rail_index) * 0.48
		_add_preview_box(parent, "WoodRail_%02d" % rail_index, Vector3(4.05, 0.11, 0.13), Vector3(0.0, y, 0.0), rail_material)

	for board_index in range(21):
		var x := -1.92 + float(board_index) * 0.192
		var board_surface := board_material if board_index % 3 != 1 else dark_board_material
		_add_preview_box(parent, "WoodBoard_%02d" % board_index, Vector3(0.105, 1.16, 0.075), Vector3(x, 0.86, 0.105), board_surface)


func _build_concrete_block_fence_preview(parent: Node3D) -> void:
	var block_material := _preview_material(Color("#A5A49B"), 0.94)
	var alternate_block_material := _preview_material(Color("#8D8F8A"), 0.96)
	var pier_material := _preview_material(Color("#777A75"), 0.9)
	var cap_material := _preview_material(Color("#B8B7AE"), 0.82)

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
	var steel_material := _preview_material(Color("#3E484C"), 0.34, 0.78)
	var rail_material := _preview_material(Color("#68767A"), 0.28, 0.72)
	var concrete_material := _preview_material(Color("#777970"), 0.92)

	for post_index in range(3):
		var x := -2.0 + float(post_index) * 2.0
		_add_preview_box(parent, "SteelPostFooting_%02d" % post_index, Vector3(0.34, 0.18, 0.34), Vector3(x, 0.12, 0.0), concrete_material)
		_add_preview_box(parent, "SteelPost_%02d" % post_index, Vector3(0.13, 1.65, 0.13), Vector3(x, 0.94, 0.0), steel_material)

	_add_preview_box(parent, "SteelTopRail", Vector3(4.15, 0.11, 0.14), Vector3(0.0, 1.67, 0.0), rail_material)
	_add_preview_box(parent, "SteelBottomRail", Vector3(4.15, 0.10, 0.14), Vector3(0.0, 0.34, 0.0), rail_material)

	for bar_index in range(25):
		var x := -1.91 + float(bar_index) * 0.159
		_add_preview_box(parent, "SteelSecurityBar_%02d" % bar_index, Vector3(0.052, 1.27, 0.075), Vector3(x, 1.0, 0.0), steel_material)


func _build_premium_fence_preview(parent: Node3D) -> void:
	var plinth_material := _preview_material(Color("#555C5A"), 0.7, 0.24)
	var frame_material := _preview_material(Color("#A7A99F"), 0.24, 0.82)
	var glass_material: Material = ArchitecturalGlassLibrary.create_material()
	var slat_material := _preview_material(Color("#303A3C"), 0.3, 0.8)
	var accent_material := _preview_material(Color("#D2A15C"), 0.24, 0.68)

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


func _emit_fence_upgrade_request(level: int, cost: int) -> void:
	fence_upgrade_requested.emit(level, cost)


func _format_upgrade_cost(amount: int) -> String:
	var digits := str(maxi(amount, 0))
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits.substr(index, 1)
	return "$" + formatted


func _make_button(text_value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#805821") if primary else Color("#202326")
	normal.border_color = ACCENT
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#956A2E") if primary else Color("#2A2E30")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button


func _label(value: String, font_size: int, color: Color, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = alignment as HorizontalAlignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	return label


func _clear_content() -> void:
	category_grid = null
	utility_design_selector = null
	marketplace_worksite_layout = null
	marketplace_preview_region = null
	marketplace_details_panel = null
	marketplace_preview_center = null
	marketplace_preview = null
	marketplace_previous_button = null
	marketplace_next_button = null
	marketplace_navigation_bar = null
	marketplace_selection_counter = null
	for child in content_body.get_children():
		content_body.remove_child(child)
		child.queue_free()


func _is_portrait() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.x < viewport_size.y * 1.25


func _on_back_pressed() -> void:
	if current_page != "projects":
		_show_category_page()
	else:
		back_requested.emit()
