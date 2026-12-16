extends CanvasLayer

signal back_requested
signal category_requested(category: String)


func _on_back_button_pressed() -> void:
	back_requested.emit()


func _on_phone_category_pressed() -> void:
	category_requested.emit("PHONE")


func _on_processor_category_pressed() -> void:
	category_requested.emit("PROCESSOR")


func _on_os_category_pressed() -> void:
	category_requested.emit("OPERATING SYSTEM")


func _on_camera_category_pressed() -> void:
	category_requested.emit("CAMERA")
