extends Control

signal back_requested

const COLOR_NEUTRAL := Color("#D7D2C8")
const COLOR_MINT := Color("#8FC6A8")
const COLOR_AMBER := Color("#D7A45F")
const SLIDER_SCENE: PackedScene = preload("res://scenes/universal_worksite_slider.tscn")

@onready var _component: Control = $UniversalWorksiteComponent

var _preview_surface: ColorRect
var _color_group := ButtonGroup.new()
var _selected_surface_color := COLOR_NEUTRAL
var _surface_brightness := 1.0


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
	preview_label.text = "SURFACE PREVIEW"
	preview_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_label.add_theme_font_override("font", _make_strong_font())
	preview_label.add_theme_color_override("font_color", Color("#292B2D"))
	preview_label.add_theme_font_size_override("font_size", 16)
	_preview_surface.add_child(preview_label)

	return root


func _build_controls_content() -> Control:
	var content := VBoxContainer.new()
	content.name = "SampleControls"
	content.custom_minimum_size = Vector2(0, 220)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)

	var section_label := Label.new()
	section_label.text = "SURFACE TONE"
	section_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section_label.add_theme_font_override("font", _make_strong_font())
	section_label.add_theme_font_size_override("font_size", 14)
	section_label.add_theme_color_override("font_color", Color("#F1EEE8"))
	content.add_child(section_label)

	var buttons: Array[Button] = [
		_make_color_button("NEUTRAL", COLOR_NEUTRAL, true),
		_make_color_button("MINT", COLOR_MINT),
		_make_color_button("AMBER", COLOR_AMBER)
	]
	var button_layout := _component.call("build_centered_button_layout", buttons, 3) as Control
	if button_layout != null:
		content.add_child(button_layout)

	var tint_slider := SLIDER_SCENE.instantiate() as Control
	tint_slider.name = "SurfaceTintSlider"
	tint_slider.custom_minimum_size = Vector2(0, 68)
	tint_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(tint_slider)
	tint_slider.call("configure", {
		"label_text": "TINT INTENSITY",
		"minimum": 0.0,
		"maximum": 100.0,
		"increment": 1.0,
		"value": 100.0,
		"value_suffix": "%",
		"decimal_places": 0,
		"adjustment_step": 5.0
	})
	tint_slider.connect("value_changed", Callable(self, "_on_tint_intensity_changed"))

	var hint_label := Label.new()
	hint_label.text = "DRAG THE SLIDER OR USE THE GLASS BUTTONS TO ADJUST THE SURFACE"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_override("font", _make_strong_font())
	hint_label.add_theme_font_size_override("font_size", 10)
	hint_label.add_theme_color_override("font_color", Color("#C2BDB3"))
	content.add_child(hint_label)

	return content


func _make_strong_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	font.variation_embolden = 0.72
	return font


func _make_color_button(label_text: String, color_value: Color, selected: bool = false) -> Button:
	var button := Button.new()
	button.name = label_text.to_pascal_case() + "Button"
	button.text = label_text
	button.custom_minimum_size = Vector2(104, 48)
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.button_group = _color_group
	button.button_pressed = selected
	button.pressed.connect(_on_color_selected.bind(color_value))
	return button


func _on_color_selected(color_value: Color) -> void:
	_selected_surface_color = color_value
	_update_preview_surface()


func _on_tint_intensity_changed(next_value: float) -> void:
	_surface_brightness = clampf(next_value / 100.0, 0.0, 1.0)
	_update_preview_surface()


func _update_preview_surface() -> void:
	if is_instance_valid(_preview_surface):
		_preview_surface.color = COLOR_NEUTRAL.lerp(_selected_surface_color, _surface_brightness)


func _on_back_requested() -> void:
	back_requested.emit()
