extends CanvasLayer

signal back_requested
signal create_building_requested(floor_count: int)

const TEXT_MAIN := Color("#EEE9DF")
const TEXT_MUTED := Color("#AAA49A")
const ACCENT := Color("#C58A3A")

var screen_root: Control
var frame_container: MarginContainer
var page_root: VBoxContainer
var top_bar: GridContainer
var back_button: Button
var title_label: Label
var create_building_button: Button
var workspace: Control
var floor_count_button: Button
var floor_selection_row: HBoxContainer
var floor_selection_title: Label
var confirm_modal: CanvasLayer
var selected_floor_count := 10
var floor_selection_draft := 10
var ui_scale := 1.0
var creation_pending := false


func configure(alert_modal: CanvasLayer, initial_floor_count: int) -> void:
	confirm_modal = alert_modal
	selected_floor_count = clampi(initial_floor_count, 1, 100)
	floor_selection_draft = selected_floor_count


func _ready() -> void:
	layer = 40
	set_meta("building_worksite_empty_state", false)
	set_meta("configuration_controls_added", true)
	set_meta("floor_count_configuration_available", true)
	ui_scale = _calculate_ui_scale()
	_build_shell()
	_build_configuration_controls()
	_apply_shell_layout()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_update_floor_count_display()


func _calculate_ui_scale() -> float:
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return 1.0
	return clampf(minf(viewport_size.x / 1152.0, viewport_size.y / 648.0), 0.68, 1.0)


func _is_narrow_layout() -> bool:
	var viewport_size := get_viewport().get_visible_rect().size
	return viewport_size.x < viewport_size.y * 1.25


func _scaled(value: float) -> float:
	return maxf(1.0, value * ui_scale)


func _scaled_font(value: int) -> int:
	return maxi(9, roundi(float(value) * ui_scale))


func _format_floor_count(value: int) -> String:
	return "1 FLOOR" if value == 1 else "%d FLOORS" % value


func _build_shell() -> void:
	screen_root = Control.new()
	screen_root.name = "BuildingWorksiteScreen"
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen_root)

	var background := ColorRect.new()
	background.name = "BuildingWorksiteBackground"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#111315")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(background)

	var atmosphere := ColorRect.new()
	atmosphere.name = "BuildingWorksiteAtmosphere"
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere.color = Color(0.075, 0.065, 0.052, 0.28)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(atmosphere)

	frame_container = MarginContainer.new()
	frame_container.name = "BuildingWorksiteFrame"
	frame_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.add_child(frame_container)

	page_root = VBoxContainer.new()
	page_root.name = "BuildingWorksitePage"
	page_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_container.add_child(page_root)

	top_bar = GridContainer.new()
	top_bar.name = "BuildingWorksiteTopBar"
	top_bar.columns = 3
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_theme_constant_override("h_separation", roundi(_scaled(18.0)))
	top_bar.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	page_root.add_child(top_bar)

	back_button = _button("‹  BACK", false, TEXT_MUTED)
	back_button.name = "BuildingWorksiteBackButton"
	back_button.custom_minimum_size = Vector2(_scaled(116.0), _scaled(48.0))
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(func(): back_requested.emit())
	top_bar.add_child(back_button)

	var title_stack := VBoxContainer.new()
	title_stack.name = "BuildingWorksiteTitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.add_theme_constant_override("separation", 1)
	top_bar.add_child(title_stack)

	title_label = Label.new()
	title_label.name = "BuildingWorksiteTitle"
	title_label.text = "BUILDING WORKSITE"
	title_label.add_theme_font_size_override("font_size", _scaled_font(20))
	title_label.add_theme_color_override("font_color", TEXT_MAIN)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_child(title_label)

	create_building_button = _button("CREATE BUILDING", true, ACCENT)
	create_building_button.name = "CreateBuildingButton"
	create_building_button.custom_minimum_size = Vector2(_scaled(170.0), _scaled(48.0))
	create_building_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	create_building_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	create_building_button.set_meta("creates_test_factory_preview", true)
	create_building_button.pressed.connect(_on_create_building_pressed)
	top_bar.add_child(create_building_button)

	var separator := ColorRect.new()
	separator.name = "BuildingWorksiteHeaderSeparator"
	separator.color = Color("#3B3832")
	separator.custom_minimum_size.y = 1.0
	separator.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_root.add_child(separator)

	workspace = Control.new()
	workspace.name = "BuildingWorksiteWorkspace"
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.set_meta("configuration_controls_added", true)
	page_root.add_child(workspace)


