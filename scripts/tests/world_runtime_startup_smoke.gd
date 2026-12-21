extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"

var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World.tscn did not load.")
		return

	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn did not instantiate as Node3D.")
		return

	root.add_child(_world)
	await process_frame
	await process_frame

	var sky := _world.get_node_or_null("WorldSky") as WorldEnvironment
	if sky == null or sky.environment == null:
		_fail("World's authored WorldEnvironment is missing or unconfigured.")
		return
	if sky.environment.background_mode != Environment.BG_SKY or sky.environment.sky == null:
		_fail("World HDRI sky background is not configured.")
		return
	var panorama_material := sky.environment.sky.sky_material as PanoramaSkyMaterial
	if panorama_material == null or panorama_material.panorama == null:
		_fail("World sky is not using a loaded PanoramaSkyMaterial.")
		return
	if panorama_material.panorama.resource_path != "res://Textures/HDRI Environment/DayEnvironmentHDRI057_2K_HDR.exr":
		_fail("World sky is not using the committed AmbientCG Day Environment HDRI 095 2K EXR.")
		return
	if sky.environment.ambient_light_source != Environment.AMBIENT_SOURCE_SKY:
		_fail("World ambient lighting is not sourced from the HDRI sky.")
		return
	if sky.environment.sky.radiance_size != Sky.RADIANCE_SIZE_128 or sky.environment.sky.process_mode != Sky.PROCESS_MODE_INCREMENTAL:
		_fail("World HDRI radiance settings are not using the mobile-friendly incremental 128px configuration.")
		return
	if sky.environment.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
		_fail("World HDRI environment lost the existing filmic tonemapper.")
		return

	var camera := _world.get_node_or_null("PlayerCharacter/FirstPersonCameraPivot/PlayerCamera") as Camera3D
	if camera == null:
		_fail("World did not create the first-person PlayerCamera.")
		return
	if not camera.is_current() or root.get_camera_3d() != camera:
		_fail("World PlayerCamera did not become the active viewport camera.")
		return
	if camera.far <= camera.near or camera.fov <= 0.0:
		_fail("World camera projection settings are invalid.")
		return

	var controls := _world.get_node_or_null("WorldControlsLayer/WorldControls") as Control
	if controls == null or not controls.is_visible_in_tree():
		_fail("World mobile controls root is missing or invisible.")
		return
	for control_path in [
		"WorldControlsLayer/WorldControls/BackToLanding",
		"WorldControlsLayer/WorldControls/MovementJoystick",
		"WorldControlsLayer/WorldControls/JumpButton",
		"WorldControlsLayer/WorldControls/RunButton",
	]:
		var control := _world.get_node_or_null(control_path)
		if control == null or not control is Control or not (control as Control).is_visible_in_tree():
			_fail("World startup control is missing or invisible: " + control_path)
			return

	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	var ground := _world.get_node_or_null("WorldGround/GrassGround") as MeshInstance3D
	var material := ground.material_override as StandardMaterial3D if ground != null else null
	if body == null or ground == null or ground.mesh == null or material == null or material.albedo_texture == null:
		_fail("The single AmbientCG grass ground is not present and renderable.")
		return
	if material.albedo_texture.resource_path != "res://Textures/Grass/Grass002_1K-JPG_Color.jpg":
		_fail("World did not load the downloaded AmbientCG grass color map.")
		return
	if _world.get_node_or_null("GrassShrubField") != null or _world.get_node_or_null("RockyGround") != null:
		_fail("World still contains legacy shrubs or alternate ground scenes.")
		return

	print("WORLD_RUNTIME_STARTUP_SMOKE_TEST: PASS (World loaded; authored AmbientCG HDRI sky and ambient lighting active; first-person camera active; mobile controls visible; single AmbientCG grass ground renderable)")
	call_deferred("_cleanup_and_exit", 0)


func _fail(reason: String) -> void:
	push_error("WORLD_RUNTIME_STARTUP_SMOKE_TEST: FAIL - " + reason)
	call_deferred("_cleanup_and_exit", 1)


func _cleanup_and_exit(exit_code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	quit(exit_code)
