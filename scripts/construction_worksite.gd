extends Control

signal back_requested

const SCROLL_SMOOTHNESS := 14.0

@onready var worksite_scroll: ScrollContainer = $ContentMargin/PageLayout/WorksiteScroll
@onready var back_button: Button = $ContentMargin/PageLayout/HeaderRow/BackToWorld

var _target_scroll: float = 0.0

func _ready() -> void:
	back_button.pressed.connect(func() -> void:
		back_requested.emit()
	)
	_target_scroll = float(worksite_scroll.scroll_horizontal)
	# Keep scrolling active while making the scrollbar itself completely invisible.
	worksite_scroll.get_h_scroll_bar().modulate.a = 0.0

func _process(delta: float) -> void:
	if not is_node_ready():
		return
	var current := float(worksite_scroll.scroll_horizontal)
	var weight := 1.0 - exp(-SCROLL_SMOOTHNESS * delta)
	var next_value := lerpf(current, _target_scroll, weight)
	if absf(next_value - _target_scroll) < 0.5:
		next_value = _target_scroll
	worksite_scroll.scroll_horizontal = roundi(next_value)

func _input(event: InputEvent) -> void:
	if not visible or not is_node_ready():
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if worksite_scroll.get_global_rect().has_point(drag.position):
			_queue_scroll(-drag.relative.x)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var motion := event as InputEventMouseMotion
		if worksite_scroll.get_global_rect().has_point(motion.position):
			_queue_scroll(-motion.relative.x)
			get_viewport().set_input_as_handled()

func _queue_scroll(delta_x: float) -> void:
	var scroll_bar := worksite_scroll.get_h_scroll_bar()
	var maximum := maxf(0.0, scroll_bar.max_value - scroll_bar.page)
	_target_scroll = clampf(_target_scroll + delta_x, 0.0, maximum)