func _build_configuration_controls() -> void:
	var placement := CenterContainer.new()
	placement.name = "BuildingConfigurationControls"
	placement.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	placement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	placement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	placement.set_meta("single_setting_component", true)
	workspace.add_child(placement)

	floor_selection_row = HBoxContainer.new()
	floor_selection_row.name = "BuildingFloorCountRow"
	floor_selection_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	floor_selection_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	floor_selection_row.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	floor_selection_row.set_meta("single_setting_component", true)
	placement.add_child(floor_selection_row)

	floor_selection_title = Label.new()
	floor_selection_title.name = "BuildingFloorCountTitle"
	floor_selection_title.text = "NUMBER OF FLOORS"
	floor_selection_title.custom_minimum_size.x = _scaled(138.0)
	floor_selection_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	floor_selection_title.add_theme_font_size_override("font_size", _scaled_font(14))
	floor_selection_title.add_theme_color_override("font_color", TEXT_MUTED)
	floor_selection_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	floor_selection_row.add_child(floor_selection_title)

	floor_count_button = _button("10 FLOORS", false, ACCENT)
	floor_count_button.name = "BuildingFloorCountButton"
	floor_count_button.custom_minimum_size = Vector2(_scaled(132.0), _scaled(46.0))
	floor_count_button.pressed.connect(_open_floor_count_picker)
	floor_selection_row.add_child(floor_count_button)


func _apply_shell_layout() -> void:
	var narrow := _is_narrow_layout()
	if is_instance_valid(frame_container):
		var horizontal_margin := roundi(_scaled(12.0 if narrow else 22.0))
		var vertical_margin := roundi(_scaled(10.0 if narrow else 16.0))
		frame_container.add_theme_constant_override("margin_left", horizontal_margin)
		frame_container.add_theme_constant_override("margin_right", horizontal_margin)
		frame_container.add_theme_constant_override("margin_top", vertical_margin)
		frame_container.add_theme_constant_override("margin_bottom", vertical_margin)
	if is_instance_valid(top_bar):
		top_bar.columns = 1 if narrow else 3
		top_bar.add_theme_constant_override("h_separation", roundi(_scaled(7.0 if narrow else 18.0)))
		top_bar.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	if is_instance_valid(back_button):
		back_button.custom_minimum_size = Vector2(_scaled(104.0 if narrow else 116.0), _scaled(46.0 if narrow else 48.0))
	if is_instance_valid(title_label):
		title_label.add_theme_font_size_override("font_size", _scaled_font(18 if narrow else 20))
	if is_instance_valid(create_building_button):
		create_building_button.custom_minimum_size = Vector2(_scaled(142.0 if narrow else 170.0), _scaled(46.0 if narrow else 48.0))
	if is_instance_valid(floor_count_button):
		floor_count_button.custom_minimum_size = Vector2(_scaled(132.0), _scaled(46.0))
	if is_instance_valid(floor_selection_row):
		floor_selection_row.add_theme_constant_override("separation", roundi(_scaled(10.0 if narrow else 12.0)))
	if is_instance_valid(floor_selection_title):
		floor_selection_title.add_theme_font_size_override("font_size", _scaled_font(13 if narrow else 14))
		floor_selection_title.custom_minimum_size.x = _scaled(126.0 if narrow else 138.0)
	if is_instance_valid(page_root):
		page_root.add_theme_constant_override("separation", roundi(_scaled(10.0)))


func _on_viewport_size_changed() -> void:
	ui_scale = _calculate_ui_scale()
	_apply_shell_layout()


