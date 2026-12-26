extends Button
class_name WorksiteGlassArrowButton

@export var points_right := true
@export var show_arrow := true
@export var caption := ""
@export var caption_font_size := 14
@export var button_diameter := 54.0

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2.ONE * button_diameter
	mouse_filter = Control.MOUSE_FILTER_STOP
	# This button draws its own circular glass face. Remove the theme's default
	# rectangular Button panel in every interaction state so no square backing
	# or focus/hover rectangle can appear around the circle.
	var transparent_button_style := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, transparent_button_style)
	queue_redraw()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	var fill := Color(0.28, 0.20, 0.11, 0.96) if is_hovered() else Color(0.10, 0.11, 0.12, 0.92)
	var rim := Color(0.94, 0.91, 0.84, 0.78)
	var accent := Color(0.79, 0.61, 0.35, 0.36)
	var glyph := Color("#F2EDE4")
	if disabled:
		fill = Color(0.16, 0.17, 0.18, 0.72)
		rim = Color(0.50, 0.52, 0.53, 0.38)
		accent = Color(0.50, 0.43, 0.33, 0.20)
		glyph = Color(0.52, 0.54, 0.55, 0.55)
	elif is_pressed():
		fill = Color(0.16, 0.11, 0.06, 0.98)
	draw_circle(centre + Vector2(0, 2), radius + 1.0, Color(0, 0, 0, 0.42))
	draw_circle(centre, radius, fill)
	draw_arc(centre, radius - 1.0, PI * 1.08, PI * 1.92, 48, rim, 1.5, true)
	draw_arc(centre, radius - 1.5, -PI * 0.08, PI * 0.88, 48, accent, 1.0, true)

	if show_arrow:
		var direction := 1.0 if points_right else -1.0
		var tip := centre + Vector2(direction * 7.0, 0)
		var upper := centre + Vector2(-direction * 4.5, -7.0)
		var lower := centre + Vector2(-direction * 4.5, 7.0)
		draw_line(upper, tip, glyph, 2.8, true)
		draw_line(tip, lower, glyph, 2.8, true)
		draw_line(centre + Vector2(-direction * 5.0, 0), centre + Vector2(direction * 6.0, 0), glyph, 2.8, true)
	elif not caption.is_empty():
		var font := get_theme_font("font")
		var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, caption_font_size)
		var baseline_y := centre.y + (font.get_ascent(caption_font_size) - font.get_descent(caption_font_size)) * 0.5
		draw_string(
			font,
			Vector2(centre.x - text_size.x * 0.5, baseline_y),
			caption,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			caption_font_size,
			Color("#F2EDE4")
		)
