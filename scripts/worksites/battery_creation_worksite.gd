extends Control

signal back_requested

const FONT_PATH := "res://assets/fonts/STIXTwoText[wght].ttf"
const COLOR_TEXT := Color("#F1EEE8")
const COLOR_MUTED := Color("#C2BDB3")
const COLOR_ACCENT := Color("#D5A15D")

@onready var _component: Control = $UniversalWorksiteComponent

var _strong_font: FontVariation


func _ready() -> void:
	_strong_font = _make_strong_font()
	_component.connect("back_requested", Callable(self, "_on_back_requested"))
	_component.call("configure", {
		"display_title": "BATTERY DISPLAY",
		"controls_title": "BATTERY WORKSPACE",
		"current_step": 1,
		"total_steps": 1,
		"previous_enabled": false,
		"next_enabled": false
	})
	_component.call("set_display_content", _build_display_content())
	_component.call("set_controls_content", _build_controls_content())


func _build_display_content() -> Control:
	var root := Control.new()
	root.name = "BatteryDisplayContent"

	var center := CenterContainer.new()
	center.name = "BatteryPreviewCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var preview := PanelContainer.new()
	preview.name = "BatteryModulePreview"
	preview.custom_minimum_size = Vector2(260, 190)
	preview.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color("#252B2F"), Color("#929D9D"), 18, 18.0)
	)
	center.add_child(preview)

	var content := VBoxContainer.new()
	content.name = "BatteryPreviewContent"
	content.add_theme_constant_override("separation", 12)
	preview.add_child(content)

	content.add_child(_make_label(
		"BatteryPreviewHeading",
		"BATTERY MODULE",
		14,
		COLOR_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER
	))

	var module_row := HBoxContainer.new()
	module_row.name = "BatteryModuleSilhouette"
	module_row.alignment = BoxContainer.ALIGNMENT_CENTER
	module_row.add_theme_constant_override("separation", 0)
	content.add_child(module_row)

	var module_body := PanelContainer.new()
	module_body.name = "BatteryModuleBody"
	module_body.custom_minimum_size = Vector2(166, 76)
	module_body.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color("#343D40"), Color("#A1AAAA"), 12, 8.0)
	)
	module_row.add_child(module_body)

	var module_label := _make_label(
		"BatteryModuleBodyLabel",
		"POWER UNIT",
		13,
		Color("#E5E3DD"),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	module_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	module_body.add_child(module_label)

	var terminal := PanelContainer.new()
	terminal.name = "BatteryModuleTerminal"
	terminal.custom_minimum_size = Vector2(12, 28)
	terminal.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color("#A1AAAA"), Color("#A1AAAA"), 3, 0.0)
	)
	module_row.add_child(terminal)

	content.add_child(_make_label(
		"BatteryPreviewFooter",
		"DESIGN PREVIEW · NOT CONFIGURED",
		10,
		COLOR_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	))

	return root


func _build_controls_content() -> Control:
	var content := VBoxContainer.new()
	content.name = "BatteryWorksiteControls"
	content.custom_minimum_size = Vector2(270, 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)

	content.add_child(_make_label(
		"BatteryControlsHeading",
		"BATTERY SYSTEM",
		15,
		COLOR_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER
	))

	var foundation_panel := PanelContainer.new()
	foundation_panel.name = "BatteryWorksiteFoundationPanel"
	foundation_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color("#292F32"), Color("#737F82"), 14, 16.0)
	)
	content.add_child(foundation_panel)

	var foundation_content := VBoxContainer.new()
	foundation_content.add_theme_constant_override("separation", 10)
	foundation_panel.add_child(foundation_content)

	foundation_content.add_child(_make_label(
		"BatteryFoundationStatus",
		"WORKSITE READY",
		13,
		COLOR_ACCENT
	))
	foundation_content.add_child(_make_label(
		"BatteryFoundationDescription",
		"The reusable Display and Controls structure is connected. The battery design itself is intentionally still open.",
		12,
		COLOR_TEXT
	))

	content.add_child(_make_label(
		"BatteryDesignGuidance",
		"We will define the battery architecture, specifications and behaviour together before connecting it to the phone.",
		11,
		COLOR_MUTED
	))

	return content


func _make_label(
	node_name: String,
	label_text: String,
	font_size: int,
	font_color: Color,
	alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = label_text
	label.horizontal_alignment = alignment
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", _strong_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	return label


func _make_panel_style(
	fill_color: Color,
	border_color: Color,
	corner_radius: int,
	padding: float
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(corner_radius)
	style.set_content_margin_all(padding)
	style.anti_aliasing = true
	return style


func _make_strong_font() -> FontVariation:
	var font := FontVariation.new()
	var base_font := load(FONT_PATH) as Font
	if base_font != null:
		font.base_font = base_font
	font.variation_embolden = 0.62
	return font


func _on_back_requested() -> void:
	back_requested.emit()
