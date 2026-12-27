extends Control

signal back_requested
signal previous_section_requested
signal next_section_requested
signal balcony_floors_changed(floors: Array[int])
signal building_colors_changed(mode: String, primary_color: Color, secondary_color: Color)
signal internal_layout_changed(layout_type: String, corridor_layout: String)
signal building_approved(width_metres: int, depth_metres: int, building_shape: String)
signal building_configuration_approved(configuration: Dictionary)

const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const BODY_TYPES: Array[String] = ["CONVENTIONAL", "SKYSCRAPER"]
const FLOOR_DESIGNS: Array[String] = ["Floor 1", "Floor 2", "Floor 3"]
const DOOR_DESIGNS: Array[String] = ["WOOD", "STEEL", "GLASS"]
const DOOR_TYPES: Array[String] = ["SWING", "SLIDE"]
const BUILDING_COLOR_MODES: Array[String] = ["PLAIN", "GRADIENT"]
const INTERNAL_LAYOUT_TYPES: Array[String] = ["CORRIDOR", "NO CORRIDOR", "MIXED"]
const CORRIDOR_LAYOUTS: Array[String] = ["STRAIGHT", "CROSS", "L-SHAPE", "T-SHAPE"]
const ROOM_LAYOUT_CALCULATOR := preload("res://scripts/world/building_room_layout.gd")

var building_shape_index: int = 0
var body_type_index: int = 0
var current_section_index: int = 0
var floor_count: int = 1
var building_width_meters: int = 5
var building_depth_meters: int = 5
var stairs_count: int = 0
var elevator_count: int = 0
var rooms_per_floor: int = 1
var maximum_rooms_per_floor: int = 1
var floor_design_index: int = 0
var door_design_index: int = 0
var door_type_index: int = 0
var balcony_floor_index: int = 0
var balcony_enabled_floors: Array[int] = []
var building_color_mode_index: int = 0
var internal_layout_index: int = 0
var corridor_layout_index: int = 0
var building_color_primary: Color = Color("#D8D1C4")
var building_color_secondary: Color = Color("#657E9B")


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
	_set_navigation_count_labels()
	_update_floor_design_selection()
	_update_balcony_selection()
	_update_door_design_selection()
	_update_door_type_selection()
	_update_building_color_selection()
	_update_internal_layout_selection()
	_recalculate_room_capacity()
	_set_rooms_per_floor(rooms_per_floor)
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
	current_section_index = mini(12, current_section_index + 1)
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
	_recalculate_room_capacity()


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
	var balcony_host: Control = get_node(controls_region + "/" + "BalconyContent")
	var building_color_host: Control = get_node(controls_region + "/" + "BuildingColorContent")
	var internal_layout_host: Control = get_node(controls_region + "/" + "InternalLayoutContent")
	var approval_host: Control = get_node(controls_region + "/" + "ApprovalContent")
	var heading: Label = get_node(controls_region + "/" + "BuildingSectionHeaderRow/BuildingSectionHeading")
	var counter: Label = get_node(controls_region + "/" + "BuildingSectionHeaderRow/BuildingSectionCounter")

	shape_host.visible = current_section_index == 0
	floor_host.visible = current_section_index == 1
	body_type_host.visible = current_section_index == 2
	width_host.visible = current_section_index == 3
	depth_host.visible = current_section_index == 4
	navigation_host.visible = current_section_index == 5
	rooms_host.visible = current_section_index == 7
	floor_design_host.visible = current_section_index == 8
	doors_host.visible = current_section_index == 9
	balcony_host.visible = current_section_index == 10
	building_color_host.visible = current_section_index == 11
	internal_layout_host.visible = current_section_index == 6
	approval_host.visible = current_section_index == 12
	heading.text = ["BUILDING SHAPE", "NUMBER OF FLOORS", "BODY TYPE", "BUILDING WIDTH", "BUILDING DEPTH", "NAVIGATION", "INTERNAL LAYOUT", "ROOMS PER FLOOR", "FLOOR DESIGN", "DOORS", "BALCONY", "BUILDING COLOR", "APPROVAL"][current_section_index]
	counter.text = ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10", "11", "12", "13"][current_section_index]
	if current_section_index == 12:
		_update_approval_summary()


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
	if balcony_floor_index >= floor_count:
		balcony_floor_index = floor_count - 1
	var removed_unavailable_balcony_floor := false
	for selected_index in range(balcony_enabled_floors.size() - 1, -1, -1):
		if balcony_enabled_floors[selected_index] > floor_count:
			balcony_enabled_floors.remove_at(selected_index)
			removed_unavailable_balcony_floor = true
	if removed_unavailable_balcony_floor:
		balcony_floors_changed.emit(balcony_enabled_floors.duplicate())
	_update_balcony_selection()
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
	_recalculate_room_capacity()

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
	_recalculate_room_capacity()

