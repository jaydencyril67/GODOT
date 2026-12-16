extends Button

@export var points_right := true

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(54.0, 54.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	var fill := Color("#292D2F") if disabled else (Color("#6F4B20") if is_hovered() else Color("#15191C"))
	if is_pressed():
		fill = Color("#24282A") if disabled else Color("#523817")
	draw_circle(centre + Vector2(0.0, 2.0), radius + 1.0, Color(0.0, 0.0, 0.0, 0.42))
	draw_circle(centre, radius, fill)
	draw_arc(centre, radius - 1.0, PI * 1.08, PI * 1.92, 48, Color(0.94, 0.91, 0.84, 0.78 if not disabled else 0.24), 1.5, true)
	draw_arc(centre, radius - 1.5, -PI * 0.08, PI * 0.88, 48, Color(0.79, 0.61, 0.35, 0.36 if not disabled else 0.10), 1.0, true)
	var direction := 1.0 if points_right else -1.0
	var arrow_color := Color("#F2EDE4") if not disabled else Color("#8C8983")
	var tip := centre + Vector2(direction * 7.0, 0.0)
	var upper := centre + Vector2(-direction * 4.5, -7.0)
	var lower := centre + Vector2(-direction * 4.5, 7.0)
	draw_line(upper, tip, arrow_color, 2.8, true)
	draw_line(tip, lower, arrow_color, 2.8, true)
	draw_line(centre + Vector2(-direction * 5.0, 0.0), centre + Vector2(direction * 6.0, 0.0), arrow_color, 2.8, true)
