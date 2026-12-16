class_name PhoneWorksiteDeviceHueBar
extends Control

signal hue_changed(hue: float)
var hue := 0.0
var dragging := false

func _ready() -> void:
	# 1.5x the original 22 px hue strip height for a taller, easier target.
	custom_minimum_size = Vector2(0, 33)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func set_hue(value: float) -> void:
	hue = fposmod(value, 1.0)
	queue_redraw()

func _draw() -> void:
	var segments := 72
	var segment_width := size.x / float(segments)
	for i in range(segments):
		var x := float(i) * segment_width
		draw_rect(Rect2(x, 2.0, segment_width + 1.0, maxf(1.0, size.y - 4.0)), Color.from_hsv(float(i) / float(segments - 1), 1.0, 1.0))
	var marker_x := hue * size.x
	draw_line(Vector2(marker_x, 0.0), Vector2(marker_x, size.y), Color("#071522"), 5.0)
	draw_line(Vector2(marker_x, 0.0), Vector2(marker_x, size.y), Color.WHITE, 2.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			_update_hue(event.position.x)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		_update_hue(event.position.x)
		accept_event()
	elif event is InputEventScreenTouch:
		dragging = event.pressed
		if dragging:
			_update_hue(event.position.x)
			accept_event()
	elif event is InputEventScreenDrag and dragging:
		_update_hue(event.position.x)
		accept_event()

func _update_hue(x: float) -> void:
	if size.x <= 0.0:
		return
	hue = clampf(x / size.x, 0.0, 1.0)
	queue_redraw()
	hue_changed.emit(hue)
