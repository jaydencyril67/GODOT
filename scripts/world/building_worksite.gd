extends Control

signal back_requested
signal previous_section_requested
signal next_section_requested

const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const BODY_TYPES: Array[String] = ["CONVENTIONAL", "SKYSCRAPER"]
const FLOOR_DESIGNS: Array[String] = ["Floor 1", "Floor 2", "Floor 3"]
const DOOR_DESIGNS: Array[String] = ["WOOD", "STEEL", "GLASS"]
const DOOR_TYPES: Array[String] = ["SWING", "SLIDE"]

var building_shape_index: int = 0
var body_type_index: int = 0
var current_section_index: int = 0
var floor_count: int = 1
var building_width_meters: int = 5
var building_depth_meters: int = 5
var stairs_count: int = 0
var elevator_count: int = 0
var rooms_per_floor: int = 1
var floor_design_index: int = 0
var door_design_index: int = 0
var door_type_index: int = 0


func _ready() -> void:
	# The root catches empty-space input; authored containers pass it through.
	# Buttons and both custom sliders retain their own interactive hit areas.
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_set_container_input_passthrough(self)
	_update_section_display()
	_update_building_shape_label()
	_update_body_type_label()
	_set_floor_count(floor_count)
	_set_building_width(building_width_meters)
	_set_building_depth(building_depth_meters)
	_set_rooms_per_floor(rooms_per_floor)
	_set_navigation_count_labels()
	_update_floor_design_selection()
	_update_door_design_selection()
	_update_door_type_selection()
	_update_navigation_availability()


