class_name BuildingWorksiteColorBoxPicker
extends Control

signal color_changed(color: Color)

const HORIZONTAL_SEGMENTS: int = 36
const VERTICAL_SEGMENTS: int = 20
const HUE_SEGMENTS: int = 48
const PANEL_MARGIN: float = 10.0

var _selected_color: Color = Color("#D8D1C4")
var _hue: float = 0.105
var _saturation: float = 0.09
var _value: float = 0.85

@export var selected_color: Color = Color("#D8D1C4"):
	get:
		return _selected_color
	set(value):
		_selected_color = Color(value.r, value.g, value.b, 1.0)
		_sync_hsv_from_color()
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_sync_hsv_from_color()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var spectrum_rect: Rect2 = _get_spectrum_rect()
	var horizontal_step: float = spectrum_rect.size.x / float(HORIZONTAL_SEGMENTS)
	var vertical_step: float = spectrum_rect.size.y / float(VERTICAL_SEGMENTS)

	# The large colour box is a true saturation/value field for the selected hue.
	for row in range(VERTICAL_SEGMENTS):
		var brightness: float = 1.0 - float(row) / float(VERTICAL_SEGMENTS - 1)
		for column in range(HORIZONTAL_SEGMENTS):
			var saturation: float = float(column) / float(HORIZONTAL_SEGMENTS - 1)
			var cell := Rect2(
				Vector2(spectrum_rect.position.x + float(column) * horizontal_step, spectrum_rect.position.y + float(row) * vertical_step),
				Vector2(horizontal_step + 0.6, vertical_step + 0.6)
			)
			draw_rect(cell, Color.from_hsv(_hue, saturation, brightness, 1.0), true)

	draw_rect(spectrum_rect, Color(0.91, 0.93, 0.95, 0.95), false, 1.4)
	var marker_position := Vector2(
		spectrum_rect.position.x + _saturation * spectrum_rect.size.x,
		spectrum_rect.position.y + (1.0 - _value) * spectrum_rect.size.y
	)
	draw_circle(marker_position, 8.0, Color(0.04, 0.05, 0.07, 0.95))
	draw_arc(marker_position, 7.0, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 1.0), 2.0, true)

	# A separate full hue strip keeps every hue reachable without a default picker popup.
	var hue_rect: Rect2 = _get_hue_rect()
	var hue_step: float = hue_rect.size.x / float(HUE_SEGMENTS)
	for segment in range(HUE_SEGMENTS):
		var hue_cell := Rect2(
			Vector2(hue_rect.position.x + float(segment) * hue_step, hue_rect.position.y),
			Vector2(hue_step + 0.6, hue_rect.size.y)
		)
		draw_rect(hue_cell, Color.from_hsv(float(segment) / float(HUE_SEGMENTS - 1), 1.0, 1.0, 1.0), true)
	draw_rect(hue_rect, Color(0.91, 0.93, 0.95, 0.95), false, 1.2)
	var hue_marker_x: float = hue_rect.position.x + _hue * hue_rect.size.x
	draw_line(Vector2(hue_marker_x, hue_rect.position.y - 2.0), Vector2(hue_marker_x, hue_rect.end.y + 2.0), Color(0.03, 0.04, 0.06, 1.0), 4.0, true)
	draw_line(Vector2(hue_marker_x, hue_rect.position.y - 2.0), Vector2(hue_marker_x, hue_rect.end.y + 2.0), Color(1.0, 1.0, 1.0, 1.0), 1.5, true)

	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(PANEL_MARGIN, size.y - 10.0), "#" + _selected_color.to_html(false).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(0.94, 0.94, 0.92, 1.0))
	var swatch_rect := Rect2(Vector2(maxf(PANEL_MARGIN, size.x - 56.0), size.y - 31.0), Vector2(46.0, 23.0))
	draw_rect(swatch_rect, _selected_color, true)
	draw_rect(swatch_rect, Color(0.91, 0.93, 0.95, 0.95), false, 1.2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			apply_pointer_position(mouse_event.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var motion_event := event as InputEventMouseMotion
		if (motion_event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			apply_pointer_position(motion_event.position)
			accept_event()
	elif event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			apply_pointer_position(touch_event.position)
			accept_event()
	elif event is InputEventScreenDrag:
		var drag_event := event as InputEventScreenDrag
		apply_pointer_position(drag_event.position)
		accept_event()


func apply_pointer_position(local_position: Vector2) -> void:
	var spectrum_rect: Rect2 = _get_spectrum_rect()
	var hue_rect: Rect2 = _get_hue_rect()
	if spectrum_rect.has_point(local_position):
		_saturation = clampf((local_position.x - spectrum_rect.position.x) / spectrum_rect.size.x, 0.0, 1.0)
		_value = 1.0 - clampf((local_position.y - spectrum_rect.position.y) / spectrum_rect.size.y, 0.0, 1.0)
		_apply_hsv_color()
	elif hue_rect.has_point(local_position):
		_hue = clampf((local_position.x - hue_rect.position.x) / hue_rect.size.x, 0.0, 1.0)
		_apply_hsv_color()


func _get_spectrum_rect() -> Rect2:
	var field_height: float = minf(maxf(54.0, size.y * 0.58), maxf(54.0, size.y - 76.0))
	return Rect2(Vector2(PANEL_MARGIN, PANEL_MARGIN), Vector2(maxf(1.0, size.x - PANEL_MARGIN * 2.0), field_height))


func _get_hue_rect() -> Rect2:
	var spectrum_rect: Rect2 = _get_spectrum_rect()
	return Rect2(Vector2(PANEL_MARGIN, spectrum_rect.end.y + 8.0), Vector2(maxf(1.0, size.x - PANEL_MARGIN * 2.0), 16.0))


func _sync_hsv_from_color() -> void:
	_hue = _selected_color.h
	_saturation = _selected_color.s
	_value = _selected_color.v


func _apply_hsv_color() -> void:
	_selected_color = Color.from_hsv(_hue, _saturation, _value, 1.0)
	queue_redraw()
	color_changed.emit(_selected_color)
