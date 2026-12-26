extends Control

signal back_requested
signal previous_section_requested
signal next_section_requested

const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
var building_shape_index: int = 0


func _ready() -> void:
	set_meta("standard_worksite_shell", true)
	set_meta("worksite_domain", "building")
	set_meta("worksite_layout", "phone_creation_split_preview_controls")
	set_meta("worksite_stage", "empty_shell")
	$ContentMargin/PageLayout/HeaderRow/BackToConstruction.pressed.connect(_on_back_pressed)
	$ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton.pressed.connect(_on_previous_section_pressed)
	$ContentMargin/PageLayout/WorksiteFooter/NextSectionButton.pressed.connect(_on_next_section_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/PreviousBuildingShapeButton.pressed.connect(_on_previous_building_shape_pressed)
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/NextBuildingShapeButton.pressed.connect(_on_next_building_shape_pressed)
	_update_building_shape_label()


func _on_back_pressed() -> void:
	back_requested.emit()


func _on_previous_section_pressed() -> void:
	previous_section_requested.emit()


func _on_next_section_pressed() -> void:
	next_section_requested.emit()


func _on_previous_building_shape_pressed() -> void:
	building_shape_index = posmod(building_shape_index - 1, BUILDING_SHAPES.size())
	_update_building_shape_label()


func _on_next_building_shape_pressed() -> void:
	building_shape_index = posmod(building_shape_index + 1, BUILDING_SHAPES.size())
	_update_building_shape_label()


func _update_building_shape_label() -> void:
	$ContentMargin/PageLayout/BuildingWorksiteWorkspace/BuildingControlsRegion/BuildingSectionContentHost/BuildingShapeSelector/BuildingShapeHeading.text = BUILDING_SHAPES[building_shape_index]
