extends Control
class_name BuildingFloorCustomSlider

signal value_changed(value: float)

@export_range(1.0, 30.0, 1.0) var min_value: float = 1.0
@export_range(1.0, 30.0, 1.0) var max_value: float = 30.0
@export_range(1.0, 30.0, 1.0) var step: float = 1.0
@export_range(1.0, 30.0, 1.0) var value: float = 1.0

const TRACK_WIDTH: float = 8.0
const TRACK_INSET: float = 12.0
const THUMB_SIZE: Vector2 = Vector2(26.0, 26.0)

var _dragging: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sync_visuals()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_sync_visuals()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if _dragging:
			_set_value_from_pointer(event.position.y)
			accept_event()
		elif event.is_released():
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_set_value_from_pointer(event.position.y)
		accept_event()
	elif event is InputEventScreenTouch:
		_dragging = event.pressed
		if _dragging:
			_set_value_from_pointer(event.position.y)
		accept_event()
	elif event is InputEventScreenDrag and _dragging:
		_set_value_from_pointer(event.position.y)
		accept_event()


func set_value_no_signal(next_value: float) -> void:
	value = _quantize_value(next_value)
	_sync_visuals()


func set_value_and_emit(next_value: float) -> void:
	var next := _quantize_value(next_value)
	if is_equal_approx(next, value):
		return
	value = next
	_sync_visuals()
	value_changed.emit(value)


func _set_value_from_pointer(pointer_y: float) -> void:
	var usable_height := maxf(1.0, size.y - TRACK_INSET * 2.0)
	var ratio := clampf((size.y - TRACK_INSET - pointer_y) / usable_height, 0.0, 1.0)
	set_value_and_emit(min_value + ratio * (max_value - min_value))


func _quantize_value(raw_value: float) -> float:
	var safe_step := maxf(step, 0.001)
	var stepped := min_value + roundf((raw_value - min_value) / safe_step) * safe_step
	return clampf(stepped, min_value, max_value)


func _sync_visuals() -> void:
	var track := get_node_or_null("Track") as ColorRect
	var fill := get_node_or_null("Fill") as ColorRect
	var thumb := get_node_or_null("Thumb") as Panel
	if track == null or fill == null or thumb == null:
		return
	var track_height := maxf(1.0, size.y - TRACK_INSET * 2.0)
	var track_x := (size.x - TRACK_WIDTH) * 0.5
	var ratio := clampf((value - min_value) / maxf(1.0, max_value - min_value), 0.0, 1.0)
	track.position = Vector2(track_x, TRACK_INSET)
	track.size = Vector2(TRACK_WIDTH, track_height)
	fill.position = Vector2(track_x, TRACK_INSET + track_height * (1.0 - ratio))
	fill.size = Vector2(TRACK_WIDTH, track_height * ratio)
	var thumb_center_y := TRACK_INSET + track_height * (1.0 - ratio)
	thumb.position = Vector2((size.x - THUMB_SIZE.x) * 0.5, thumb_center_y - THUMB_SIZE.y * 0.5)
	thumb.size = THUMB_SIZE
