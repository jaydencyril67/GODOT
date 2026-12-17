extends Control

signal back_requested

const COLOR_NEUTRAL := Color("#D7D2C8")
const COLOR_MINT := Color("#8FC6A8")
const COLOR_AMBER := Color("#D7A45F")

@onready var _component: Control = $UniversalWorksiteComponent

var _preview_surface: ColorRect
var _color_group := ButtonGroup.new()


func _ready() -> void:
	_component.connect("back_requested", Callable(self, "_on_back_requested"))
	_component.call("configure", {
		"display_title": "DISPLAY",
		"controls_title": "CONTROLS",
		"current_step": 1,
		"total_steps": 1,
		"previous_enabled": false,
		"next_enabled": false
	})
	_component.call("set_display_content", _build_display_content())
	_component.call("set_controls_content", _build_controls_content())


func _build_display_content() -> Control:
	var root := Control.new()
	root.name = "SampleDisplayRoot"

	var center := CenterContainer.new()
	center.name = "SampleDisplayCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_preview_surface = ColorRect.new()
	_preview_surface.name = "SampleDisplay"
	_preview_surface.custom_minimum_size = Vector2(220, 164)
	_preview_surface.color = COLOR_NEUTRAL
	center.add_child(_preview_surface)

	var preview_label := Label.new()
	preview_label.text = "COMPONENT"
	preview_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_label.add_theme_color_override("font_color", Color("#292B2D"))
	preview_label.add_theme_font_size_override("font_size", 16)
	_preview_surface.add_child(preview_label)

	return root


func _build_controls_content() -> Control:
	var content := VBoxContainer.new()
	content.name = "SampleControls"
	content.add_theme_constant_override("separation", 14)

	var surface_label := Label.new()
	surface_label.text = "SURFACE COLOR"
	surface_label.add_theme_color_override("font_color", Color("#E5E0D7"))
	surface_label.add_theme_font_size_override("font_size", 12)
	content.add_child(surface_label)

	var color_row := HBoxContainer.new()
	color_row.name = "SurfaceColorOptions"
	color_row.add_theme_constant_override("separation", 8)
	content.add_child(color_row)

	color_row.add_child(_make_color_button("NEUTRAL", COLOR_NEUTRAL, true))
	color_row.add_child(_make_color_button("MINT", COLOR_MINT))
	color_row.add_child(_make_color_button("AMBER", COLOR_AMBER))

	return content


func _make_color_button(label_text: String, color_value: Color, selected: bool = false) -> Button:
	var button := Button.new()
	button.name = label_text.to_pascal_case() + "Button"
	button.text = label_text
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.button_group = _color_group
	button.button_pressed = selected
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", Color("#F1EEE8"))
	button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#34383B")
	normal.border_color = Color("#62686D")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#454B50")

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color_value.darkened(0.52)
	pressed.border_color = color_value

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.pressed.connect(_on_color_selected.bind(color_value))
	return button


func _on_color_selected(color_value: Color) -> void:
	if is_instance_valid(_preview_surface):
		_preview_surface.color = color_value


func _on_back_requested() -> void:
	back_requested.emit()
