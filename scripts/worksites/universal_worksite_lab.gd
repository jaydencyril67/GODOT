extends Control

signal back_requested

const COLOR_NEUTRAL := Color("#D7D2C8")
const COLOR_MINT := Color("#8FC6A8")
const COLOR_AMBER := Color("#D7A45F")
const SAMPLE_COLORS := [
	Color("#D7D2C8"),
	Color("#8FC6A8"),
	Color("#D7A45F"),
	Color("#8DB4D7"),
	Color("#B19AD6"),
	Color("#D98F9F"),
	Color("#8EC8C7"),
	Color("#C9B47A")
]
const MAX_BUTTONS_PER_ROW := 4
const MAX_TEST_BUTTONS := 32

@onready var _component: Control = $UniversalWorksiteComponent

var _preview_surface: ColorRect
var _button_count_input: SpinBox
var _button_layout_center: CenterContainer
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
	_update_button_preview(int(_button_count_input.value))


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
	content.custom_minimum_size = Vector2(0, 300)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)

	var count_row := HBoxContainer.new()
	count_row.name = "ButtonCountRow"
	count_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_row.alignment = BoxContainer.ALIGNMENT_CENTER
	count_row.add_theme_constant_override("separation", 10)
	content.add_child(count_row)

	var count_label := Label.new()
	count_label.text = "BUTTON COUNT"
	count_label.add_theme_color_override("font_color", Color("#E5E0D7"))
	count_label.add_theme_font_size_override("font_size", 11)
	count_row.add_child(count_label)

	_button_count_input = SpinBox.new()
	_button_count_input.name = "ButtonCountInput"
	_button_count_input.min_value = 1
	_button_count_input.max_value = MAX_TEST_BUTTONS
	_button_count_input.step = 1
	_button_count_input.value = 3
	_button_count_input.rounded = true
	_button_count_input.custom_minimum_size = Vector2(88, 38)
	_button_count_input.add_theme_font_size_override("font_size", 12)
	_button_count_input.value_changed.connect(_on_button_count_changed)
	count_row.add_child(_button_count_input)

	var hint_label := Label.new()
	hint_label.text = "1-4 share one row. From 5 onward, wrap four per row."
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_color_override("font_color", Color("#C2BDB3"))
	hint_label.add_theme_font_size_override("font_size", 10)
	content.add_child(hint_label)

	_button_layout_center = CenterContainer.new()
	_button_layout_center.name = "ButtonLayoutCenter"
	_button_layout_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button_layout_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_button_layout_center.custom_minimum_size = Vector2(0, 220)
	content.add_child(_button_layout_center)

	return content


func _update_button_preview(button_count: int) -> void:
	if not is_instance_valid(_button_layout_center):
		return

	_color_group = ButtonGroup.new()
	for child in _button_layout_center.get_children():
		_button_layout_center.remove_child(child)
		child.queue_free()

	var buttons: Array[Button] = []
	for index in range(clampi(button_count, 1, MAX_TEST_BUTTONS)):
		var label_text := _get_sample_button_label(index)
		var color_value: Color = SAMPLE_COLORS[index % SAMPLE_COLORS.size()]
		buttons.append(_make_color_button(label_text, color_value, index == 0))

	var centered_layout := _component.call(
		"build_centered_button_layout",
		buttons,
		MAX_BUTTONS_PER_ROW
	) as Control
	if centered_layout == null:
		return

	_button_layout_center.add_child(centered_layout)


func _get_sample_button_label(index: int) -> String:
	match index:
		0:
			return "NEUTRAL"
		1:
			return "MINT"
		2:
			return "AMBER"
		_:
			return "BUTTON %02d" % (index + 1)


func _make_color_button(label_text: String, color_value: Color, selected: bool = false) -> Button:
	var button := Button.new()
	button.name = label_text.to_pascal_case() + "Button"
	button.text = label_text
	button.custom_minimum_size = Vector2(78, 42)
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.button_group = _color_group
	button.button_pressed = selected
	button.add_theme_font_size_override("font_size", 9)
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


func _on_button_count_changed(value: float) -> void:
	_update_button_preview(int(roundf(value)))


func _on_color_selected(color_value: Color) -> void:
	if is_instance_valid(_preview_surface):
		_preview_surface.color = color_value


func _on_back_requested() -> void:
	back_requested.emit()
