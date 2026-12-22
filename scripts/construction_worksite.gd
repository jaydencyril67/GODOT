extends Control

signal back_requested

@onready var upper_row: ScrollContainer = $ContentMargin/PageLayout/UpperRow
@onready var lower_row: ScrollContainer = $ContentMargin/PageLayout/LowerRow
@onready var back_button: Button = $ContentMargin/PageLayout/HeaderRow/BackToWorld

func _ready() -> void:
	back_button.pressed.connect(func() -> void:
		back_requested.emit()
	)

func _input(event: InputEvent) -> void:
	if not visible or not is_node_ready() or not event is InputEventScreenDrag:
		return

	var drag := event as InputEventScreenDrag
	if upper_row.get_global_rect().has_point(drag.position):
		_scroll_from_drag(upper_row, drag.relative.x)
		get_viewport().set_input_as_handled()
	elif lower_row.get_global_rect().has_point(drag.position):
		_scroll_from_drag(lower_row, drag.relative.x)
		get_viewport().set_input_as_handled()

func _scroll_from_drag(row: ScrollContainer, drag_x: float) -> void:
	var scroll_bar := row.get_h_scroll_bar()
	var maximum := maxi(0, roundi(scroll_bar.max_value - scroll_bar.page))
	row.scroll_horizontal = clampi(row.scroll_horizontal - roundi(drag_x), 0, maximum)
