extends Control

signal back_requested
signal previous_section_requested
signal next_section_requested

const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const BODY_TYPES: Array[String] = ["CONVENTIONAL", "SKYSCRAPER"]
var building_shape_index: int = 0
var body_type_index: int = 0
var current_section_index: int = 0
var floor_count: int = 1


func _ready() -> void:
	# Keep the authored UI touch-transparent between interactive targets. Containers
	# pass pointer events through; buttons and the custom slider own their hit areas.
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_set_container_input_passthrough(self)
	_update_section_display()


func _set_container_input_passthrough(node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			child.mouse_filter = Control.MOUSE_FILTER_STOP
		elif child is BuildingFloorCustomSlider:
			child.mouse_filter = Control.MOUSE_FILTER_STOP
		elif child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_PASS
		_set_container_input_passthrough(child)

