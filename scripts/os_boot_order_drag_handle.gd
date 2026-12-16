extends Control

signal reorder_requested(source_index: int, target_index: int)

var item_index := -1


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(190.0, 42.0)
	var preview_label := Label.new()
	preview_label.text = "MOVING BOOT ITEM"
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.add_child(preview_label)
	set_drag_preview(preview)
	return {"source_index": item_index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("source_index") and int(data["source_index"]) != item_index


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_at_position, data):
		reorder_requested.emit(int(data["source_index"]), item_index)
