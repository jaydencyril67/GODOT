extends Control

signal back_requested
signal category_requested(category: String)

@onready var frame: MarginContainer = $Frame
@onready var content: VBoxContainer = $Frame/Content
@onready var top_bar: HBoxContainer = $Frame/Content/TopBar
@onready var grid: GridContainer = $Frame/Content/ResearchCategoryGrid
@onready var back_button: Button = $Frame/Content/TopBar/BackButton

const CATEGORY_BUTTONS := {
	"PHONE": "Frame/Content/ResearchCategoryGrid/PhoneCard/CardContent/ExploreButton",
	"PROCESSOR": "Frame/Content/ResearchCategoryGrid/ProcessorCard/CardContent/ExploreButton",
	"OPERATING SYSTEM": "Frame/Content/ResearchCategoryGrid/OperatingSystemCard/CardContent/ExploreButton",
	"CAMERA": "Frame/Content/ResearchCategoryGrid/CameraCard/CardContent/ExploreButton"
}


func _ready() -> void:
	back_button.pressed.connect(func() -> void: back_requested.emit())
	for category in CATEGORY_BUTTONS:
		var button := get_node(CATEGORY_BUTTONS[category]) as Button
		button.pressed.connect(_on_category_pressed.bind(category))
	_apply_responsive_layout()
	get_viewport().size_changed.connect(_apply_responsive_layout)


func _exit_tree() -> void:
	var viewport := get_viewport()
	if is_instance_valid(viewport) and viewport.size_changed.is_connected(_apply_responsive_layout):
		viewport.size_changed.disconnect(_apply_responsive_layout)


func _on_category_pressed(category: String) -> void:
	category_requested.emit(category)


func _apply_responsive_layout() -> void:
	var viewport_size := get_viewport_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var margin_x := 14 if compact else 48
	var margin_y := 12 if compact else 24
	frame.add_theme_constant_override("margin_left", margin_x)
	frame.add_theme_constant_override("margin_right", margin_x)
	frame.add_theme_constant_override("margin_top", margin_y)
	frame.add_theme_constant_override("margin_bottom", margin_y)
	content.add_theme_constant_override("separation", 10 if compact else 16)
	grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	grid.columns = 2
	for card in grid.get_children():
		if card is Control:
			card.custom_minimum_size.y = 108.0 if compact else 170.0
	for button_path in CATEGORY_BUTTONS.values():
		var button := get_node(button_path) as Button
		button.custom_minimum_size.y = 34.0 if compact else 48.0
	back_button.custom_minimum_size = Vector2(94.0 if compact else 124.0, 40.0 if compact else 48.0)
