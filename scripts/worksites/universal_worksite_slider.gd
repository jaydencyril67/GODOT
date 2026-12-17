extends Control

signal value_changed(value: float)
signal drag_started
signal drag_ended(value: float)

const GlassStyle = preload("res://scripts/worksites/universal_worksite_glass_style.gd")

@export var label_text := "VALUE"
@export var minimum := 0.0
@export var maximum := 100.0
@export var increment := 1.0
@export var starting_value := 50.0
@export var value_prefix := ""
@export var value_suffix := ""
@export_range(0, 4, 1) var decimal_places := 0
@export var adjustment_step := 0.0
@export var show_adjustment_buttons := true

@onready var _title_label: Label = $SliderLayout/HeaderRow/TitleLabel
@onready var _value_label: Label = $SliderLayout/HeaderRow/ValueLabel
@onready var _decrease_button: Button = $SliderLayout/SliderRow/DecreaseButton
@onready var _track: HSlider = $SliderLayout/SliderRow/TrackSlider
@onready var _increase_button: Button = $SliderLayout/SliderRow/IncreaseButton

var _strong_font: FontVariation


func _ready() -> void:
	_strong_font = GlassStyle.make_strong_font()
	_track.value_changed.connect(_on_track_value_changed)
	_track.drag_started.connect(_on_track_drag_started)
	_track.drag_ended.connect(_on_track_drag_ended)
	_decrease_button.pressed.connect(_decrease_value)
	_increase_button.pressed.connect(_increase_value)
	_apply_visual_style()
	_apply_configuration()


# Configure the component with worksite-specific values without changing its
# reusable internal layout or visual treatment.
func configure(configuration: Dictionary = {}) -> void:
	label_text = str(configuration.get("label_text", label_text))
	minimum = float(configuration.get("minimum", minimum))
	maximum = float(configuration.get("maximum", maximum))
	increment = float(configuration.get("increment", increment))
	starting_value = float(configuration.get("value", starting_value))
	value_prefix = str(configuration.get("value_prefix", value_prefix))
	value_suffix = str(configuration.get("value_suffix", value_suffix))
	decimal_places = clampi(int(configuration.get("decimal_places", decimal_places)), 0, 4)
	adjustment_step = float(configuration.get("adjustment_step", adjustment_step))
	show_adjustment_buttons = bool(configuration.get("show_adjustment_buttons", show_adjustment_buttons))
	if is_node_ready():
		_apply_configuration()


func set_slider_value(next_value: float, emit_change: bool = true) -> void:
	starting_value = clampf(next_value, minimum, maxf(maximum, minimum))
	if not is_node_ready():
		return
	if emit_change:
		_track.value = starting_value
	else:
		_track.set_value_no_signal(starting_value)
		_update_value_display(starting_value)
		_update_adjustment_buttons()


func get_slider_value() -> float:
	if is_node_ready():
		return _track.value
	return starting_value


func set_range(next_minimum: float, next_maximum: float, next_increment: float = 1.0) -> void:
	minimum = next_minimum
	maximum = maxf(next_maximum, next_minimum)
	increment = maxf(next_increment, 0.0)
	if is_node_ready():
		_apply_configuration()


func set_title(next_title: String) -> void:
	label_text = next_title
	if is_node_ready():
		_title_label.text = label_text.to_upper()


func _apply_configuration() -> void:
	var safe_maximum := maxf(maximum, minimum)
	_title_label.text = label_text.to_upper()
	_track.min_value = minimum
	_track.max_value = safe_maximum
	_track.step = maxf(increment, 0.0)
	_track.value = clampf(starting_value, minimum, safe_maximum)
	_decrease_button.visible = show_adjustment_buttons
	_increase_button.visible = show_adjustment_buttons
	_update_value_display(_track.value)
	_update_adjustment_buttons()


