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
	set_meta("standard_worksite_shell", true)
	set_meta("worksite_domain", "building")
	set_meta("worksite_layout", "phone_creation_split_preview_controls")
	set_meta("worksite_stage", "building_worksite_sections")
	$ContentMargin/PageLayout/HeaderRow/BackToConstruction.pressed.connect(_on_back_pressed)
	$ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton.pressed.connect(_on_previous_section_pressed)
	$ContentMargin/PageLayout/WorksiteFooter/NextSectionButton.pressed.connect(_on_next_section_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/PreviousFloorButton.pressed.connect(_on_previous_floor_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/NextFloorButton.pressed.connect(_on_next_floor_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/FloorCountContent/FloorCountLayout/FloorCountSelector/FloorCountSlider.value_changed.connect(_on_floor_slider_value_changed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/PreviousBuildingShapeButton.pressed.connect(_on_previous_building_shape_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/NextBuildingShapeButton.pressed.connect(_on_next_building_shape_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/PreviousBodyTypeButton.pressed.connect(_on_previous_body_type_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BodyTypeContent/BodyTypeSelector/NextBodyTypeButton.pressed.connect(_on_next_body_type_pressed)
	_update_building_shape_label()
	_update_body_type_label()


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
