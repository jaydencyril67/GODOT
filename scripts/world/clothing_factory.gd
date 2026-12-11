extends Node3D
## Empty first-stage Clothing Factory workspace. Garment creation is intentionally
## not implemented yet; this scene establishes navigation and the neutral ash view.

signal back_requested


func _ready() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "ClothingFactoryEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#A6A6A6")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#FFFFFF")
	environment.ambient_light_energy = 0.0
	world_environment.environment = environment
	add_child(world_environment)

	var camera := Camera3D.new()
	camera.name = "ClothingFactoryCamera"
	camera.position = Vector3(0.0, 0.0, 5.0)
	camera.current = true
	add_child(camera)

	_build_navigation()


func _build_navigation() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ClothingFactoryNavigation"
	canvas.layer = 10
	add_child(canvas)

	var back_button := Button.new()
	back_button.text = "BACK"
	back_button.position = Vector2(20.0, 20.0)
	back_button.custom_minimum_size = Vector2(112.0, 46.0)
	back_button.pressed.connect(func(): back_requested.emit())
	canvas.add_child(back_button)

	var title := Label.new()
	title.text = "CLOTHING FACTORY"
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 24.0
	title.offset_bottom = 64.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	canvas.add_child(title)
