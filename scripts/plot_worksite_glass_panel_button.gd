extends Button
class_name PlotWorksiteGlassPanelButton

@export var corner_radius := 11
@export var caption_font_size := 15

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	queue_redraw()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var panel := StyleBoxFlat.new()
	var disabled := is_disabled()
	panel.bg_color = Color(0.075, 0.08, 0.085, 0.78) if disabled else (Color(0.28, 0.20, 0.11, 0.96) if is_hovered() else Color(0.10, 0.11, 0.12, 0.94))
	if is_pressed() and not disabled:
		panel.bg_color = Color(0.16, 0.11, 0.06, 0.98)
	panel.border_color = Color(0.42, 0.43, 0.43, 0.48) if disabled else (Color(0.94, 0.91, 0.84, 0.72) if is_hovered() else Color(0.58, 0.55, 0.49, 0.72))
	panel.set_border_width_all(1)
	panel.border_width_top = 2
	panel.set_corner_radius_all(corner_radius)
	panel.shadow_color = Color(0, 0, 0, 0.42)
	panel.shadow_size = 4 if not is_pressed() else 2
	panel.shadow_offset = Vector2(0, 2)
	panel.anti_aliasing = true
	draw_style_box(panel, Rect2(Vector2.ZERO, size))

	var top_points := PackedVector2Array()
	for i in range(25):
		var t := float(i) / 24.0
		top_points.append(Vector2(10.0 + t * (size.x - 20.0), 5.0 + sin(t * PI) * 2.0))
	draw_polyline(top_points, Color(0.66, 0.66, 0.64, 0.30) if disabled else Color(0.96, 0.93, 0.86, 0.68), 1.4, true)

	var lower_points := PackedVector2Array()
	for i in range(25):
		var t := float(i) / 24.0
		lower_points.append(Vector2(12.0 + t * (size.x - 24.0), size.y - 5.0 - sin(t * PI) * 1.5))
	draw_polyline(lower_points, Color(0.48, 0.47, 0.44, 0.16) if disabled else Color(0.79, 0.61, 0.35, 0.30), 1.0, true)

	var font := get_theme_font("font")
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, caption_font_size).x
	var baseline := (size.y + font.get_ascent(caption_font_size) - font.get_descent(caption_font_size)) * 0.5
	var text_color := Color(0.68, 0.68, 0.66, 0.48) if disabled else (Color("#F2EDE4") if not is_pressed() else Color("#E6CDAE"))
	draw_string(font, Vector2((size.x - text_width) * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, caption_font_size, text_color)
