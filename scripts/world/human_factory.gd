extends Node3D
## Empty, standalone Human Factory entry scene.
## Character assets and preview controls will be added in a later step.

signal back_requested


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
