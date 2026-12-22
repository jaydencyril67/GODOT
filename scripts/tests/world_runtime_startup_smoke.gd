extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const GRASS_COLOR := "res://Textures/Grass/Grass002_1K-JPG_Color.jpg"
const ASPHALT_COLOR := "res://Textures/Asphalt/Asphalt026C_1K-JPG_Color.jpg"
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
	root.size = Vector2i(1280, 720)
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World.tscn did not load.")
		return

	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn did not instantiate as Node3D.")
		return

	root.add_child(_world)
	for frame_index in range(32):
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
	if panorama_material.panorama.resource_path != "res://Textures/HDRI Environment/DaySkyHDRI069B_2K_HDR.exr":
		_fail("World sky is not using the uploaded DaySkyHDRI069B 2K EXR.")
		return
	if sky.environment.ambient_light_source != Environment.AMBIENT_SOURCE_SKY:
		_fail("World ambient lighting is not sourced from the HDRI sky.")
		return
	if sky.environment.ambient_light_energy < 1.0:
		_fail("World daylight ambient fill is too weak for a clear daytime scene.")
		return
	if sky.environment.reflected_light_source != Environment.REFLECTION_SOURCE_DISABLED:
		_fail("World must not use real-time environment reflections.")
		return
	var sunlight := _world.get_node_or_null("Sunlight") as DirectionalLight3D
	if sunlight == null or sunlight.light_energy < 0.8 or sunlight.light_indirect_energy < 0.5 or sunlight.shadow_enabled:
		_fail("World must provide direct and indirect daytime sunlight while keeping real-time shadows disabled for mobile performance.")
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

	var phone_controller := _world.get_node_or_null("WorldPhone")
	var phone_button := _world.find_child("PhoneButton", true, false) as Button
	var phone_device := _world.find_child("PhoneDevice", true, false) as SubViewportContainer
	var phone_viewport := _world.find_child("CampusPhoneModelViewport", true, false) as SubViewport
	var phone_model := _world.find_child("CampusPhoneHandsetModel", true, false) as Node3D
	var phone_screen := _world.find_child("PhoneScreenUI", true, false) as Panel
	var phone_home := _world.find_child("PhoneHomeScreen", true, false) as Control
	var explore_icon := _world.find_child("ExploreAppIcon", true, false) as Button
	if phone_controller == null or phone_button == null or phone_device == null or phone_viewport == null or phone_model == null or phone_screen == null or phone_home == null or explore_icon == null:
		_fail("World did not load the moved Campus Phone component and its full handset UI.")
		return
	var debug_panel := _world.find_child("WorldRuntimeDebugPanel", true, false) as PanelContainer
	var debug_label := _world.find_child("WorldRuntimeDebugText", true, false) as Label
	if debug_panel == null or debug_label == null or not debug_panel.is_visible_in_tree():
		_fail("The World phone and fence runtime debug panel is missing or invisible.")
		return
	if not debug_label.text.contains("PHONE") or not debug_label.text.contains("FENCE") or not debug_label.text.contains("Batches: 4"):
		_fail("The World runtime debug panel is not reporting the live phone and four fence render batches: " + debug_label.text)
		return
	var copy_log_button := _world.find_child("WorldDebugCopyLogButton", true, false) as Button
	if copy_log_button == null or copy_log_button.text != "COPY LOG":
		_fail("The World runtime debug panel is missing its Copy Log button.")
		return
	var diagnostic_log := str(_world.call("_build_world_debug_log"))
	if not diagnostic_log.contains("[WORLD PHONE]") or not diagnostic_log.contains("[WORLD FENCE]") or not diagnostic_log.contains("Render batches: 4"):
		_fail("The copyable World diagnostic log is missing the phone or fence details: " + diagnostic_log)
		return

	var mesh_diagnostics := _world.call("_collect_fence_mesh_resource_diagnostics") as PackedStringArray
	if mesh_diagnostics.size() < 4:
		_fail("The four authored fence mesh resources were not individually inspected.")
		return
	for expected_mesh in [
		"fence_post_bevelled.obj",
		"fence_rail_bevelled.obj",
		"fence_picket_bevelled.obj",
		"fence_decorative_board.obj"
	]:
		var mesh_report := ""
		for mesh_line in mesh_diagnostics:
			if mesh_line.contains(expected_mesh):
				mesh_report = mesh_line
				break
		if mesh_report.is_empty():
			_fail("Fence mesh diagnostics omitted resource: " + expected_mesh)
			return
	for resource_path in [
		"res://assets/world/fence/fence_post_bevelled.obj",
		"res://assets/world/fence/fence_rail_bevelled.obj",
		"res://assets/world/fence/fence_picket_bevelled.obj",
		"res://assets/world/fence/fence_decorative_board.obj"
	]:
		var mesh_resource := ResourceLoader.load(resource_path, "ArrayMesh", ResourceLoader.CACHE_MODE_REUSE) as ArrayMesh
		if mesh_resource == null or mesh_resource.get_surface_count() == 0:
			_fail("An authored fence mesh failed to load or has no surfaces: " + resource_path)
			return
		var vertex_total := 0
		for surface_index in range(mesh_resource.get_surface_count()):
			vertex_total += mesh_resource.surface_get_array_len(surface_index)
		if vertex_total == 0:
			_fail("An authored fence mesh has no vertices: " + resource_path)
			return

	for required_diagnostic in [
		"[ACTIVE SCENE]",
		"[WORLD RESOURCE ON DISK]",
		"PackedScene serialized node count:",
		"serialized node=WorldPhone",
		"serialized node=WorldPlotFenceGeometry",
		"[FENCE MESH RESOURCE VALIDATION]",
		"fence_post_bevelled.obj",
		"fence_rail_bevelled.obj",
		"fence_picket_bevelled.obj",
		"fence_decorative_board.obj",
		"Surface count:",
		"Total vertices:",
		"[ACTIVE TREE SEARCH]",
		"Direct child lookup: FOUND",
		"Recursive lookup: FOUND"
	]:
		if not diagnostic_log.contains(required_diagnostic):
			_fail("The expanded World diagnostic log is missing required scene-trace detail '%s': %s" % [required_diagnostic, diagnostic_log])
			return
	if phone_device.visible or phone_screen.visible or not bool(phone_device.get_meta("screen_powered", false)) or not phone_home.visible or phone_screen.get_meta("active_app") != "home":
		_fail("The moved World phone must start closed with its powered home screen ready.")
		return
	var viewport_ratio := float(phone_viewport.size.x) / maxf(float(phone_viewport.size.y), 1.0)
	if int(phone_screen.get_meta("home_app_count", 0)) != 10 or viewport_ratio < 0.49 or viewport_ratio > 0.51:
		_fail("The moved World phone lost its ten apps or portrait handset viewport.")
		return
	var world_plot_buttons := _world.find_children("ExploreSectionButton_*", "Button", true, false)
	if world_plot_buttons.size() != 30:
		_fail("The World phone Explore app must list all thirty authored World plots.")
		return
	var phone_run_button := _world.find_child("RunButton", true, false) as Button
	var phone_jump_button := _world.find_child("JumpButton", true, false) as Button
	if phone_run_button == null or phone_jump_button == null:
		_fail("World movement buttons are missing after phone setup.")
		return
	var phone_rect := phone_device.get_global_rect()
	var run_rect := phone_run_button.get_global_rect()
	var jump_rect := phone_jump_button.get_global_rect()
	var duplicate_worksite_button := _world.find_child("OpenConstructionWorksite", true, false)
	if phone_rect.intersects(run_rect) or phone_rect.intersects(jump_rect) or jump_rect.intersects(run_rect):
		_fail("World movement controls overlap: viewport=%s phone=%s run=%s jump=%s" % [str(root.size), str(phone_rect), str(run_rect), str(jump_rect)])
		return
	if duplicate_worksite_button != null:
		_fail("World must not show a duplicate top-level Construction Worksite button; access is through the phone.")
		return
	var project_icon := _world.find_child("ProjectAppIcon", true, false) as Button
	if project_icon == null or not phone_controller.has_signal("project_launch_requested"):
		_fail("The World phone Project app or its Create-page navigation signal is missing.")
		return
	var project_requested := [false]
	phone_controller.project_launch_requested.connect(func() -> void:
		project_requested[0] = true
	)
	project_icon.pressed.emit()
	if not project_requested[0]:
		_fail("The phone Project app must request the parent Create page.")
		return
	phone_button.emit_signal("pressed")
	if not phone_device.visible or not phone_screen.visible:
		_fail("World phone launcher did not open the handset display.")
		return
	phone_button.emit_signal("pressed")
	if phone_device.visible or phone_screen.visible:
		_fail("World phone launcher did not close the handset display.")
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
		_fail("The authored Asphalt026C road scene is missing.")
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
		_fail("The authored Asphalt026C street surfaces are missing their color texture.")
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

	print("WORLD_RUNTIME_STARTUP_SMOKE_TEST: PASS (World loaded; authored HDRI and active first-person camera; mobile controls visible; 30 authored grass plots; 24-metre Asphalt026C road scene; player moved along a street corridor)")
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