func _on_previous_rooms_per_floor_pressed() -> void:
	_set_rooms_per_floor(rooms_per_floor - 1)


func _on_next_rooms_per_floor_pressed() -> void:
	_set_rooms_per_floor(rooms_per_floor + 1)


func _on_rooms_per_floor_slider_value_changed(value: float) -> void:
	_set_rooms_per_floor(int(value), false)


func _set_rooms_per_floor(value: int, _update_slider: bool = true) -> void:
	# Update the range before clamping/synchronizing the selected value. The
	# footprint can shrink from a large building to a 5 m x 5 m footprint in
	# one edit; never leave the custom slider holding a value outside its new
	# capacity, even when this method is reached from the slider callback.
	var slider: BuildingFloorCustomSlider = $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/RoomsPerFloorSlider
	var has_room_capacity := maximum_rooms_per_floor > 0
	slider.min_value = 1.0 if has_room_capacity else 0.0
	slider.max_value = float(maximum_rooms_per_floor) if has_room_capacity else 0.0
	rooms_per_floor = clampi(value, 1, maximum_rooms_per_floor) if has_room_capacity else 0
	# Always synchronize after changing bounds. update_slider is retained for
	# call-site compatibility; the no-signal setter cannot recurse.
	slider.set_value_no_signal(float(rooms_per_floor))
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorValue.text = str(rooms_per_floor)
	var previous_button := $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/PreviousRoomsPerFloorButton as Button
	var next_button := $ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsPerFloorSelector/NextRoomsPerFloorButton as Button
	previous_button.disabled = not has_room_capacity or rooms_per_floor <= 1
	next_button.disabled = not has_room_capacity or rooms_per_floor >= maximum_rooms_per_floor
	var capacity_label := get_node_or_null("ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/RoomsPerFloorContent/RoomsPerFloorLayout/RoomsCapacityValue") as Label
	if is_instance_valid(capacity_label):
		var layout_settings := get_internal_layout_settings()
		var circulation_label := "No corridor"
		if str(layout_settings["layout_type"]) != "NO CORRIDOR":
			circulation_label = "Corridor: %.2f m" % ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH
		capacity_label.text = "Maximum supported: %d rooms · Minimum clear room: %.1f × %.1f m · %s" % [maximum_rooms_per_floor, ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.x, ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.y, circulation_label]


func _recalculate_room_capacity() -> void:
	var layout_settings: Dictionary = get_internal_layout_settings()
	maximum_rooms_per_floor = int(ROOM_LAYOUT_CALCULATOR.calculate_max_rooms(
		float(building_width_meters),
		float(building_depth_meters),
		str(layout_settings["layout_type"]),
		str(layout_settings["corridor_layout"]),
		BUILDING_SHAPES[building_shape_index]
	))
	_set_rooms_per_floor(rooms_per_floor)


func _on_previous_floor_design_pressed() -> void:
	floor_design_index = posmod(floor_design_index - 1, FLOOR_DESIGNS.size())
	_update_floor_design_selection()


func _on_next_floor_design_pressed() -> void:
	floor_design_index = posmod(floor_design_index + 1, FLOOR_DESIGNS.size())
	_update_floor_design_selection()


func _update_floor_design_selection() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorDesignContent/FloorDesignSelector/FloorDesignHeading.text = FLOOR_DESIGNS[floor_design_index]


func _on_previous_balcony_floor_pressed() -> void:
	_set_balcony_floor(balcony_floor_index - 1)


func _on_next_balcony_floor_pressed() -> void:
	_set_balcony_floor(balcony_floor_index + 1)


func _set_balcony_floor(value: int) -> void:
	balcony_floor_index = clampi(value, 0, floor_count - 1)
	_update_balcony_selection()


