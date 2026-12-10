extends Node3D
## Empty, standalone Human Factory entry scene.
## Character assets and preview controls will be added in a later step.

signal back_requested


func _ready() -> void:
	_build_preview_environment()
	_build_preview_camera()


func _build_preview_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "HumanFactoryWorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#252A31")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#B8C1CC")
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	add_child(world_environment)

	var key_light := DirectionalLight3D.new()
	key_light.name = "HumanFactoryKeyLight"
	key_light.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	key_light.light_color = Color("#FFF1DF")
	key_light.light_energy = 1.0
	key_light.shadow_enabled = false
	add_child(key_light)


func _build_preview_camera() -> void:
	var camera := Camera3D.new()
	camera.name = "HumanFactoryPreviewCamera"
	camera.position = Vector3(0.0, 1.6, 4.0)
	camera.fov = 55.0
	camera.near = 0.05
	camera.far = 100.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
