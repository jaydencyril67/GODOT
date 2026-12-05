extends CanvasLayer

signal back_requested

const TEXT_MAIN := Color("#EEE9DF")
const TEXT_MUTED := Color("#AAA49A")
const ACCENT := Color("#C58A3A")

var screen_root: Control
var frame_container: MarginContainer
var page_root: VBoxContainer
var top_bar_grid: GridContainer
var back_button: Button
var title_label: Label
var right_spacer: Control
var workspace: Control
var ui_scale := 1.0


func _ready() -> void:
	layer = 40
	set_meta("building_worksite_empty_state", true)
	set_meta("configuration_controls_added", false)
	ui_scale = _calculate_ui_scale()
	_build_shell()
	_apply_shell_layout()
	get_viewport().size_changed.connect(_on_viewport_size_changed)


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

	top_bar_grid = GridContainer.new()
	top_bar_grid.name = "BuildingWorksiteTopBar"
	top_bar_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	page_root.add_child(top_bar_grid)

	back_button = _button("‹  BACK", false, TEXT_MUTED)
	back_button.name = "BuildingWorksiteBackButton"
	back_button.custom_minimum_size = Vector2(_scaled(116.0), _scaled(48.0))
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(func(): back_requested.emit())
	top_bar_grid.add_child(back_button)

	var title_stack := VBoxContainer.new()
	title_stack.name = "BuildingWorksiteTitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.add_theme_constant_override("separation", 1)
	top_bar_grid.add_child(title_stack)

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

	right_spacer = Control.new()
	right_spacer.name = "BuildingWorksiteTopBarSpacer"
	right_spacer.custom_minimum_size.x = _scaled(190.0)
	top_bar_grid.add_child(right_spacer)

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
	workspace.set_meta("configuration_controls_added", false)
	page_root.add_child(workspace)


func _apply_shell_layout() -> void:
	var narrow := _is_narrow_layout()
	if is_instance_valid(frame_container):
		var horizontal_margin := roundi(_scaled(12.0 if narrow else 22.0))
		var vertical_margin := roundi(_scaled(10.0 if narrow else 16.0))
		frame_container.add_theme_constant_override("margin_left", horizontal_margin)
		frame_container.add_theme_constant_override("margin_right", horizontal_margin)
		frame_container.add_theme_constant_override("margin_top", vertical_margin)
		frame_container.add_theme_constant_override("margin_bottom", vertical_margin)
	if is_instance_valid(top_bar_grid):
		top_bar_grid.columns = 1 if narrow else 3
		top_bar_grid.add_theme_constant_override("h_separation", roundi(_scaled(12.0 if narrow else 18.0)))
		top_bar_grid.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	if is_instance_valid(back_button):
		back_button.custom_minimum_size = Vector2(_scaled(116.0), _scaled(48.0))
	if is_instance_valid(title_label):
		title_label.add_theme_font_size_override("font_size", _scaled_font(20))
	if is_instance_valid(right_spacer):
		right_spacer.custom_minimum_size = Vector2(_scaled(190.0), _scaled(48.0))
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