func _set_container_input_passthrough(node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			child.mouse_filter = Control.MOUSE_FILTER_STOP
		elif child is BuildingFloorCustomSlider:
			child.mouse_filter = Control.MOUSE_FILTER_STOP
			# Track, fill and thumb are visual-only; keep them from intercepting
			# the slider's mouse/touch events.
			for slider_child in child.get_children():
				if slider_child is Control:
					slider_child.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		elif child is Container:
			child.mouse_filter = Control.MOUSE_FILTER_PASS
		_set_container_input_passthrough(child)


func _on_back_pressed() -> void:
	back_requested.emit()


func _on_previous_section_pressed() -> void:
	current_section_index = maxi(0, current_section_index - 1)
	_update_section_display()
	previous_section_requested.emit()


func _on_next_section_pressed() -> void:
	current_section_index = mini(8, current_section_index + 1)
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
	var controls_region: String = "ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion"
	var shape_host: Control = get_node(controls_region + "/" + "BuildingSectionContentHost")
	var floor_host: Control = get_node(controls_region + "/" + "FloorCountContent")
	var body_type_host: Control = get_node(controls_region + "/" + "BodyTypeContent")
	var width_host: Control = get_node(controls_region + "/" + "BuildingWidthContent")
	var depth_host: Control = get_node(controls_region + "/" + "BuildingDepthContent")
	var navigation_host: Control = get_node(controls_region + "/" + "NavigationContent")
	var rooms_host: Control = get_node(controls_region + "/" + "RoomsPerFloorContent")
	var floor_design_host: Control = get_node(controls_region + "/" + "FloorDesignContent")
	var doors_host: Control = get_node(controls_region + "/" + "DoorsContent")
	var heading: Label = get_node(controls_region + "/" + "BuildingSectionHeaderRow/BuildingSectionHeading")
	var counter: Label = get_node(controls_region + "/" + "BuildingSectionHeaderRow/BuildingSectionCounter")

	shape_host.visible = current_section_index == 0
	floor_host.visible = current_section_index == 1
	body_type_host.visible = current_section_index == 2
	width_host.visible = current_section_index == 3
	depth_host.visible = current_section_index == 4
	navigation_host.visible = current_section_index == 5
	rooms_host.visible = current_section_index == 6
	floor_design_host.visible = current_section_index == 7
	doors_host.visible = current_section_index == 8
	heading.text = ["BUILDING SHAPE", "NUMBER OF FLOORS", "BODY TYPE", "BUILDING WIDTH", "BUILDING DEPTH", "NAVIGATION", "ROOMS PER FLOOR", "FLOOR DESIGN", "DOORS"][current_section_index]
	counter.text = ["01", "02", "03", "04", "05", "06", "07", "08", "09"][current_section_index]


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
	if floor_count == 1:
		stairs_count = 0
		elevator_count = 0
		_set_navigation_count_labels()
	_update_navigation_availability()


func _on_previous_building_width_pressed() -> void:
	_set_building_width(building_width_meters - 1)


func _on_next_building_width_pressed() -> void:
	_set_building_width(building_width_meters + 1)


func _on_building_width_slider_value_changed(value: float) -> void:
	_set_building_width(int(value), false)


func _set_building_width(value: int, update_slider: bool = true) -> void:
	building_width_meters = clampi(value, 5, 80)
	var slider: BuildingFloorCustomSlider = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent/BuildingWidthLayout/BuildingWidthSelector/BuildingWidthSlider
	if update_slider:
		slider.set_value_no_signal(building_width_meters)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingWidthContent/BuildingWidthLayout/BuildingWidthValue.text = str(building_width_meters) + " m"

func _on_previous_building_depth_pressed() -> void:
	_set_building_depth(building_depth_meters - 1)


func _on_next_building_depth_pressed() -> void:
	_set_building_depth(building_depth_meters + 1)


func _on_building_depth_slider_value_changed(value: float) -> void:
	_set_building_depth(int(value), false)


func _set_building_depth(value: int, update_slider: bool = true) -> void:
	building_depth_meters = clampi(value, 5, 100)
	var slider: BuildingFloorCustomSlider = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent/BuildingDepthLayout/BuildingDepthSelector/BuildingDepthSlider
	if update_slider:
		slider.set_value_no_signal(building_depth_meters)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingDepthContent/BuildingDepthLayout/BuildingDepthValue.text = str(building_depth_meters) + " m"

func _on_previous_rooms_per_floor_pressed() -> void:
	_set_rooms_per_floor(rooms_per_floor - 1)


func _on_next_rooms_per_floor_pressed() -> void:
	_set_rooms_per_floor(rooms_per_floor + 1)


func _on_rooms_per_floor_slider_value_changed(value: float) -> void:
	_set_rooms_per_floor(int(value), false)


func _set_rooms_per_floor(value: int, update_slider: bool = true) -> void:
	rooms_per_floor = clampi(value, 1, 50)
	var slider: BuildingFloorCustomSlider = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/RoomsPerFloorSlider
	if update_slider:
		slider.set_value_no_signal(rooms_per_floor)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorValue.text = str(rooms_per_floor)


func _on_previous_floor_design_pressed() -> void:
	floor_design_index = posmod(floor_design_index - 1, FLOOR_DESIGNS.size())
	_update_floor_design_selection()


func _on_next_floor_design_pressed() -> void:
	floor_design_index = posmod(floor_design_index + 1, FLOOR_DESIGNS.size())
	_update_floor_design_selection()


func _update_floor_design_selection() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent/FloorDesignSelector/FloorDesignHeading.text = FLOOR_DESIGNS[floor_design_index]


func _on_previous_door_design_pressed() -> void:
	door_design_index = posmod(door_design_index - 1, DOOR_DESIGNS.size())
	_update_door_design_selection()


func _on_next_door_design_pressed() -> void:
	door_design_index = posmod(door_design_index + 1, DOOR_DESIGNS.size())
	_update_door_design_selection()


func _update_door_design_selection() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorDesignSelector/DoorDesignSwitchRow/DoorDesignValue.text = DOOR_DESIGNS[door_design_index]


func _on_previous_door_type_pressed() -> void:
	door_type_index = posmod(door_type_index - 1, DOOR_TYPES.size())
	_update_door_type_selection()


func _on_next_door_type_pressed() -> void:
	door_type_index = posmod(door_type_index + 1, DOOR_TYPES.size())
	_update_door_type_selection()


func _update_door_type_selection() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/DoorsContent/DoorsLayout/DoorTypeSelector/DoorTypeSwitchRow/DoorTypeValue.text = DOOR_TYPES[door_type_index]


func _on_previous_stairs_pressed() -> void:
	if floor_count < 2:
		return
	_set_stairs_count(stairs_count - 1)


func _on_next_stairs_pressed() -> void:
	if floor_count < 2:
		return
	_set_stairs_count(stairs_count + 1)


func _on_previous_elevator_pressed() -> void:
	if floor_count < 2:
		return
	_set_elevator_count(elevator_count - 1)


func _on_next_elevator_pressed() -> void:
	if floor_count < 2:
		return
	_set_elevator_count(elevator_count + 1)


func _set_stairs_count(value: int) -> void:
	stairs_count = clampi(value, 0, 10)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/StairsValue.text = str(stairs_count)


func _set_elevator_count(value: int) -> void:
	elevator_count = clampi(value, 0, 10)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/ElevatorValue.text = str(elevator_count)


func _set_navigation_count_labels() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/StairsValue.text = str(stairs_count)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/ElevatorValue.text = str(elevator_count)


func _update_navigation_availability() -> void:
	var navigation_enabled := floor_count >= 2
	var navigation_button_paths := [
		"ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/PreviousStairsButton",
		"ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/StairsSelector/StairsSwitchRow/NextStairsButton",
		"ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/PreviousElevatorButton",
		"ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/NavigationContent/NavigationLayout/ElevatorSelector/ElevatorSwitchRow/NextElevatorButton"
	]
	for button_path in navigation_button_paths:
		var button := get_node(button_path) as Button
		button.disabled = not navigation_enabled
		button.queue_redraw()