func _apply_visual_style() -> void:
	_title_label.add_theme_font_override("font", _strong_font)
	_title_label.add_theme_font_size_override("font_size", 13)
	_title_label.add_theme_color_override("font_color", Color("#E7E4DE"))
	_value_label.add_theme_font_override("font", _strong_font)
	_value_label.add_theme_font_size_override("font_size", 14)
	_value_label.add_theme_color_override("font_color", Color("#FFFFFF"))

	GlassStyle.apply_button_style(_decrease_button, _strong_font)
	GlassStyle.apply_button_style(_increase_button, _strong_font)

	var track_background := StyleBoxFlat.new()
	track_background.bg_color = Color(0.84, 0.90, 0.97, 0.13)
	track_background.border_color = Color(0.91, 0.95, 1.0, 0.46)
	track_background.set_border_width_all(1)
	track_background.set_corner_radius_all(8)
	track_background.shadow_color = Color(0.78, 0.87, 0.98, 0.12)
	track_background.shadow_size = 3
	_track.add_theme_stylebox_override("slider", track_background)

	var filled_track := StyleBoxFlat.new()
	filled_track.bg_color = Color(0.78, 0.88, 1.0, 0.34)
	filled_track.border_color = Color(0.96, 0.98, 1.0, 0.75)
	filled_track.set_border_width_all(1)
	filled_track.set_corner_radius_all(8)
	filled_track.shadow_color = Color(0.78, 0.88, 1.0, 0.2)
	filled_track.shadow_size = 4
	_track.add_theme_stylebox_override("grabber_area", filled_track)
	_track.add_theme_stylebox_override("grabber_area_highlight", filled_track)

	var grabber_texture := _make_grabber_texture()
	_track.add_theme_icon_override("grabber", grabber_texture)
	_track.add_theme_icon_override("grabber_highlight", grabber_texture)
	_track.add_theme_icon_override("grabber_pressed", grabber_texture)
	_track.add_theme_constant_override("grabber_offset", 12)


func _make_grabber_texture() -> ImageTexture:
	var image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center := Vector2(11.5, 11.5)
	for y in range(24):
		for x in range(24):
			var distance := Vector2(float(x), float(y)).distance_to(center)
			if distance <= 10.5:
				var pixel_color := Color(0.93, 0.97, 1.0, 1.0)
				if distance >= 8.0:
					pixel_color = Color(0.98, 0.99, 1.0, 1.0)
				elif distance >= 5.0:
					pixel_color = Color(0.68, 0.83, 1.0, 1.0)
				image.set_pixel(x, y, pixel_color)
	return ImageTexture.create_from_image(image)


func _update_value_display(current_value: float) -> void:
	var safe_decimals := clampi(decimal_places, 0, 4)
	var number_text := str(roundi(current_value)) if safe_decimals == 0 else String.num(current_value, safe_decimals)
	_value_label.text = "%s%s%s" % [value_prefix, number_text, value_suffix]


func _update_adjustment_buttons() -> void:
	if not is_instance_valid(_track):
		return
	_decrease_button.disabled = _track.value <= minimum or is_equal_approx(_track.value, minimum)
	_increase_button.disabled = _track.value >= maxf(maximum, minimum) or is_equal_approx(_track.value, maximum)


func _get_adjustment_amount() -> float:
	if adjustment_step > 0.0:
		return adjustment_step
	if increment > 0.0:
		return increment
	return 1.0


func _decrease_value() -> void:
	_track.value = maxf(minimum, _track.value - _get_adjustment_amount())


func _increase_value() -> void:
	_track.value = minf(maxf(maximum, minimum), _track.value + _get_adjustment_amount())


func _on_track_value_changed(next_value: float) -> void:
	starting_value = next_value
	_update_value_display(next_value)
	_update_adjustment_buttons()
	value_changed.emit(next_value)


func _on_track_drag_started() -> void:
	drag_started.emit()


func _on_track_drag_ended(_changed: bool) -> void:
	drag_ended.emit(_track.value)