func _on_select_balcony_pressed() -> void:
	var floor_number: int = balcony_floor_index + 1
	var selected_index: int = balcony_enabled_floors.find(floor_number)
	if selected_index >= 0:
		balcony_enabled_floors.remove_at(selected_index)
	else:
		balcony_enabled_floors.append(floor_number)
		balcony_enabled_floors.sort()
	_update_balcony_selection()
	balcony_floors_changed.emit(balcony_enabled_floors.duplicate())


func _update_balcony_selection() -> void:
	var balcony_path: String = "ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BalconyContent/BalconyLayout"
	var floor_number: int = balcony_floor_index + 1
	var floor_label := get_node(balcony_path + "/BalconyFloorSelector/BalconyFloorValue") as Label
	var previous_button := get_node(balcony_path + "/BalconyFloorSelector/PreviousBalconyFloorButton") as Button
	var next_button := get_node(balcony_path + "/BalconyFloorSelector/NextBalconyFloorButton") as Button
	var select_button := get_node(balcony_path + "/SelectBalconyButton") as Button
	var floor_enabled: bool = balcony_enabled_floors.has(floor_number)
	floor_label.text = "Floor " + str(floor_number)
	previous_button.disabled = balcony_floor_index <= 0
	next_button.disabled = balcony_floor_index >= floor_count - 1
	select_button.set_pressed_no_signal(floor_enabled)
	select_button.text = "SELECTED" if floor_enabled else "SELECT"


func get_selected_balcony_floors() -> Array[int]:
	return balcony_enabled_floors.duplicate()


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


func _on_previous_internal_layout_pressed() -> void:
	internal_layout_index = posmod(internal_layout_index - 1, INTERNAL_LAYOUT_TYPES.size())
	_update_internal_layout_selection()


func _on_next_internal_layout_pressed() -> void:
	internal_layout_index = posmod(internal_layout_index + 1, INTERNAL_LAYOUT_TYPES.size())
	_update_internal_layout_selection()


func _on_previous_corridor_layout_pressed() -> void:
	corridor_layout_index = posmod(corridor_layout_index - 1, CORRIDOR_LAYOUTS.size())
	_update_internal_layout_selection()


func _on_next_corridor_layout_pressed() -> void:
	corridor_layout_index = posmod(corridor_layout_index + 1, CORRIDOR_LAYOUTS.size())
	_update_internal_layout_selection()


func _update_internal_layout_selection() -> void:
	var layout_path: String = "ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/InternalLayoutContent/InternalLayoutOptions"
	get_node(layout_path + "/LayoutTypeSelector/LayoutTypeSwitchRow/LayoutTypeValue").text = INTERNAL_LAYOUT_TYPES[internal_layout_index]
	var has_corridor := internal_layout_index != 1
	get_node(layout_path + "/CorridorLayoutSelector").visible = has_corridor
	get_node(layout_path + "/CorridorLayoutSelector/CorridorLayoutSwitchRow/CorridorLayoutValue").text = CORRIDOR_LAYOUTS[corridor_layout_index]
	internal_layout_changed.emit(INTERNAL_LAYOUT_TYPES[internal_layout_index], CORRIDOR_LAYOUTS[corridor_layout_index] if has_corridor else "")
	_recalculate_room_capacity()


func get_internal_layout_settings() -> Dictionary:
	var has_corridor := internal_layout_index != 1
	return {
		"layout_type": INTERNAL_LAYOUT_TYPES[internal_layout_index],
		"corridor_layout": CORRIDOR_LAYOUTS[corridor_layout_index] if has_corridor else ""
	}


func _on_previous_building_color_mode_pressed() -> void:
	building_color_mode_index = posmod(building_color_mode_index - 1, BUILDING_COLOR_MODES.size())
	_update_building_color_selection()


func _on_next_building_color_mode_pressed() -> void:
	building_color_mode_index = posmod(building_color_mode_index + 1, BUILDING_COLOR_MODES.size())
	_update_building_color_selection()


func _update_building_color_selection() -> void:
	var controls_path: String = "ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingColorContent/BuildingColorLayout"
	var mode_label := get_node(controls_path + "/BuildingColorSelector/BuildingColorModeValue") as Label
	var gradient_panel := get_node(controls_path + "/BuildingColorScroll/BuildingColorPickers/GradientColorPanel") as Control
	mode_label.text = BUILDING_COLOR_MODES[building_color_mode_index]
	gradient_panel.visible = building_color_mode_index == 1
	_emit_building_colors_changed()


