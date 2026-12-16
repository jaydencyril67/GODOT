class_name PhoneWorksiteDeviceColorSpectrum
extends Control

signal color_changed(color: Color)
var hue := 0.0
var saturation := 1.0
var brightness := 1.0
var spectrum_texture: ImageTexture
var dragging := false

func _ready() -> void:
	# Keep the minimum height configured by the color panel; do not overwrite it here.
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rebuild_spectrum()
	queue_redraw()

func set_hue(value: float) -> void:
	hue = fposmod(value, 1.0)
	_rebuild_spectrum()
	queue_redraw()

func set_color_value(color: Color) -> void:
	var next_hue := color.h
	if not is_equal_approx(hue, next_hue):
		hue = next_hue
		_rebuild_spectrum()
	saturation = color.s
	brightness = color.v
	queue_redraw()

func _rebuild_spectrum() -> void:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			image.set_pixel(x, y, Color.from_hsv(hue, float(x) / 127.0, 1.0 - float(y) / 127.0))
	spectrum_texture = ImageTexture.create_from_image(image)

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if spectrum_texture:
		draw_texture_rect(spectrum_texture, rect, false)
	draw_rect(rect, Color("#C58A3A"), false, 1.0)
	var cursor := Vector2(saturation * size.x, (1.0 - brightness) * size.y)
	draw_circle(cursor, 7.0, Color("#071522"))
	draw_arc(cursor, 7.0, 0.0, TAU, 32, Color.WHITE, 2.0, true)
	draw_circle(cursor, 2.0, Color.WHITE)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			_update_from_position(event.position)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		_update_from_position(event.position)
		accept_event()
	elif event is InputEventScreenTouch:
		dragging = event.pressed
		if dragging:
			_update_from_position(event.position)
			accept_event()
	elif event is InputEventScreenDrag and dragging:
		_update_from_position(event.position)
		accept_event()

func _update_from_position(point: Vector2) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	saturation = clampf(point.x / size.x, 0.0, 1.0)
	brightness = 1.0 - clampf(point.y / size.y, 0.0, 1.0)
	queue_redraw()
	color_changed.emit(Color.from_hsv(hue, saturation, brightness))
