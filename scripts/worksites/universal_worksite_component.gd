extends Control

signal back_requested
signal section_selected(section_id: String)
signal primary_action_requested
signal secondary_action_requested
signal lifecycle_state_changed(state: String, message: String)

const COLOR_TEXT := Color("#F1EEE8")
const COLOR_MUTED := Color("#A9A49A")
const COLOR_GOLD := Color("#D2A15C")
const COLOR_GREEN := Color("#8BC7A1")
const COLOR_AMBER := Color("#E6B66F")
const COLOR_RED := Color("#DF8D86")

@onready var _back_button: Button = $OuterMargin/RootColumn/HeaderPanel/HeaderRow/BackButton
@onready var _title_label: Label = $OuterMargin/RootColumn/HeaderPanel/HeaderRow/TitleStack/TitleLabel
@onready var _subtitle_label: Label = $OuterMargin/RootColumn/HeaderPanel/HeaderRow/TitleStack/SubtitleLabel
@onready var _state_label: Label = $OuterMargin/RootColumn/HeaderPanel/HeaderRow/StateLabel
@onready var _body_row: HBoxContainer = $OuterMargin/RootColumn/BodyRow
@onready var _sections_panel: PanelContainer = $OuterMargin/RootColumn/BodyRow/SectionsPanel
@onready var _navigation_list: VBoxContainer = $OuterMargin/RootColumn/BodyRow/SectionsPanel/SectionColumn/NavigationList
@onready var _workspace_panel: PanelContainer = $OuterMargin/RootColumn/BodyRow/WorkspacePanel
@onready var _workspace_title_label: Label = $OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHeader/WorkspaceTitleLabel
@onready var _compact_section_selector: OptionButton = $OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHeader/CompactSectionSelector
@onready var _inspector_toggle_button: Button = $OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHeader/InspectorToggleButton
@onready var _workspace_host: ScrollContainer = $OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHost
@onready var _workspace_empty_state: VBoxContainer = $OuterMargin/RootColumn/BodyRow/WorkspacePanel/WorkspaceColumn/WorkspaceHost/WorkspaceEmptyState
@onready var _inspector_panel: PanelContainer = $OuterMargin/RootColumn/BodyRow/InspectorPanel
@onready var _inspector_host: ScrollContainer = $OuterMargin/RootColumn/BodyRow/InspectorPanel/InspectorColumn/InspectorHost
@onready var _inspector_empty_state: VBoxContainer = $OuterMargin/RootColumn/BodyRow/InspectorPanel/InspectorColumn/InspectorHost/InspectorEmptyState
@onready var _footer_status_label: Label = $OuterMargin/RootColumn/FooterPanel/FooterRow/FooterStatusLabel
@onready var _progress_label: Label = $OuterMargin/RootColumn/FooterPanel/FooterRow/ProgressLabel
@onready var _setup_progress_bar: ProgressBar = $OuterMargin/RootColumn/FooterPanel/FooterRow/SetupProgress
@onready var _secondary_action_button: Button = $OuterMargin/RootColumn/FooterPanel/FooterRow/SecondaryActionButton
@onready var _primary_action_button: Button = $OuterMargin/RootColumn/FooterPanel/FooterRow/PrimaryActionButton

var _sections: Array[Dictionary] = []
var _section_buttons: Dictionary = {}
var _workspace_content: Control
var _inspector_content: Control
var _active_section_id := ""
var _is_busy := false
var _show_inspector := true
var _compact_mode := false
var _compact_inspector_visible := false


func _ready() -> void:
	_apply_visual_theme()
	_back_button.pressed.connect(_on_back_pressed)
	_primary_action_button.pressed.connect(_on_primary_action_pressed)
	_secondary_action_button.pressed.connect(_on_secondary_action_pressed)
	_compact_section_selector.item_selected.connect(_on_compact_section_selected)
	_inspector_toggle_button.pressed.connect(_on_inspector_toggle_pressed)
	get_viewport().size_changed.connect(_apply_responsive_layout)
	set_status("READY", "ready")
	set_setup_progress("", -1.0)
	_apply_responsive_layout()