func _on_primary_building_color_changed(color: Color) -> void:
	building_color_primary = color
	_emit_building_colors_changed()


func _on_gradient_building_color_changed(color: Color) -> void:
	building_color_secondary = color
	_emit_building_colors_changed()


func _emit_building_colors_changed() -> void:
	building_colors_changed.emit(BUILDING_COLOR_MODES[building_color_mode_index], building_color_primary, building_color_secondary)


func get_building_color_settings() -> Dictionary:
	return {
		"mode": BUILDING_COLOR_MODES[building_color_mode_index],
		"primary_color": building_color_primary,
		"secondary_color": building_color_secondary
	}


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



func _update_approval_summary() -> void:
	var base: String = "ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/ApprovalContent/ApprovalLayout/ApprovalGrid/"
	var layout_settings: Dictionary = get_internal_layout_settings()
	var balcony_text: String = ", ".join(PackedStringArray(balcony_enabled_floors.map(func(floor_number: int) -> String: return str(floor_number))))
	var values := {
		"ShapeValue": "Shape: " + BUILDING_SHAPES[building_shape_index],
		"FloorsValue": "Floors: " + str(floor_count),
		"TypeValue": "Type: " + BODY_TYPES[body_type_index],
		"WidthValue": "Width: " + str(building_width_meters) + " m",
		"DepthValue": "Depth: " + str(building_depth_meters) + " m",
		"StairsValue": "Stairs: " + str(stairs_count),
		"ElevatorsValue": "Elevators: " + str(elevator_count),
		"RoomsValue": "Rooms / Floor: " + str(rooms_per_floor) + " / " + str(maximum_rooms_per_floor) + " max",
		"FloorValue": "Floor: " + FLOOR_DESIGNS[floor_design_index],
		"DoorValue": "Door: " + DOOR_DESIGNS[door_design_index],
		"DoorTypeValue": "Door Type: " + DOOR_TYPES[door_type_index],
		"BalconiesValue": "Balconies: " + (balcony_text if not balcony_text.is_empty() else "None"),
		"LayoutValue": "Layout: " + str(layout_settings["layout_type"]),
		"CorridorValue": "Corridor: " + (str(layout_settings["corridor_layout"]) if not str(layout_settings["corridor_layout"]).is_empty() else "—"),
		"ColorModeValue": "Color: " + BUILDING_COLOR_MODES[building_color_mode_index]
	}
	for node_name in values:
		(get_node(base + node_name) as Label).text = str(values[node_name])
	(get_node(base + "PrimaryColorEntry/PrimaryColorSwatch") as ColorRect).color = building_color_primary
	(get_node(base + "SecondaryColorEntry/SecondaryColorSwatch") as ColorRect).color = building_color_secondary
	(get_node(base + "SecondaryColorEntry") as Control).visible = building_color_mode_index == 1


func get_building_shape_settings() -> Dictionary:
	return {"shape": BUILDING_SHAPES[building_shape_index]}


func get_building_configuration() -> Dictionary:
	var layout_settings: Dictionary = get_internal_layout_settings()
	return {
		"width_metres": building_width_meters,
		"depth_metres": building_depth_meters,
		"shape": BUILDING_SHAPES[building_shape_index],
		"floor_count": floor_count,
		"body_type": BODY_TYPES[body_type_index],
		"rooms_per_floor": rooms_per_floor,
		"maximum_rooms_per_floor": maximum_rooms_per_floor,
		"minimum_room_width_metres": ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.x,
		"minimum_room_depth_metres": ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.y,
		"internal_layout": layout_settings,
		"corridor_width_metres": ROOM_LAYOUT_CALCULATOR.CORRIDOR_WIDTH if str(layout_settings["layout_type"]) != "NO CORRIDOR" else 0.0
	}


func _on_approve_pressed() -> void:
	_recalculate_room_capacity()
	if maximum_rooms_per_floor <= 0 or rooms_per_floor <= 0:
		push_warning("[BuildingWorksite] The selected layout cannot fit a room with the %.1f m x %.1f m minimum. Increase the building size or choose another layout." % [ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.x, ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE.y])
		return
	building_approved.emit(building_width_meters, building_depth_meters, BUILDING_SHAPES[building_shape_index])
	building_configuration_approved.emit(get_building_configuration())
