extends Control

signal back_requested
signal fence_upgrade_requested(level: int, cost: int)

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

var frame_container: MarginContainer
var page_root: VBoxContainer
var content_body: VBoxContainer
var back_button: Button
var category_grid: GridContainer
var utility_design_selector: GridContainer
var current_page := "projects"
var current_fence_level := 1
var current_utilities_design_index := 0
var pending_fence_upgrade: Dictionary = {}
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


func _ready() -> void:
	set_meta("project_dashboard_version", "four_category_marketplace_stage_one")
	set_meta("marketplace_category_count", 4)
	set_meta("fence_catalogue_count", FENCE_DESIGNS.size())
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()
	_show_category_page()
	resized.connect(_on_dashboard_resized)


func _build_shell() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Match the Create and Research category pages: preserve the existing
	# scene backdrop and apply only their shared photographic vignette.
	var vignette := ColorRect.new()
	vignette.name = "ProjectDevelopmentVignette"
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_meta("shared_background_pattern", "create_research_photographic_vignette")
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
	vignette.material = vignette_material
	add_child(vignette)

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

	var top_bar := HBoxContainer.new()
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
			current_utilities_design_index = clampi(current_utilities_design_index, 0, FENCE_DESIGNS.size() - 1)
			_show_utilities_catalogue()
		"main_building", "hotels", "security_building":
			_show_empty_category(category_id)
		_:
			_show_category_page()


