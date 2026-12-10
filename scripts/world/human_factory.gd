extends Node3D
## Human Factory preview stage.
## The character display area is intentionally left empty until rigged assets are added.

signal back_requested

const STAGE_FLOOR_SIZE := Vector2(16.0, 16.0)


func _ready() -> void:
	_build_preview_environment()
	_build_stage_geometry()
	_build_preview_lighting()
	_build_preview_camera()


func _build_preview_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "HumanFactoryWorldEnvironment"

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#111820")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#AAB8C8")
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	add_child(world_environment)


func _build_stage_geometry() -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#303943")
	floor_material.roughness = 0.88

	var floor := MeshInstance3D.new()
	floor.name = "StudioFloor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = STAGE_FLOOR_SIZE
	floor.mesh = floor_mesh
	floor.material_override = floor_material
	floor.position.y = -0.025
	add_child(floor)

	var platform_material := StandardMaterial3D.new()
	platform_material.albedo_color = Color("#465463")
	platform_material.metallic = 0.32
	platform_material.roughness = 0.38

	var platform := MeshInstance3D.new()
	platform.name = "CharacterDisplayPlatform"
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 1.35
	platform_mesh.bottom_radius = 1.42
	platform_mesh.height = 0.18
	platform_mesh.radial_segments = 48
	platform.mesh = platform_mesh
	platform.material_override = platform_material
	platform.position.y = 0.09
	add_child(platform)

	var platform_top_material := StandardMaterial3D.new()
	platform_top_material.albedo_color = Color("#687887")
	platform_top_material.metallic = 0.18
	platform_top_material.roughness = 0.48

	var platform_top := MeshInstance3D.new()
	platform_top.name = "PlatformTop"
	var top_mesh := CylinderMesh.new()
	top_mesh.top_radius = 1.29
	top_mesh.bottom_radius = 1.29
	top_mesh.height = 0.025
	top_mesh.radial_segments = 48
	platform_top.mesh = top_mesh
	platform_top.material_override = platform_top_material
	platform_top.position.y = 0.1925
	add_child(platform_top)

	var backdrop_material := StandardMaterial3D.new()
	backdrop_material.albedo_color = Color("#202A35")
	backdrop_material.roughness = 0.82

	var backdrop := MeshInstance3D.new()
	backdrop.name = "StudioBackdrop"
	var backdrop_mesh := BoxMesh.new()
	backdrop_mesh.size = Vector3(9.0, 4.5, 0.18)
	backdrop.mesh = backdrop_mesh
	backdrop.material_override = backdrop_material
	backdrop.position = Vector3(0.0, 2.2, -3.8)
	add_child(backdrop)

	var left_fin := MeshInstance3D.new()
	left_fin.name = "LeftBackdropFin"
	var fin_mesh := BoxMesh.new()
	fin_mesh.size = Vector3(0.12, 4.5, 1.0)
	left_fin.mesh = fin_mesh
	left_fin.material_override = backdrop_material
	left_fin.position = Vector3(-4.5, 2.2, -3.3)
	add_child(left_fin)

	var right_fin := MeshInstance3D.new()
	right_fin.name = "RightBackdropFin"
	right_fin.mesh = fin_mesh
	right_fin.material_override = backdrop_material
	right_fin.position = Vector3(4.5, 2.2, -3.3)
	add_child(right_fin)


func _build_preview_lighting() -> void:
	var key_light := DirectionalLight3D.new()
	key_light.name = "StudioKeyLight"
	key_light.rotation_degrees = Vector3(-42.0, -25.0, 0.0)
	key_light.light_color = Color("#FFF0DC")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = false
	add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "StudioFillLight"
	fill_light.position = Vector3(-3.0, 3.0, 2.0)
	fill_light.light_color = Color("#B9D5FF")
	fill_light.light_energy = 1.1
	fill_light.omni_range = 9.0
	fill_light.shadow_enabled = false
	add_child(fill_light)

	var rim_light := OmniLight3D.new()
	rim_light.name = "StudioRimLight"
	rim_light.position = Vector3(2.5, 3.2, -2.5)
	rim_light.light_color = Color("#FFD7B0")
	rim_light.light_energy = 1.4
	rim_light.omni_range = 8.0
	rim_light.shadow_enabled = false
	add_child(rim_light)


func _build_preview_camera() -> void:
	var camera := Camera3D.new()
	camera.name = "HumanFactoryPreviewCamera"
	camera.position = Vector3(0.0, 3.0, 7.2)
	camera.fov = 48.0
	camera.near = 0.05
	camera.far = 100.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.05, -0.4), Vector3.UP)
	camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
