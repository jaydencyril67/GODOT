extends Control

signal back_requested
signal worksite_requested(worksite: String)

func _on_back_button_pressed() -> void:
	back_requested.emit()

func _on_fence_pressed() -> void:
	worksite_requested.emit("FENCE")

func _on_gate_pressed() -> void:
	worksite_requested.emit("GATE")

func _on_ground_pressed() -> void:
	worksite_requested.emit("GROUND")

func _on_building_pressed() -> void:
	worksite_requested.emit("BUILDING")