func _show_empty_category(category_id: String) -> void:
	current_page = category_id
	set_meta("active_page", current_page)
	set_meta("active_category", category_id)
	_clear_content()

	var category_title := "MAIN BUILDING"
	var category_description := "Offices, workshops, skyscrapers, headquarters and other company buildings."
	match category_id:
		"hotels":
			category_title = "HOTELS"
			category_description = "Lodges and hotel designs in different sizes and architectural styles."
		"security_building":
			category_title = "SECURITY BUILDING"
			category_description = "Guardhouses, security offices and campus monitoring structures."


	var intro := VBoxContainer.new()
	intro.add_theme_constant_override("separation", 3)
	content_body.add_child(intro)
	var page_heading := _label(category_title + " CATALOGUE", 18, TEXT_MAIN)
	page_heading.add_theme_font_size_override("font_size", 18)
	intro.add_child(page_heading)
	var description := _label(category_description, 12, TEXT_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_child(description)

	var empty_panel := PanelContainer.new()
	empty_panel.name = "MarketplaceEmptyState"
	empty_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty_panel.add_theme_stylebox_override("panel", _make_panel_style())
	content_body.add_child(empty_panel)

	var empty_content := VBoxContainer.new()
	empty_content.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty_content.add_theme_constant_override("separation", 10)
	empty_panel.add_child(empty_content)

	var symbol_text := "▥"
	if category_id == "hotels":
		symbol_text = "⌂"
	elif category_id == "security_building":
		symbol_text = "⬡"
	var symbol := _label(symbol_text, 42, ACCENT_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	empty_content.add_child(symbol)

	var empty_title := _label("NO DESIGNS ADDED YET", 17, TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
	empty_title.name = "MarketplaceEmptyStateTitle"
	empty_title.add_theme_font_size_override("font_size", 17)
	empty_content.add_child(empty_title)

	var empty_description := _label(
		"Our original 3D designs will appear here as separate marketplace items when they are created.",
		11,
		TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	empty_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_content.add_child(empty_description)


func _show_utilities_catalogue() -> void:
	current_page = "utilities"
	set_meta("active_page", current_page)
	set_meta("active_category", "utilities")
	current_utilities_design_index = clampi(current_utilities_design_index, 0, FENCE_DESIGNS.size() - 1)
	var design: Dictionary = FENCE_DESIGNS[current_utilities_design_index]
	var design_id := str(design.get("id", "wooden"))

	_clear_content()

	var intro := HBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_theme_constant_override("separation", 10)
	content_body.add_child(intro)

	var intro_stack := VBoxContainer.new()
	intro_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_stack.add_theme_constant_override("separation", 2)
	intro.add_child(intro_stack)
	var utilities_heading := _label("UTILITIES  /  INFRASTRUCTURE MARKETPLACE", 16, TEXT_MAIN)
	utilities_heading.add_theme_font_size_override("font_size", 16)
	intro_stack.add_child(utilities_heading)
	var subtitle := _label(
		"Choose a design below to inspect its 3D model. Fence construction and upgrade progression remain connected to the existing campus system.",
		10,
		TEXT_MUTED
	)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_stack.add_child(subtitle)

	var design_count := _label("4 FENCE DESIGNS", 9, TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT)
	design_count.custom_minimum_size.x = 104.0
	intro.add_child(design_count)

	var stage := PanelContainer.new()
	stage.name = "UtilityFenceDesignStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_theme_stylebox_override("panel", _make_panel_style())
	content_body.add_child(stage)

	var stage_layout: BoxContainer
	if _is_portrait():
		stage_layout = VBoxContainer.new()
	else:
		stage_layout = HBoxContainer.new()
	stage_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_layout.add_theme_constant_override("separation", 14)
	stage.add_child(stage_layout)

	var preview := _create_fence_preview(design_id)
	preview.name = "UtilityFence3DPreview"
	preview.custom_minimum_size = Vector2(0.0, 220.0) if _is_portrait() else Vector2(360.0, 270.0)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.set_meta("selected_design_id", design_id)
	stage_layout.add_child(preview)

	var details := VBoxContainer.new()
	details.name = "UtilityFenceDesignDetails"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.custom_minimum_size.x = 250.0 if not _is_portrait() else 0.0
	details.add_theme_constant_override("separation", 7)
	stage_layout.add_child(details)

	var design_number := current_utilities_design_index + 1
	details.add_child(_label("FENCE DESIGN  %02d" % design_number, 9, ACCENT_SOFT))

	var title := _label(str(design.get("name", "Fence Design")), 21, TEXT_MAIN)
	title.name = "FenceTitle_" + design_id
	title.add_theme_font_size_override("font_size", 21)
	details.add_child(title)
	details.add_child(_label(str(design.get("descriptor", "")), 9, ACCENT_SOFT))

	var description := _label(str(design.get("description", "")), 11, TEXT_MUTED)
	description.name = "FenceDescription_" + design_id
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(description)

	var detail_spacer := Control.new()
	detail_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(detail_spacer)

	var level_number := current_utilities_design_index + 1
	var upgrade_cost := int(design.get("upgrade_cost", 0))
	var cost_text := "CURRENTLY INSTALLED" if level_number == current_fence_level else "FULL UPGRADE COST  " + _format_upgrade_cost(upgrade_cost)
	var action_text := "CURRENT FENCE"
	var action_enabled := false

	if not pending_fence_upgrade.is_empty():
		if int(pending_fence_upgrade.get("level", 0)) == level_number:
			var stage_name := str(pending_fence_upgrade.get("construction_phase", "demolition")).to_upper()
			var progress_percent := clampi(int(pending_fence_upgrade.get("construction_progress_percent", 0)), 0, 100)
			var days_remaining := maxf(float(pending_fence_upgrade.get("construction_days_remaining", pending_fence_upgrade.get("duration_days", 0))), 0.0)
			cost_text = "%s · %d%% · %.1f DAYS LEFT" % [stage_name, progress_percent, days_remaining]
			action_text = "CONSTRUCTION IN PROGRESS"
		elif level_number == current_fence_level:
			cost_text = "CURRENTLY INSTALLED"
			action_text = "CURRENT FENCE"
		elif level_number < current_fence_level:
			cost_text = "ALREADY INSTALLED PREVIOUSLY"
			action_text = "PREVIOUS DESIGN"
		else:
			cost_text = "ANOTHER FENCE UPGRADE IS PENDING"
			action_text = "UPGRADE PENDING"
	elif level_number < current_fence_level:
		cost_text = "ALREADY INSTALLED PREVIOUSLY"
		action_text = "PREVIOUS DESIGN"
	elif level_number == current_fence_level:
		cost_text = "CURRENTLY INSTALLED"
		action_text = "CURRENT FENCE"
	elif level_number == current_fence_level + 1:
		action_text = "SELECT UPGRADE"
		action_enabled = true
	else:
		action_text = "LOCKED · SELECT THE NEXT FENCE DESIGN"

	var cost_label := _label(cost_text, 9, ACCENT_SOFT)
	cost_label.name = "FenceUpgradeCost_" + design_id
	details.add_child(cost_label)
	details.add_child(_label("AVAILABLE BALANCE  " + _format_upgrade_cost(int(available_balance)), 9, TEXT_MAIN))

	var upgrade_button := _make_button(action_text, action_enabled)
	upgrade_button.name = "SelectFenceUpgradeButton_%02d" % level_number
	upgrade_button.custom_minimum_size = Vector2(0.0, 40.0)
	upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_button.disabled = not action_enabled
	upgrade_button.add_theme_font_size_override("font_size", 10)
	if action_enabled:
		upgrade_button.pressed.connect(_emit_fence_upgrade_request.bind(level_number, upgrade_cost))
	details.add_child(upgrade_button)

	stage.set_meta("fence_design_id", design_id)
	stage.set_meta("selected_fence_design_index", current_utilities_design_index)

	var selector_stack := VBoxContainer.new()
	selector_stack.name = "UtilityFenceSelector"
	selector_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector_stack.add_theme_constant_override("separation", 6)
	content_body.add_child(selector_stack)
	selector_stack.add_child(_label("SELECT A FENCE DESIGN", 9, ACCENT_SOFT))

	utility_design_selector = GridContainer.new()
	utility_design_selector.name = "UtilityFenceDesignToggles"
	utility_design_selector.columns = FENCE_DESIGNS.size()
	utility_design_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	utility_design_selector.add_theme_constant_override("h_separation", 8)
	utility_design_selector.add_theme_constant_override("v_separation", 0)
	utility_design_selector.set_meta("switches_single_3d_preview", true)
	selector_stack.add_child(utility_design_selector)

	for design_index in range(FENCE_DESIGNS.size()):
		var option: Dictionary = FENCE_DESIGNS[design_index]
		var option_id := str(option.get("id", ""))
		var toggle_label: String = str(["WOOD", "BLOCK", "STEEL", "PREMIUM"][design_index])
		var toggle := _make_button(toggle_label, design_index == current_utilities_design_index)
		toggle.name = "UtilityFenceToggle_" + option_id
		toggle.custom_minimum_size = Vector2(0.0, 42.0)
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.add_theme_font_size_override("font_size", 9)
		toggle.set_meta("design_id", option_id)
		toggle.set_meta("selected", design_index == current_utilities_design_index)
		toggle.pressed.connect(_select_utility_fence_design.bind(design_index))
		utility_design_selector.add_child(toggle)

	set_meta("current_utilities_design_id", design_id)
	set_meta("current_utilities_design_index", current_utilities_design_index)


func _select_utility_fence_design(design_index: int) -> void:
	if design_index < 0 or design_index >= FENCE_DESIGNS.size():
		return
	current_utilities_design_index = design_index
	_show_utilities_catalogue()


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
	viewport.transparent_bg = false
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#1B2823")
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
	var glass_material := _preview_material(Color(0.25, 0.46, 0.48, 0.48), 0.16, 0.45)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	surface_material: StandardMaterial3D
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
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BACKGROUND
	style.border_color = CARD_BORDER
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(15)
	style.shadow_color = Color(0.0, 0.018, 0.012, 0.38)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	style.anti_aliasing = true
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
