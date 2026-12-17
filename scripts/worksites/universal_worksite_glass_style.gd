extends RefCounted

const COLOR_TEXT := Color("#F1EEE8")
const COLOR_GLASS_EDGE := Color(0.93, 0.96, 1.0, 0.68)
const COLOR_GLASS_FILL := Color(0.86, 0.91, 0.96, 0.085)


static func make_strong_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	font.variation_embolden = 0.8
	return font


static func apply_button_style(
	button: Button,
	strong_font: FontVariation,
	emphasized: bool = false
) -> void:
	if not is_instance_valid(button):
		return

	button.focus_mode = Control.FOCUS_NONE
	if strong_font != null:
		button.add_theme_font_override("font", strong_font)
	button.add_theme_font_size_override("font_size", 16 if emphasized else 14)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	button.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))
	button.add_theme_color_override("font_disabled_color", Color(0.86, 0.85, 0.82, 0.48))
	button.add_theme_color_override("font_outline_color", Color(0.06, 0.07, 0.08, 0.85))
	button.add_theme_constant_override("outline_size", 1)

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_GLASS_FILL
	normal.border_color = COLOR_GLASS_EDGE
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	normal.shadow_color = Color(0.76, 0.84, 0.92, 0.16)
	normal.shadow_size = 5
	normal.shadow_offset = Vector2(0, 2)
	normal.set_content_margin_all(12)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.91, 0.95, 0.99, 0.15)
	hover.border_color = Color(1.0, 1.0, 1.0, 0.9)
	hover.shadow_color = Color(0.84, 0.91, 0.98, 0.24)
	hover.shadow_size = 7

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.84, 0.89, 0.95, 0.21)
	pressed.border_color = Color(1.0, 0.96, 0.87, 0.98)
	pressed.shadow_color = Color(0.78, 0.86, 0.94, 0.12)
	pressed.shadow_size = 3
	pressed.shadow_offset = Vector2(0, 1)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.86, 0.91, 0.96, 0.035)
	disabled.border_color = Color(0.88, 0.92, 0.96, 0.25)
	disabled.shadow_size = 0

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_stylebox_override("disabled", disabled)
