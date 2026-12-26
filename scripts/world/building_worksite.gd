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
	_connect_interaction("ContentMargin/PageLayout/HeaderRow/BackToConstruction", "pressed", "_on_back_pressed")
	_connect_interaction("ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton", "pressed", "_on_previous_section_pressed")
	_connect_interaction("ContentMargin/PageLayout/WorksiteFooter/NextSectionButton", "pressed", "_on_next_section_pressed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/PreviousBuildingShapeButton", "pressed", "_on_previous_building_shape_pressed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/NextBuildingShapeButton", "pressed", "_on_next_building_shape_pressed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/PreviousFloorButton", "pressed", "_on_previous_floor_pressed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/NextFloorButton", "pressed", "_on_next_floor_pressed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/FloorCountSlider", "value_changed", "_on_floor_slider_value_changed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/PreviousBodyTypeButton", "pressed", "_on_previous_body_type_pressed")
	_connect_interaction("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/NextBodyTypeButton", "pressed", "_on_next_body_type_pressed")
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


func _connect_interaction(node_path: NodePath, signal_name: String, method_name: String) -> void:
	var target := get_node_or_null(node_path)
	var callback := Callable(self, method_name)
	if target == null:
		push_error("[BuildingWorksite] Missing interaction node: " + str(node_path))
		return
	if not target.has_signal(signal_name):
		push_error("[BuildingWorksite] Missing signal %s on %s" % [signal_name, str(node_path)])
		return
	if not target.is_connected(signal_name, callback):
		target.connect(signal_name, callback)



func _on_back_pressed() -> void:
	back_requested.emit()


func _on_previous_section_pressed() -> void:
	current_section_index = maxi(0, current_section_index - 1)
	_update_section_display()
	previous_section_requested.emit()


func _on_next_section_pressed() -> void:
	current_section_index = mini(2, current_section_index + 1)
	_update_section_display()
	next_section_requested.emit()


func _on_previous_building_shape_pressed() -> void:
	building_shape_index = posmod(building_shape_index - 1, BUILDING_SHAPES.size())
	_update_building_shape_label()


func _on_next_building_shape_pressed() -> void:
	building_shape_index = posmod(building_shape_index + 1, BUILDING_SHAPES.size())
	_update_building_shape_label()


func _update_building_shape_label() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/BuildingShapeHeading.text = BUILDING_SHAPES[building_shape_index]


func _on_previous_body_type_pressed() -> void:
	body_type_index = posmod(body_type_index - 1, BODY_TYPES.size())
	_update_body_type_label()


func _on_next_body_type_pressed() -> void:
	body_type_index = posmod(body_type_index + 1, BODY_TYPES.size())
	_update_body_type_label()


func _update_body_type_label() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/BodyTypeHeading.text = BODY_TYPES[body_type_index]


func _update_section_display() -> void:
	var shape_host: Control = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost
	var floor_host: Control = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent
	var body_type_host: Control = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent
	var heading: Label = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionHeaderRow/BuildingSectionHeading
	var counter: Label = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionHeaderRow/BuildingSectionCounter
	shape_host.visible = current_section_index == 0
	floor_host.visible = current_section_index == 1
	body_type_host.visible = current_section_index == 2
	heading.text = ["BUILDING SHAPE", "NUMBER OF FLOORS", "BODY TYPE"][current_section_index]
	counter.text = ["01", "02", "03"][current_section_index]


func _on_previous_floor_pressed() -> void:
	_set_floor_count(floor_count - 1)


func _on_next_floor_pressed() -> void:
	_set_floor_count(floor_count + 1)


func _on_floor_slider_value_changed(value: float) -> void:
	_set_floor_count(int(value), false)


func _set_floor_count(value: int, update_slider: bool = true) -> void:
	floor_count = clampi(value, 1, 30)
	var slider: BuildingFloorCustomSlider = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/FloorCountSlider
	if update_slider:
		slider.set_value_no_signal(floor_count)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountValue.text = str(floor_count)
