class_name PhoneWorksiteGlassButtonReflection
extends Control

var accent := Color("#C58A3A")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	# Fine warm-silver specular streak across the upper glass edge.
	var segments := 48
	for i in range(segments):
		var start_x := size.x * float(i) / float(segments)
		var end_x := size.x * float(i + 1) / float(segments)
		var midpoint := (float(i) + 0.5) / float(segments)
		var highlight := exp(-pow((midpoint - 0.34) / 0.29, 2.0))
		var alpha := 0.09 + 0.30 * highlight
		draw_line(Vector2(start_x, 1.2), Vector2(end_x, 1.2), Color(0.97, 1.0, 0.98, alpha), 1.2, true)
	# Restrained edge reflections make the surface feel polished, not neon.
	var side_color := Color(accent.r, accent.g, accent.b, 0.24)
	draw_line(Vector2(1.2, 9.0), Vector2(1.2, maxf(9.0, size.y - 9.0)), side_color, 1.0, true)
	draw_line(Vector2(size.x - 1.2, 9.0), Vector2(size.x - 1.2, maxf(9.0, size.y - 9.0)), side_color, 1.0, true)
	draw_line(Vector2(12.0, size.y - 2.0), Vector2(size.x - 12.0, size.y - 2.0), Color(0.82, 0.72, 0.55, 0.10), 1.0, true)