# Sections are dictionaries with id, label and an optional description.
func configure(configuration: Dictionary) -> void:
	_title_label.text = str(configuration.get("title", "UNIVERSAL WORKSITE"))
	_subtitle_label.text = str(configuration.get("subtitle", "Reusable worksite interface"))
	_workspace_title_label.text = str(configuration.get("workspace_title", "WORKSPACE"))
	_show_inspector = bool(configuration.get("show_inspector", true))
	_set_inspector_heading(str(configuration.get("inspector_title", "INSPECTOR")))
	set_action_labels(
		str(configuration.get("primary_action", "APPLY")),
		str(configuration.get("secondary_action", "RESET"))
	)
	_build_navigation(configuration.get("sections", []))
	set_status(str(configuration.get("status_text", "READY")), str(configuration.get("status_state", "ready")))
	var default_section := str(_sections[0].get("id", "")) if not _sections.is_empty() else ""
	var requested_section := str(configuration.get("active_section", default_section))
	if not requested_section.is_empty():
		set_active_section(requested_section)
	_apply_responsive_layout()


func _build_navigation(section_values: Variant) -> void:
	for child in _navigation_list.get_children():
		_navigation_list.remove_child(child)
		child.queue_free()
	_compact_section_selector.clear()
	_sections.clear()
	_section_buttons.clear()
	_active_section_id = ""

	if section_values is Array:
		for section_value in section_values:
			if not section_value is Dictionary:
				continue
			var section: Dictionary = section_value.duplicate(true)
			var section_id := str(section.get("id", "")).strip_edges()
			var section_label := str(section.get("label", section_id)).strip_edges()
			if section_id.is_empty() or section_label.is_empty():
				continue
			section["id"] = section_id
			section["label"] = section_label
			_sections.append(section)

			var button := Button.new()
			button.name = "Section_" + section_id.to_pascal_case()
			button.text = section_label.to_upper()
			button.tooltip_text = str(section.get("description", section_label))
			button.custom_minimum_size = Vector2(0.0, 42.0)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.toggle_mode = true
			button.focus_mode = Control.FOCUS_NONE
			button.add_theme_font_size_override("font_size", 13)
			_style_button(button, false, true)
			_navigation_list.add_child(button)
			button.pressed.connect(_on_section_button_pressed.bind(section_id))
			_section_buttons[section_id] = button

			var selector_index := _compact_section_selector.item_count
			_compact_section_selector.add_item(section_label)
			_compact_section_selector.set_item_metadata(selector_index, section_id)

	var initial_section := str(_sections[0].get("id", "")) if not _sections.is_empty() else ""
	if not initial_section.is_empty():
		set_active_section(initial_section)
	_apply_responsive_layout()


func set_active_section(section_id: String) -> bool:
	if not _section_buttons.has(section_id):
		return false
	_active_section_id = section_id
	for key in _section_buttons:
		var section_button := _section_buttons[key] as Button
		if is_instance_valid(section_button):
			section_button.button_pressed = str(key) == section_id
	for index in range(_compact_section_selector.item_count):
		if str(_compact_section_selector.get_item_metadata(index)) == section_id:
			_compact_section_selector.select(index)
			break
	section_selected.emit(section_id)
	return true


func get_active_section_id() -> String:
	return _active_section_id


func get_section_count() -> int:
	return _sections.size()


func set_workspace_title(value: String) -> void:
	_workspace_title_label.text = value


func set_inspector_title(value: String) -> void:
	_set_inspector_heading(value)


func _set_inspector_heading(value: String) -> void:
	var heading := $OuterMargin/RootColumn/BodyRow/InspectorPanel/InspectorColumn/InspectorHeading as Label
	if is_instance_valid(heading):
		heading.text = value


# A 3D preview can be hosted in the workspace through an authored SubViewportContainer.
func set_workspace_content(content: Control) -> void:
	if content == _workspace_content:
		return
	if is_instance_valid(_workspace_content):
		if _workspace_content.get_parent() == _workspace_host:
			_workspace_host.remove_child(_workspace_content)
		_workspace_content.queue_free()
	_workspace_content = content
	if is_instance_valid(content):
		var old_parent := content.get_parent()
		if old_parent != null:
			old_parent.remove_child(content)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_workspace_host.add_child(content)
		_workspace_empty_state.hide()
	else:
		_workspace_empty_state.show()


