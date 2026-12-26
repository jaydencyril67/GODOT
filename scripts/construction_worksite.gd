extends Control

signal back_requested
signal worksite_requested(worksite: String)

func _on_back_button_pressed() -> void:
	back_requested.emit()


func _on_plot_pressed() -> void:
	worksite_requested.emit("PLOT")


func _on_building_pressed() -> void:
	worksite_requested.emit("BUILDING")
