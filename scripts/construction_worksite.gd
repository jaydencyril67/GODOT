extends Control

signal back_requested

const SCROLL_SMOOTHNESS := 18.0
const DRAG_SENSITIVITY := 1.0

@onready var worksite_scroll: ScrollContainer = $ContentMargin/PageLayout/WorksiteScroll
@onready var back_button: Button = $ContentMargin/PageLayout/HeaderRow/BackToWorld

var _target_scroll: float = 0.0
var _smooth_scroll: float = 0.0

func _ready() -> void:
	back_button.pressed.connect(func() -> void:
		back_requested.emit()
	)
	_smooth_scroll = float(worksite_scroll.scroll_horizontal)
	_target_scroll = _smooth_scroll
	# Hide only the scrollbar; do not modulate the ScrollContainer or its cards.
	worksite_scroll.get_h_scroll_bar().modulate = Color(1.0, 1.0, 1.0, 0.0)

func _process(delta: float) -> void:
	if not is_node_ready():
		return
	var maximum := _get_scroll_limit()
	_target_scroll = clampf(_target_scroll, 0.0, maximum)
	var weight := 1.0 - exp(-SCROLL_SMOOTHNESS * maxf(delta, 0.0))
	_smooth_scroll = lerpf(_smooth_scroll, _target_scroll, weight)
	if absf(_smooth_scroll - _target_scroll) < 0.25:
		_smooth_scroll = _target_scroll
	worksite_scroll.scroll_horizontal = roundi(_smooth_scroll)

func _input(event: InputEvent) -> void:
	if not visible or not is_node_ready():
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if worksite_scroll.get_global_rect().has_point(drag.position):
			_queue_scroll(-drag.relative.x * DRAG_SENSITIVITY)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var motion := event as InputEventMouseMotion
		if worksite_scroll.get_global_rect().has_point(motion.position):
			_queue_scroll(-motion.relative.x * DRAG_SENSITIVITY)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var wheel := event as InputEventMouseButton
		if worksite_scroll.get_global_rect().has_point(wheel.position):
			if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
				_queue_scroll(-72.0)
				get_viewport().set_input_as_handled()
			elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_queue_scroll(72.0)
				get_viewport().set_input_as_handled()

func _queue_scroll(delta_x: float) -> void:
	_target_scroll = clampf(_target_scroll + delta_x, 0.0, _get_scroll_limit())

func _get_scroll_limit() -> float:
	var scroll_bar := worksite_scroll.get_h_scroll_bar()
	return maxf(0.0, scroll_bar.max_value - scroll_bar.page)