func set_inspector_content(content: Control) -> void:
	if content == _inspector_content:
		return
	if is_instance_valid(_inspector_content):
		if _inspector_content.get_parent() == _inspector_host:
			_inspector_host.remove_child(_inspector_content)
		_inspector_content.queue_free()
	_inspector_content = content
	if is_instance_valid(content):
		var old_parent := content.get_parent()
		if old_parent != null:
			old_parent.remove_child(content)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_inspector_host.add_child(content)
		_inspector_empty_state.hide()
	else:
		_inspector_empty_state.show()


func clear_workspace_content() -> void:
	set_workspace_content(null)


func clear_inspector_content() -> void:
	set_inspector_content(null)


func set_inspector_visible(visible_value: bool) -> void:
	_show_inspector = visible_value
	if not _show_inspector:
		_compact_inspector_visible = false
	_apply_responsive_layout()


func set_action_labels(primary_label: String, secondary_label: String) -> void:
	_primary_action_button.text = primary_label.to_upper()
	_secondary_action_button.text = secondary_label.to_upper()


func set_primary_action_enabled(enabled: bool) -> void:
	_primary_action_button.disabled = not enabled or _is_busy


func set_status(message: String, state: String = "ready") -> void:
	_state_label.text = message.to_upper()
	_footer_status_label.text = message.to_upper()
	var foreground := COLOR_GREEN
	match state.to_lower():
		"working", "loading":
			foreground = COLOR_GOLD
		"warning":
			foreground = COLOR_AMBER
		"error", "failed":
			foreground = COLOR_RED
		_:
			foreground = COLOR_GREEN
	_state_label.add_theme_color_override("font_color", foreground)
	_footer_status_label.add_theme_color_override("font_color", foreground)
	lifecycle_state_changed.emit(state.to_lower(), message)


func set_setup_progress(message: String, progress_percent: float = -1.0) -> void:
	var show_progress := progress_percent >= 0.0
	_progress_label.visible = show_progress
	_setup_progress_bar.visible = show_progress
	if show_progress:
		_progress_label.text = message.to_upper()
		_setup_progress_bar.value = clampf(progress_percent, 0.0, 100.0)
	else:
		_progress_label.text = ""
		_setup_progress_bar.value = 0.0


func set_busy(busy: bool, message: String = "WORKING") -> void:
	_is_busy = busy
	_primary_action_button.disabled = busy
	_secondary_action_button.disabled = busy
	_compact_section_selector.disabled = busy
	for key in _section_buttons:
		var section_button := _section_buttons[key] as Button
		if is_instance_valid(section_button):
			section_button.disabled = busy
	if busy:
		set_status(message, "working")


func is_busy() -> bool:
	return _is_busy


func _on_section_button_pressed(section_id: String) -> void:
	if not _is_busy:
		set_active_section(section_id)


func _on_compact_section_selected(index: int) -> void:
	if _is_busy or index < 0 or index >= _compact_section_selector.item_count:
		return
	set_active_section(str(_compact_section_selector.get_item_metadata(index)))


func _on_inspector_toggle_pressed() -> void:
	if _is_busy:
		return
	_compact_inspector_visible = not _compact_inspector_visible
	_apply_responsive_layout()


func _on_back_pressed() -> void:
	if not _is_busy:
		back_requested.emit()


func _on_primary_action_pressed() -> void:
	if not _is_busy:
		primary_action_requested.emit()


func _on_secondary_action_pressed() -> void:
	if not _is_busy:
		secondary_action_requested.emit()


func _apply_responsive_layout() -> void:
	if not is_inside_tree():
		return
	var viewport_width := get_viewport_rect().size.x
	var compact := viewport_width < 760.0
	if compact != _compact_mode:
		_compact_inspector_visible = false
	_compact_mode = compact
	_sections_panel.visible = not _compact_mode
	_compact_section_selector.visible = _compact_mode and not _sections.is_empty()
	_inspector_toggle_button.visible = _compact_mode and _show_inspector
	_inspector_panel.visible = _show_inspector and (not _compact_mode or _compact_inspector_visible)
	_workspace_panel.visible = not (_compact_mode and _compact_inspector_visible)
	_inspector_panel.custom_minimum_size.x = 0.0 if _compact_mode else 218.0
	_workspace_panel.custom_minimum_size.x = 0.0
	_body_row.add_theme_constant_override("separation", 8 if _compact_mode else 12)
	_inspector_toggle_button.text = "WORKSPACE" if _compact_inspector_visible else "INSPECTOR"


