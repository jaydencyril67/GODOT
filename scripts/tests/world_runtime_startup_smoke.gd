extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const GRASS_COLOR := "res://Textures/Grass/Grass002_1K-JPG_Color.jpg"
const ASPHALT_COLOR := "res://Textures/Concrete/Asphalt023S_1K-JPG_Color.jpg"
const PLOT_COUNT := 30
const SIDE := 707.1067811865476
const COLUMNS := 6
const ROWS := 5
const ROAD_WIDTH := 24.0
const EDGE_MARGIN := 6.0
const PLOT_WIDTH := (SIDE - 2.0 * EDGE_MARGIN - (COLUMNS + 1) * ROAD_WIDTH) / COLUMNS
const PLOT_DEPTH := (SIDE - 2.0 * EDGE_MARGIN - (ROWS + 1) * ROAD_WIDTH) / ROWS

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
	if panorama_material.panorama.resource_path != "res://Textures/HDRI Environment/DaySkyHDRI069A_2K_HDR.exr":
		_fail("World sky is not using the uploaded DaySkyHDRI069A 2K EXR.")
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
	var collision := _world.get_node_or_null("WorldGround/FloorCollision") as CollisionShape3D
	if body == null or collision == null or body.get_child_count() != 1:
		_fail("World floor collision is missing or contains unexpected full-field ground geometry.")
		return
	var plots := _world.get_node_or_null("WorldPlots") as Node3D
	if plots == null or plots.get_child_count() != PLOT_COUNT:
		_fail("World did not load all 30 authored plot surfaces.")
		return
	var first_plot := plots.get_node_or_null("Plot_01") as Node3D
	if first_plot == null or not is_equal_approx(first_plot.scale.x, PLOT_WIDTH) or not is_equal_approx(first_plot.scale.z, PLOT_DEPTH):
		_fail("World plots do not have the enlarged 6 x 5 rectangular dimensions.")
		return
	var first_ground := plots.get_node_or_null("Plot_01/PlotGround") as MeshInstance3D
	var first_material := first_ground.material_override as StandardMaterial3D if first_ground != null else null
	if first_ground == null or first_ground.mesh == null or first_material == null or first_material.albedo_texture == null:
		_fail("The first authored grass plot is not renderable.")
		return
	if first_material.albedo_texture.resource_path != GRASS_COLOR:
		_fail("World plot surfaces are not using the existing AmbientCG grass color map.")
		return
	var asphalt := _world.get_node_or_null("World_Asphalt_Road_Network") as Node3D
	if asphalt == null:
		_fail("The authored Asphalt023S road scene is missing.")
		return
	var horizontal_roads := asphalt.get_node_or_null("HorizontalRoads") as MultiMeshInstance3D
	var vertical_roads := asphalt.get_node_or_null("VerticalRoads") as MultiMeshInstance3D
	if horizontal_roads == null or vertical_roads == null or horizontal_roads.multimesh == null or vertical_roads.multimesh == null:
		_fail("The authored asphalt road MultiMeshes are missing.")
		return
	if horizontal_roads.multimesh.instance_count != ROWS + 1 or vertical_roads.multimesh.instance_count != (COLUMNS + 1) * ROWS:
		_fail("The authored asphalt scene does not contain all 41 road segments.")
		return
	var horizontal_mesh := horizontal_roads.multimesh.mesh as PlaneMesh
	var vertical_mesh := vertical_roads.multimesh.mesh as PlaneMesh
	if horizontal_mesh == null or vertical_mesh == null or not is_equal_approx(horizontal_mesh.size.y, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.x, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.y, PLOT_DEPTH):
		_fail("The authored asphalt road surfaces are not twice as wide or aligned to the larger plots.")
		return
	var asphalt_material := horizontal_roads.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var vertical_material := vertical_roads.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	if asphalt_material == null or vertical_material == null or asphalt_material.albedo_texture == null or vertical_material.albedo_texture == null or asphalt_material.albedo_texture.resource_path != ASPHALT_COLOR or vertical_material.albedo_texture.resource_path != ASPHALT_COLOR:
		_fail("The authored Asphalt023S street surfaces are missing their color texture.")
		return
	if int(asphalt.get_meta("road_corridor_count", 0)) != 13 or int(asphalt.get_meta("road_intersection_count", 0)) != 42 or not is_equal_approx(float(asphalt.get_meta("road_width_metres", 0.0)), ROAD_WIDTH):
		_fail("The authored street grid does not contain its 13 corridors, 42 junctions and 24-metre roads.")
		return

	var player := _world.get_node_or_null("PlayerCharacter") as CharacterBody3D
	if player == null:
		_fail("The first-person player body is missing.")
		return
	var starting_position := player.global_position
	_world.set("move_axis", Vector2(0.0, 1.0))
	for frame_index in range(18):
		await physics_frame
	_world.set("move_axis", Vector2.ZERO)
	var horizontal_travel := Vector2(
		player.global_position.x - starting_position.x,
		player.global_position.z - starting_position.z
	).length()
	if horizontal_travel < 0.05:
		_fail("The first-person controller did not move along the World street corridor.")
		return
	if absf(player.global_position.x) > ROAD_WIDTH * 0.5 + 0.1:
		_fail("The player drifted outside the widened centre asphalt road during the movement smoke test.")
		return

	if _world.get_node_or_null("GrassShrubField") != null or _world.get_node_or_null("RockyGround") != null:
		_fail("World still contains legacy shrubs or alternate ground scenes.")
		return

	print("WORLD_RUNTIME_STARTUP_SMOKE_TEST: PASS (World loaded; authored HDRI and active first-person camera; mobile controls visible; 30 authored grass plots; 24-metre Asphalt023S road scene; player moved along a street corridor)")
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