func _button(value: String, primary: bool, accent: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", _scaled_font(17))
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#805821") if primary else Color("#202326")
	normal.border_color = accent
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = roundi(_scaled(14.0))
	normal.content_margin_right = roundi(_scaled(14.0))
	normal.content_margin_top = roundi(_scaled(9.0))
	normal.content_margin_bottom = roundi(_scaled(9.0))
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#956A2E") if primary else Color("#2A2E30")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button


func _open_floor_count_picker() -> void:
	if not is_instance_valid(confirm_modal):
		var existing_modal := get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
		if is_instance_valid(existing_modal):
			confirm_modal = existing_modal
	if not is_instance_valid(confirm_modal):
		return

	floor_selection_draft = selected_floor_count
	var picker_content := VBoxContainer.new()
	picker_content.name = "BuildingFloorCountPickerContent"
	picker_content.add_theme_constant_override("separation", roundi(_scaled(10.0)))

	var current_value := Label.new()
	current_value.name = "BuildingFloorCountPickerCurrentValue"
	current_value.text = "SELECTED: %s" % _format_floor_count(floor_selection_draft)
	current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_value.add_theme_font_size_override("font_size", _scaled_font(14))
	current_value.add_theme_color_override("font_color", TEXT_MUTED)
	picker_content.add_child(current_value)

	var scroll_panel := ScrollContainer.new()
	scroll_panel.name = "BuildingFloorCountScrollPanel"
	var viewport_width := get_viewport().get_visible_rect().size.x
	var scroll_width := minf(_scaled(320.0), maxf(_scaled(250.0), viewport_width - _scaled(100.0)))
	scroll_panel.custom_minimum_size = Vector2(scroll_width, _scaled(270.0))
	scroll_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_panel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_panel.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#171A1C")
	panel_style.border_color = Color("#45413A")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(9)
	panel_style.content_margin_left = roundi(_scaled(7.0))
	panel_style.content_margin_right = roundi(_scaled(7.0))
	panel_style.content_margin_top = roundi(_scaled(7.0))
	panel_style.content_margin_bottom = roundi(_scaled(7.0))
	scroll_panel.add_theme_stylebox_override("panel", panel_style)
	picker_content.add_child(scroll_panel)

	var option_grid := GridContainer.new()
	option_grid.name = "BuildingFloorCountGrid"
	option_grid.columns = 5
	option_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option_grid.add_theme_constant_override("h_separation", roundi(_scaled(6.0)))
	option_grid.add_theme_constant_override("v_separation", roundi(_scaled(6.0)))
	scroll_panel.add_child(option_grid)

	for floor_value in range(1, 101):
		var option_button := Button.new()
		option_button.name = "BuildingFloorCountOption_%03d" % floor_value
		option_button.text = str(floor_value)
		option_button.set_meta("floor_value", floor_value)
		option_button.custom_minimum_size = Vector2(_scaled(42.0), _scaled(42.0))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.focus_mode = Control.FOCUS_NONE
		option_button.add_theme_font_size_override("font_size", _scaled_font(14))
		option_button.add_theme_color_override("font_color", TEXT_MAIN)
		option_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(option_button, floor_value == floor_selection_draft)
		option_button.pressed.connect(_on_floor_option_pressed.bind(floor_value, current_value, option_grid))
		option_grid.add_child(option_button)

	confirm_modal.call("show_custom_prompt", "NUMBER OF FLOORS", "",
		picker_content, "APPLY", Callable(self, "_apply_floor_count_selection"))


func _style_floor_option(option_button: Button, selected: bool) -> void:
	option_button.set_meta("selected_floor_option", selected)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#805821") if selected else Color("#202326")
		style.border_color = ACCENT if selected else Color("#49443B")
		if state == "hover":
			style.bg_color = Color("#956A2E") if selected else Color("#2A2E30")
		elif state == "pressed":
			style.bg_color = Color("#6D4A20") if selected else Color("#191C1E")
		style.set_border_width_all(1 if not selected else 2)
		style.set_corner_radius_all(7)
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		option_button.add_theme_stylebox_override(state, style)


func _on_floor_option_pressed(floor_value: int, current_value: Label, option_grid: GridContainer) -> void:
	floor_selection_draft = clampi(floor_value, 1, 100)
	if is_instance_valid(current_value):
		current_value.text = "SELECTED: %s" % _format_floor_count(floor_selection_draft)
	if is_instance_valid(option_grid):
		for child in option_grid.get_children():
			var option_button := child as Button
			if not is_instance_valid(option_button):
				continue
			var option_floor := int(option_button.get_meta("floor_value", 0))
			_style_floor_option(option_button, option_floor == floor_selection_draft)


func _on_floor_count_draft_changed(index: int, current_value: Label) -> void:
	floor_selection_draft = clampi(index + 1, 1, 100)
	if is_instance_valid(current_value):
		current_value.text = "CURRENT SELECTION: %s" % _format_floor_count(floor_selection_draft)


func _apply_floor_count_selection() -> void:
	selected_floor_count = clampi(floor_selection_draft, 1, 100)
	_update_floor_count_display()


func _update_floor_count_display() -> void:
	if is_instance_valid(floor_count_button):
		floor_count_button.text = _format_floor_count(selected_floor_count)
	set_meta("selected_floor_count", selected_floor_count)


func _on_create_building_pressed() -> void:
	if creation_pending:
		return
	creation_pending = true
	create_building_button.disabled = true
	create_building_requested.emit(selected_floor_count)


func set_creation_pending(is_pending: bool) -> void:
	creation_pending = is_pending
	if is_instance_valid(create_building_button):
		create_building_button.disabled = is_pending