func _apply_visual_theme() -> void:
	_style_panel($OuterMargin/RootColumn/HeaderPanel as PanelContainer, Color("#15191F"), Color("#67502F"))
	_style_panel(_sections_panel, Color("#11161D"), Color("#343D48"))
	_style_panel(_workspace_panel, Color("#11161D"), Color("#343D48"))
	_style_panel(_inspector_panel, Color("#11161D"), Color("#343D48"))
	_style_panel($OuterMargin/RootColumn/FooterPanel as PanelContainer, Color("#15191F"), Color("#67502F"))
	_style_button(_back_button, false)
	_style_button(_primary_action_button, true)
	_style_button(_secondary_action_button, false)
	_title_label.add_theme_color_override("font_color", COLOR_TEXT)
	_title_label.add_theme_font_size_override("font_size", 21)
	_subtitle_label.add_theme_color_override("font_color", COLOR_MUTED)
	_subtitle_label.add_theme_font_size_override("font_size", 11)
	_workspace_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	_workspace_title_label.add_theme_font_size_override("font_size", 12)
	_footer_status_label.add_theme_font_size_override("font_size", 10)
	_progress_label.add_theme_color_override("font_color", COLOR_MUTED)
	_progress_label.add_theme_font_size_override("font_size", 9)
	_setup_progress_bar.min_value = 0.0
	_setup_progress_bar.max_value = 100.0
	_setup_progress_bar.show_percentage = false
	_state_label.add_theme_stylebox_override("normal", _make_panel_style(Color("#25231E"), Color("#8B693D"), 8))
	_state_label.add_theme_color_override("font_color", COLOR_GREEN)
	_state_label.add_theme_font_size_override("font_size", 10)
	_state_label.add_theme_constant_override("margin_left", 10)
	_state_label.add_theme_constant_override("margin_right", 10)
	_state_label.add_theme_constant_override("margin_top", 7)
	_state_label.add_theme_constant_override("margin_bottom", 7)
	_section_heading_style()


func _section_heading_style() -> void:
	var heading := $OuterMargin/RootColumn/BodyRow/SectionsPanel/SectionColumn/SectionHeading as Label
	var inspector_heading := $OuterMargin/RootColumn/BodyRow/InspectorPanel/InspectorColumn/InspectorHeading as Label
	for label in [heading, inspector_heading]:
		if is_instance_valid(label):
			label.add_theme_color_override("font_color", COLOR_GOLD)
			label.add_theme_font_size_override("font_size", 11)


func _style_panel(panel: PanelContainer, fill_color: Color, border_color: Color) -> void:
	if not is_instance_valid(panel):
		return
	panel.add_theme_stylebox_override("panel", _make_panel_style(fill_color, border_color, 14))


func _make_panel_style(fill_color: Color, border_color: Color, radius_value: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius_value)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
	style.shadow_size = 8
	style.anti_aliasing = true
	return style


func _style_button(button: Button, accent: bool, section_button: bool = false) -> void:
	if not is_instance_valid(button):
		return
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", COLOR_TEXT if accent else Color("#D5D1C9"))
	button.add_theme_color_override("font_hover_color", COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", COLOR_TEXT)
	button.add_theme_font_size_override("font_size", 12 if accent else 11)
	var normal := _make_panel_style(Color("#A66F32") if accent else Color("#20262E"), Color("#E1AE68") if accent else Color("#46515E"), 9)
	var hover := _make_panel_style(Color("#BF8442") if accent else Color("#2D3540"), Color("#F1C78F") if accent else Color("#738092"), 9)
	var pressed := _make_panel_style(Color("#87572B") if accent else Color("#151B23"), Color("#D3A15C"), 9)
	var disabled_style := _make_panel_style(Color("#292B2E"), Color("#3E4247"), 9)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled_style)
	button.add_theme_stylebox_override("focus", normal)
	if section_button:
		button.add_theme_color_override("font_color", Color("#C8C5BD"))
		button.add_theme_color_override("font_hover_color", COLOR_TEXT)
		button.add_theme_color_override("font_pressed_color", COLOR_GOLD)
