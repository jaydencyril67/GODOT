class_name PhoneWorksiteScreenTechGlassReflection
extends Control

var accent := Color("#C58A3A")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	for i in range(32):
		var x0 := size.x * float(i) / 32.0
		var x1 := size.x * float(i + 1) / 32.0
		var mid := (float(i) + 0.5) / 32.0
		var highlight := exp(-pow((mid - 0.34) / 0.29, 2.0))
		draw_line(Vector2(x0, 1.2), Vector2(x1, 1.2), Color(0.97, 1.0, 0.98, 0.09 + 0.30 * highlight), 1.2, true)
	draw_line(Vector2(1.2, 9.0), Vector2(1.2, maxf(9.0, size.y - 9.0)), Color(accent.r, accent.g, accent.b, 0.24), 1.0, true)
	draw_line(Vector2(size.x - 1.2, 9.0), Vector2(size.x - 1.2, maxf(9.0, size.y - 9.0)), Color(accent.r, accent.g, accent.b, 0.24), 1.0, true)
	draw_line(Vector2(12.0, size.y - 2.0), Vector2(size.x - 12.0, size.y - 2.0), Color(0.82, 0.72, 0.55, 0.10), 1.0, true)
