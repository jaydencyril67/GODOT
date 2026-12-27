extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const WORLD_SKY_RESOURCE := "res://Textures/HDRI Environment/DaySkyHDRI055B_2K.tres"
const WORLD_SKY_PANORAMA := "res://Textures/HDRI Environment/DaySkyHDRI055B_2K_TONEMAPPED.jpg"
const GRASS_COLOR := "res://Textures/Grass/grass_dec_27_basecolor.jpg"
const ASPHALT_COLOR := "res://Textures/Asphalt/Color.jpg"
const CONCRETE_COLOR := "res://Textures/Concrete/Albedo.jpg"
const CONCRETE_NORMAL := "res://Textures/Concrete/Normal.jpg"
const CONCRETE_ROUGHNESS := "res://Textures/Concrete/Roughness.jpg"
const CONCRETE_AO := "res://Textures/Concrete/AO.jpg"
const GLASS_MATERIAL := "res://scenes/world/world_glass_fence_material.tres"
const GLASS_ALBEDO := "res://Textures/Glass/1Albedo.jpg"
const GLASS_NORMAL := "res://Textures/Glass/1Normal.jpg"
const GLASS_ROUGHNESS := "res://Textures/Glass/1Roughness.jpg"
const GLASS_AO := "res://Textures/Glass/1Ao.jpg"
const INTERLOCK_COLOR := "res://Textures/Interlock/Albedo.jpg"
const INTERLOCK_NORMAL := "res://Textures/Interlock/Normal.jpg"
const INTERLOCK_ROUGHNESS := "res://Textures/Interlock/Roughness.jpg"
const INTERLOCK_AO := "res://Textures/Interlock/Ao.jpg"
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
	var loading_packed := load("res://scenes/world_loading_screen.tscn") as PackedScene
	var loading_screen := loading_packed.instantiate() as CanvasLayer if loading_packed != null else null
	if loading_screen == null:
		_fail("The authored World loading screen did not load.")
		return
	root.add_child(loading_screen)
	loading_screen.call("set_progress", 67.0, "Loading World resources...")
	var progress_bar := loading_screen.get_node_or_null("Center/LoadingPanel/Content/ProgressBar") as ProgressBar
	var status_label := loading_screen.get_node_or_null("Center/LoadingPanel/Content/StatusLabel") as Label
	var percent_label := loading_screen.get_node_or_null("Center/LoadingPanel/Content/PercentLabel") as Label
	if loading_screen.layer != 120 or progress_bar == null or not is_equal_approx(progress_bar.value, 67.0) or status_label == null or status_label.text != "Loading World resources..." or percent_label == null or percent_label.text != "67%":
		_fail("The World loading screen must display its live status and percentage.")
		return
	loading_screen.queue_free()
	await process_frame
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World.tscn did not load.")
		return

	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn did not instantiate as Node3D.")
		return

	root.add_child(_world)
	var initialization_frames := 0
	while str(_world.get_meta("world_initialization_state", "")) == "loading" and initialization_frames < 300:
		await process_frame
		initialization_frames += 1
	if str(_world.get_meta("world_initialization_state", "")) != "complete":
		_fail("World staged initialization did not reach its explicit completed state.")
		return
	if not is_equal_approx(float(_world.get_meta("world_loading_progress", 0.0)), 1.0):
		_fail("World staged initialization must report 100 percent when complete.")
		return

	var sky := _world.get_node_or_null("WorldSky") as WorldEnvironment
	if sky == null or sky.environment == null:
		_fail("World's authored WorldEnvironment is missing or unconfigured.")
		return
	if sky.environment.background_mode != Environment.BG_SKY or sky.environment.sky == null:
		_fail("World HDRI sky background is not configured.")
		return
	var sky_material := sky.environment.sky.sky_material as PanoramaSkyMaterial
	if sky_material == null:
		_fail("World sky must use Godot's native PanoramaSkyMaterial without a brightness-lifting shader.")
		return
	var panorama_texture := sky_material.panorama
	if panorama_texture == null:
		_fail("World panorama material is missing its uploaded HDRI texture.")
		return
	if sky.environment.sky.resource_path != WORLD_SKY_RESOURCE:
		_fail("World sky is not using the uploaded DaySkyHDRI055B Sky resource.")
		return
	if panorama_texture.resource_path != WORLD_SKY_PANORAMA:
		_fail("World panorama must use the authored tone-mapped 2K daylight image for the Compatibility renderer.")
		return
	if not is_equal_approx(sky_material.energy_multiplier, 1.0):
		_fail("World LDR panorama must be displayed at its authored neutral brightness.")
		return
	var panorama_image := panorama_texture.get_image()
	if panorama_image == null or panorama_image.is_empty():
		_fail("World tone-mapped daylight panorama could not be read for visual validation.")
		return
	var panorama_width := panorama_image.get_width()
	var panorama_height := panorama_image.get_height()
	var panorama_aspect := float(panorama_width) / maxf(float(panorama_height), 1.0)
	if panorama_width < 1024 or panorama_height < 512 or absf(panorama_aspect - 2.0) > 0.02:
		_fail("World daylight panorama must retain its 2:1 2K equirectangular image dimensions.")
		return
	var upper_sky_luminance_total := 0.0
	var upper_sky_sample_count := 0
	var sample_step_x := maxi(1, int(panorama_width / 64.0))
	var sample_step_y := maxi(1, int(panorama_height / 24.0))
	for sample_y in range(int(panorama_height * 0.08), int(panorama_height * 0.30), sample_step_y):
		for sample_x in range(0, panorama_width, sample_step_x):
			upper_sky_luminance_total += panorama_image.get_pixel(sample_x, sample_y).srgb_to_linear().get_luminance()
			upper_sky_sample_count += 1
	var upper_sky_mean_luminance := upper_sky_luminance_total / maxf(float(upper_sky_sample_count), 1.0)
	if upper_sky_sample_count == 0 or upper_sky_mean_luminance < 0.035:
		_fail("World daylight panorama upper-sky pixels are too dark; refusing a configuration-only sky pass.")
		return
	if sky.environment.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
		_fail("World ambient fill must be independent of the HDRI radiance.")
		return
	if sky.environment.ambient_light_sky_contribution > 0.01 or sky.environment.ambient_light_energy < 0.9 or sky.environment.ambient_light_energy > 1.1:
		_fail("World must use a controlled neutral ambient fill without sampling the HDRI for scene illumination.")
		return
	var ambient_fill := sky.environment.ambient_light_color
	if ambient_fill.r < 0.84 or ambient_fill.g < 0.88 or ambient_fill.b < 0.94:
		_fail("World soft neutral daylight fill must keep shaded grass and plot details readable.")
		return
	if not is_equal_approx(sky.environment.background_energy_multiplier, 1.0):
		_fail("World LDR sky background must use neutral brightness without a global multiplier that clips the sun and clouds.")
		return
	if sky.environment.reflected_light_source != Environment.REFLECTION_SOURCE_DISABLED:
		_fail("World must not use real-time environment reflections.")
		return
	var sunlight := _world.get_node_or_null("Sunlight") as DirectionalLight3D
	if sunlight == null or sunlight.light_energy < 0.7 or sunlight.light_energy > 0.78 or sunlight.light_indirect_energy < 0.75 or sunlight.light_indirect_energy > 0.85 or sunlight.light_specular < 0.3 or sunlight.light_specular > 0.4 or sunlight.shadow_enabled:
		_fail("World sunlight must keep moderate diffuse energy, restrained specular highlights and mobile-friendly disabled shadows.")
		return
	if sky.environment.sky.radiance_size != Sky.RADIANCE_SIZE_128 or sky.environment.sky.process_mode != Sky.PROCESS_MODE_INCREMENTAL:
		_fail("World HDRI radiance settings are not using the mobile-friendly incremental 128px configuration.")
		return
	if sky.environment.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
		_fail("World HDRI environment lost the existing filmic tonemapper.")
		return
	if sky.environment.tonemap_exposure < 0.95 or sky.environment.tonemap_exposure > 1.05:
		_fail("World daylight exposure must remain close to neutral to preserve sky and ground detail.")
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
	if camera.environment != null:
		_fail("World PlayerCamera must not override the authored WorldEnvironment with a second Environment.")
		return

	# Capture the real Compatibility-rendered sky in three headings when a
	# display-backed renderer is available. Headless CI still validates the
	# actual source image pixels above.
	if DisplayServer.get_name() != "headless":
		var original_camera_rotation := camera.rotation
		var minimum_rendered_sky_luminance := INF
		for yaw_offset in [0.0, PI * 0.5, PI]:
			camera.rotation = Vector3(deg_to_rad(-28.0), original_camera_rotation.y + yaw_offset, original_camera_rotation.z)
			await process_frame
			await RenderingServer.frame_post_draw
			var rendered_image := root.get_texture().get_image()
			if rendered_image == null or rendered_image.is_empty():
				camera.rotation = original_camera_rotation
				_fail("World Compatibility viewport did not provide a rendered sky image for visual validation.")
				return
			var rendered_luminance := _sample_rendered_sky_luminance(rendered_image)
			minimum_rendered_sky_luminance = minf(minimum_rendered_sky_luminance, rendered_luminance)
		camera.rotation = original_camera_rotation
		if minimum_rendered_sky_luminance < 0.025:
			_fail("Rendered World sky is too dark across one or more viewing directions (minimum mean luminance %.3f)." % minimum_rendered_sky_luminance)
			return

	var controls := _world.get_node_or_null("WorldControlsLayer/WorldControls") as Control
	if controls == null or not controls.is_visible_in_tree():
		_fail("World mobile controls root is missing or invisible.")
		return
	var controls_layer := _world.get_node_or_null("WorldControlsLayer") as CanvasLayer
	if controls_layer == null or not _world.has_method("set_world_controls_visible"):
		_fail("World controls must be hosted by a controllable CanvasLayer.")
		return
	_world.call("set_world_controls_visible", false)
	if controls_layer.visible or controls.is_visible_in_tree():
		_fail("World CanvasLayer controls must be hidden while Product Studio is active.")
		return
	_world.call("set_world_controls_visible", true)
	if not controls_layer.visible or not controls.is_visible_in_tree():
		_fail("World CanvasLayer controls must be restored when returning to World.")
		return
	for control_path in [
		"WorldControlsLayer/WorldControls/BackToLanding",
		"WorldControlsLayer/WorldControls/MovementJoystick",
		"WorldControlsLayer/WorldControls/BendButton",
		"WorldControlsLayer/WorldControls/RunButton",
		"WorldControlsLayer/WorldControls/JumpButton",
	]:
		var control := _world.get_node_or_null(control_path)
		if control == null or not control is Control or not (control as Control).is_visible_in_tree():
			_fail("World startup control is missing or invisible: " + control_path)
			return

	var phone_controller := _world.get_node_or_null("WorldPhone")
	var phone_button := _world.find_child("PhoneButton", true, false) as Button
	var phone_device := _world.find_child("PhoneDevice", true, false) as SubViewportContainer
	var phone_viewport := _world.find_child("WorldPhoneModelViewport", true, false) as SubViewport
	var phone_model := _world.find_child("WorldPhoneHandsetModel", true, false) as Node3D
	var phone_screen := _world.find_child("PhoneScreenUI", true, false) as Panel
	var phone_home := _world.find_child("PhoneHomeScreen", true, false) as Control
	var explore_icon := _world.find_child("ExploreAppIcon", true, false) as Button
	if phone_controller == null or phone_button == null or phone_device == null or phone_viewport == null or phone_model == null or phone_screen == null or phone_home == null or explore_icon == null:
		_fail("World did not load the World Phone component and its full handset UI.")
		return
	for button_name in [
		"BackToLanding",
		"BendButton",
		"RunButton",
		"JumpButton",
		"PhoneActionButton1",
		"PhoneActionButton2",
		"PhoneButton",
		"PhoneActionButton4",
		"ExploreAppIcon",
		"ExploreBackToHomeButton",
	]:
		var glass_button := _world.find_child(button_name, true, false) as Button
		if glass_button == null or glass_button.get_meta("button_visual_design", "") != "plot_worksite_glass_round":
			_fail("World button is missing the shared Plot Worksite circular glass design: " + button_name)
			return
	var explore_row_button := _world.find_child("ExploreSectionButton_01", true, false) as Button
	if explore_row_button == null or explore_row_button.get_meta("button_visual_design", "") != "plot_worksite_glass_panel":
		_fail("World phone list buttons must use the matching Plot Worksite glass panel treatment.")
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
	var phone_bend_button := _world.find_child("BendButton", true, false) as Button
	var phone_run_button := _world.find_child("RunButton", true, false) as Button
	var phone_jump_button := _world.find_child("JumpButton", true, false) as Button
	if phone_bend_button == null or phone_run_button == null or phone_jump_button == null:
		_fail("World Bend, Run and Jump movement buttons are missing after phone setup.")
		return
	var phone_rect := phone_device.get_global_rect()
	var bend_rect := phone_bend_button.get_global_rect()
	var run_rect := phone_run_button.get_global_rect()
	var jump_rect := phone_jump_button.get_global_rect()
	if bend_rect.size != Vector2(64.0, 64.0) or run_rect.size != bend_rect.size or jump_rect.size != bend_rect.size:
		_fail("World Bend, Run and Jump controls must share 64x64 circular hit areas.")
		return
	var joystick_control := _world.find_child("MovementJoystick", true, false) as Control
	if joystick_control == null or joystick_control.get_meta("joystick_visual_design", "") != "world_glossy_glass_button":
		_fail("World movement joystick must use the same glossy glass visual style as the circular action buttons.")
		return
	var joystick_center := joystick_control.get_global_rect().get_center()
	for action_rect in [bend_rect, run_rect, jump_rect]:
		if absf(action_rect.get_center().distance_to(joystick_center) - 152.0) > 2.0:
			_fail("World movement buttons must keep 24 px of clearance while following the joystick arc.")
			return
	var bend_angle := rad_to_deg((bend_rect.get_center() - joystick_center).angle())
	var run_angle := rad_to_deg((run_rect.get_center() - joystick_center).angle())
	var jump_angle := rad_to_deg((jump_rect.get_center() - joystick_center).angle())
	if absf(bend_angle + 42.0) > 1.0 or absf(run_angle) > 1.0 or absf(jump_angle - 42.0) > 1.0:
		_fail("World Bend, Run and Jump buttons must keep their tighter curved vertical order.")
		return
	var adjacent_vertical_gap := absf(run_rect.get_center().y - bend_rect.get_center().y) - bend_rect.size.y
	if adjacent_vertical_gap <= 0.0 or adjacent_vertical_gap >= 40.0:
		_fail("World curved action buttons must have a slightly tighter, positive vertical gap.")
		return
	if bend_rect.intersects(run_rect) or bend_rect.intersects(jump_rect) or run_rect.intersects(jump_rect):
		_fail("World curved movement buttons must not overlap one another.")
		return
	if phone_rect.intersects(bend_rect) or phone_rect.intersects(run_rect) or phone_rect.intersects(jump_rect):
		_fail("World movement controls must remain clear of the phone viewport.")
		return
	var bend_collision := _world.get_node_or_null("PlayerCharacter/Humanoid_Collision") as CollisionShape3D
	var bend_capsule := bend_collision.shape as CapsuleShape3D if bend_collision != null else null
	var bend_camera_pivot := _world.get_node_or_null("PlayerCharacter/FirstPersonCameraPivot") as Node3D
	if bend_capsule == null or bend_camera_pivot == null:
		_fail("World character bend collision or camera references are missing.")
		return
	_world.call("set_running", true)
	_world.call("set_bending", true)
	if not bool(_world.get("bending")) or not phone_bend_button.button_pressed or bend_capsule.height >= 1.84 or bend_camera_pivot.position.y >= 1.62 or bool(_world.get("sprinting")) or phone_run_button.button_pressed:
		_fail("Bend must lower the character capsule and camera and disable sprinting.")
		return
	_world.call("set_bending", false)
	if bool(_world.get("bending")) or phone_bend_button.button_pressed or not is_equal_approx(bend_capsule.height, 1.84) or not is_equal_approx(bend_camera_pivot.position.y, 1.62):
		_fail("Releasing Bend must restore the character's standing capsule and camera height.")
		return
	var duplicate_worksite_button := _world.find_child("OpenConstructionWorksite", true, false)
	if duplicate_worksite_button != null:
		_fail("World must not show a duplicate top-level Construction Worksite button; access is through the phone.")
		return
	var project_icon := _world.find_child("ProjectAppIcon", true, false) as Button
	if project_icon == null or not phone_controller.has_signal("project_launch_requested"):
		_fail("The World phone Project app or its Create-page navigation signal is missing.")
		return
	var project_requested := [false]
	if not _world.has_signal("project_launch_requested"):
		_fail("World must expose the Project navigation signal to the main game controller.")
		return
	_world.project_launch_requested.connect(func() -> void:
		project_requested[0] = true
	)
	phone_button.emit_signal("pressed")
	if not phone_device.visible or not phone_screen.visible:
		_fail("World phone did not open before the Project navigation check.")
		return
	project_icon.pressed.emit()
	if not project_requested[0]:
		_fail("The World phone Project app must forward its launch request to the World host.")
		return
	if phone_device.visible or phone_screen.visible:
		_fail("Selecting Project must close the handset after forwarding its navigation request.")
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
	if not is_equal_approx(float(player.get_meta("walk_speed_max_metres_per_second", 0.0)), 5.5):
		_fail("World walking speed must match the previous running speed of 5.5 m/s.")
		return
	if not is_equal_approx(float(player.get_meta("run_speed_max_metres_per_second", 0.0)), 11.0):
		_fail("World running speed must be twice the previous running speed: 11.0 m/s.")
		return
	var starting_plot := _world.get_node_or_null("WorldPlots/Plot_15") as Node3D
	if starting_plot == null:
		_fail("The authored starting plot is missing.")
		return
	var starting_position := player.global_position
	if absf(starting_position.x - starting_plot.global_position.x) > PLOT_WIDTH * 0.5 or absf(starting_position.z - starting_plot.global_position.z) > PLOT_DEPTH * 0.5:
		_fail("The player must spawn inside Plot_15 instead of on the central street.")
		return
	_world.set("move_axis", Vector2(0.0, 1.0))
	for frame_index in range(18):
		await physics_frame
	_world.set("move_axis", Vector2.ZERO)
	var horizontal_travel := Vector2(
		player.global_position.x - starting_position.x,
		player.global_position.z - starting_position.z
	).length()
	if horizontal_travel < 0.05:
		_fail("The first-person controller did not move inside the starting plot.")
		return
	if absf(player.global_position.x - starting_plot.global_position.x) > PLOT_WIDTH * 0.5 or absf(player.global_position.z - starting_plot.global_position.z) > PLOT_DEPTH * 0.5:
		_fail("The player left the starting plot during the movement smoke test.")
		return

	var floor_controls := _world.get_node_or_null("WorldFloorChangeControls") as CanvasLayer
	var floor_panel := _world.get_node_or_null("WorldFloorChangeControls/FloorChangePanel") as PanelContainer
	var floor_label := _world.get_node_or_null("WorldFloorChangeControls/FloorChangePanel/FloorChangeContent/FloorSelectionLabel") as Label
	var change_floor_button := _world.get_node_or_null("WorldFloorChangeControls/FloorChangePanel/FloorChangeContent/ChangeFloorButton") as Button
	if floor_controls == null or floor_panel == null or floor_label == null or change_floor_button == null or floor_panel.visible:
		_fail("The authored World floor-change panel must exist and start hidden.")
		return
	if change_floor_button.get_meta("button_visual_design", "") != "plot_worksite_glass_panel":
		_fail("The World Change button must use the same rounded glass-panel design as Worksite Select.")
		return
	var change_floor_script := change_floor_button.get_script() as Script
	if change_floor_script == null or change_floor_script.resource_path != "res://scripts/plot_worksite_glass_panel_button.gd":
		_fail("The World Change button must use the shared glossy glass-panel drawing script.")
		return
	if not bool(_world.call("set_floor_change_mode", "concrete_ground")) or not floor_controls.visible or not floor_panel.visible or floor_label.text != "CONCRETE":
		_fail("Selecting Concrete must reveal the authored World floor-change control.")
		return
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	_world.call("_update_floor_change_button_state")
	if not change_floor_button.disabled:
		_fail("The World floor-change button must be disabled while the player is on a road.")
		return

	var plot_one := _world.get_node_or_null("WorldPlots/Plot_01") as Node3D
	var plot_two := _world.get_node_or_null("WorldPlots/Plot_02") as Node3D
	var plot_three := _world.get_node_or_null("WorldPlots/Plot_03") as Node3D
	var plot_one_ground := plot_one.get_node_or_null("PlotGround") as MeshInstance3D if plot_one != null else null
	var plot_two_ground := plot_two.get_node_or_null("PlotGround") as MeshInstance3D if plot_two != null else null
	var plot_three_ground := plot_three.get_node_or_null("PlotGround") as MeshInstance3D if plot_three != null else null
	if plot_one_ground == null or plot_two_ground == null or plot_three_ground == null:
		_fail("World plot floor nodes are missing from the authored plot scenes.")
		return
	player.global_position = plot_one.global_position
	_world.call("_update_floor_change_button_state")
	if change_floor_button.disabled:
		_fail("The Change button must enable while the player is inside a plot.")
		return
	change_floor_button.pressed.emit()
	var concrete_material := plot_one_ground.material_override as StandardMaterial3D
	if concrete_material == null or concrete_material.albedo_texture == null or concrete_material.albedo_texture.resource_path != CONCRETE_COLOR:
		_fail("Changing Plot_01 to Concrete must use the uploaded concrete color texture.")
		return
	if not concrete_material.normal_enabled or concrete_material.normal_texture == null or concrete_material.normal_texture.resource_path != CONCRETE_NORMAL or concrete_material.roughness_texture == null or concrete_material.roughness_texture.resource_path != CONCRETE_ROUGHNESS or not concrete_material.ao_enabled or concrete_material.ao_texture == null or concrete_material.ao_texture.resource_path != CONCRETE_AO:
		_fail("Concrete floor changes must apply the uploaded normal, roughness and ambient-occlusion maps too.")
		return
	if str(plot_one_ground.get_meta("ground_type", "")) != "concrete_ground" or str(plot_two_ground.get_meta("ground_type", "natural_grass")) != "natural_grass":
		_fail("A Concrete floor change must affect only the plot the player is standing inside.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_floor_ground_id")).is_empty() or bool(_world.get_meta("floor_change_mode_armed", true)):
		_fail("After one successful plot change, the Change control must disappear and the selected finish must be consumed.")
		return
	if not bool(_world.call("transport_to_world_plot", 1)):
		_fail("World must still allow travel to another plot after the one-time floor change.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or str(plot_two_ground.get_meta("ground_type", "natural_grass")) != "natural_grass":
		_fail("A second plot must remain unchanged until a new finish is selected in Plot Worksite.")
		return

	if not bool(_world.call("set_floor_change_mode", "interlock_tiles")) or floor_label.text != "INTERLOCK" or not floor_controls.visible or not floor_panel.visible:
		_fail("Selecting Interlock must update the active World floor finish.")
		return
	if not bool(_world.call("transport_to_world_plot", 1)):
		_fail("World must allow movement to a second authored plot for independent floor changes.")
		return
	if change_floor_button.disabled:
		_fail("The Change button must remain enabled after entering another plot.")
		return
	change_floor_button.pressed.emit()
	var interlock_material := plot_two_ground.material_override as StandardMaterial3D
	if interlock_material == null or interlock_material.albedo_texture == null or interlock_material.albedo_texture.resource_path != INTERLOCK_COLOR:
		_fail("Changing Plot_02 to Interlock must use the uploaded interlock color texture.")
		return
	if not interlock_material.normal_enabled or interlock_material.normal_texture == null or interlock_material.normal_texture.resource_path != INTERLOCK_NORMAL or interlock_material.roughness_texture == null or interlock_material.roughness_texture.resource_path != INTERLOCK_ROUGHNESS or not interlock_material.ao_enabled or interlock_material.ao_texture == null or interlock_material.ao_texture.resource_path != INTERLOCK_AO:
		_fail("Interlock floor changes must apply the uploaded normal, roughness and ambient-occlusion maps too.")
		return
	if str(plot_one_ground.get_meta("ground_type", "")) != "concrete_ground" or str(plot_two_ground.get_meta("ground_type", "")) != "interlock_tiles" or str(plot_three_ground.get_meta("ground_type", "natural_grass")) != "natural_grass":
		_fail("Interlock must change only Plot_02 while preserving the finish on the first and third plots.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_floor_ground_id")).is_empty():
		_fail("The second successful change must also consume its selection and hide the Change control.")
		return

	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	_world.call("_update_floor_change_button_state")
	if not change_floor_button.disabled:
		_fail("The Change button must become disabled again after leaving the plots.")
		return

	# Fence selection reuses the one-plot Change control, preserves the gate
	# passages, and switches both rendering and collision for only the entered plot.
	if not bool(_world.call("transport_to_world_plot", 1)):
		_fail("World must enter Plot_02 before testing its Brick fence selection.")
		return
	var world_fences := _world.get_node_or_null("WorldPlotFences") as Node3D
	var plot_two_fence := world_fences.get_node_or_null("PlotFence_02") as Node3D if world_fences != null else null
	var plot_two_brick_fence := plot_two_fence.get_node_or_null("BrickFence") as Node3D if plot_two_fence != null else null
	var plot_two_metal_fence := plot_two_fence.get_node_or_null("MetalFence") as Node3D if plot_two_fence != null else null
	var plot_two_glass_fence := plot_two_fence.get_node_or_null("GlassFence") as Node3D if plot_two_fence != null else null
	var plot_two_wood_physics := plot_two_fence.get_node_or_null("FencePhysics") as StaticBody3D if plot_two_fence != null else null
	var plot_two_brick_physics: StaticBody3D
	var plot_two_metal_physics: StaticBody3D
	var plot_two_glass_physics: StaticBody3D
	if plot_two_fence == null or plot_two_wood_physics == null or plot_two_brick_fence != null or plot_two_metal_fence != null or plot_two_glass_fence != null:
		_fail("Plot_02 must start with its default Wood fence only; alternate fences must not be eagerly loaded.")
		return
	if not bool(_world.call("set_fence_change_mode", "brick_fence")) or not floor_controls.visible or not floor_panel.visible or floor_label.text != "BRICK FENCE":
		_fail("Selecting Bricks must reveal the shared World Change control with the Brick Fence label.")
		return
	if change_floor_button.disabled:
		_fail("The Brick fence Change button must enable while the player is inside Plot_02.")
		return
	change_floor_button.pressed.emit()
	if not await _wait_for_world_meta("last_fence_changed_type", "brick_fence"):
		_fail("Threaded Brick fence loading did not finish for Plot_02.")
		return
	plot_two_brick_fence = plot_two_fence.get_node_or_null("BrickFence") as Node3D
	plot_two_brick_physics = plot_two_brick_fence.get_node_or_null("FencePhysics") as StaticBody3D if plot_two_brick_fence != null else null
	if plot_two_brick_fence == null or plot_two_brick_physics == null:
		_fail("The Brick fence was not created on demand for the selected plot.")
		return
	var brick_visuals := plot_two_brick_fence.find_children("*", "GeometryInstance3D", true, false)
	var plot_two_north_gate := plot_two_fence.get_node_or_null("NorthWoodGate") as Node3D
	var plot_two_south_gate := plot_two_fence.get_node_or_null("SouthWoodGate") as Node3D
	var original_wood_visuals_hidden := true
	# The wooden gate leaves remain the plot's default gate even when its
	# perimeter fence finish changes. Exclude those intentional gate visuals
	# when checking that the wooden perimeter itself is disabled.
	for visual_value in plot_two_fence.find_children("*", "GeometryInstance3D", true, false):
		var visual := visual_value as GeometryInstance3D
		if visual == null:
			continue
		if plot_two_brick_fence.is_ancestor_of(visual) or (is_instance_valid(plot_two_metal_fence) and plot_two_metal_fence.is_ancestor_of(visual)) or (is_instance_valid(plot_two_glass_fence) and plot_two_glass_fence.is_ancestor_of(visual)):
			continue
		if is_instance_valid(plot_two_north_gate) and plot_two_north_gate.is_ancestor_of(visual):
			continue
		if is_instance_valid(plot_two_south_gate) and plot_two_south_gate.is_ancestor_of(visual):
			continue
		if visual.visible:
			original_wood_visuals_hidden = false
	for visual_value in brick_visuals:
		var visual := visual_value as GeometryInstance3D
		if visual == null or not visual.visible:
			_fail("The selected Brick fence geometry must become visible on Plot_02.")
			return
	if not plot_two_brick_fence.visible or not original_wood_visuals_hidden or plot_two_wood_physics.collision_layer != 0 or plot_two_brick_physics.collision_layer != 1 or str(plot_two_fence.get_meta("active_fence_type", "")) != "brick_fence":
		_fail("Changing Plot_02 to Bricks must show masonry, disable Wood and enable Brick collision.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_fence_type_id")).is_empty():
		_fail("A successful Brick fence change must consume the selection and hide the Change control.")
		return

	# Switch Plot_02 from Brick to Metal. Only Metal visual/collision should remain active.
	if not bool(_world.call("set_fence_change_mode", "metal_fence")) or floor_label.text != "METAL FENCE" or change_floor_button.disabled:
		_fail("Selecting Metal must arm the existing one-plot Change workflow.")
		return
	change_floor_button.pressed.emit()
	if not await _wait_for_world_meta("last_fence_changed_type", "metal_fence"):
		_fail("Threaded Metal fence loading did not finish for Plot_02.")
		return
	plot_two_metal_fence = plot_two_fence.get_node_or_null("MetalFence") as Node3D
	plot_two_metal_physics = plot_two_metal_fence.get_node_or_null("FencePhysics") as StaticBody3D if plot_two_metal_fence != null else null
	if plot_two_metal_fence == null or plot_two_metal_physics == null:
		_fail("The Metal fence was not created on demand for the selected plot.")
		return
	if not plot_two_metal_fence.visible or plot_two_brick_fence.visible or plot_two_wood_physics.collision_layer != 0 or plot_two_brick_physics.collision_layer != 0 or plot_two_metal_physics.collision_layer != 1 or str(plot_two_fence.get_meta("active_fence_type", "")) != "metal_fence":
		_fail("Changing Plot_02 to Metal must show square steel bars and activate only Metal collision.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_fence_type_id")).is_empty():
		_fail("A successful Metal fence change must consume the selection and hide the Change control.")
		return

	# Switch Plot_02 from Metal to Glass, checking geometry, materials and collision.
	if not bool(_world.call("set_fence_change_mode", "glass_fence")) or floor_label.text != "GLASS FENCE" or change_floor_button.disabled:
		_fail("Selecting Glass must arm the existing one-plot Change workflow.")
		return
	change_floor_button.pressed.emit()
	if not await _wait_for_world_meta("last_fence_changed_type", "glass_fence"):
		_fail("Threaded Glass fence loading did not finish for Plot_02.")
		return
	plot_two_glass_fence = plot_two_fence.get_node_or_null("GlassFence") as Node3D
	plot_two_glass_physics = plot_two_glass_fence.get_node_or_null("FencePhysics") as StaticBody3D if plot_two_glass_fence != null else null
	if plot_two_glass_fence == null or plot_two_glass_physics == null:
		_fail("The Glass fence was not created on demand for the selected plot.")
		return
	var glass_visuals := plot_two_glass_fence.find_children("*", "GeometryInstance3D", true, false)
	if not plot_two_glass_fence.visible or glass_visuals.is_empty() or plot_two_glass_physics.collision_layer != 1 or plot_two_glass_physics.collision_mask != 1 or plot_two_wood_physics.collision_layer != 0 or plot_two_brick_physics.collision_layer != 0 or plot_two_metal_physics.collision_layer != 0 or str(plot_two_fence.get_meta("active_fence_type", "")) != "glass_fence":
		_fail("Changing Plot_02 to Glass must show its authored geometry and activate only Glass collision.")
		return
	if str(plot_two_glass_fence.get_meta("glass_material", "")) != GLASS_MATERIAL or str(plot_two_glass_fence.get_meta("concrete_material", "")) != "res://scenes/world/world_glass_fence_concrete_material.tres":
		_fail("Glass must use the authored Glass and updated Concrete texture materials.")
		return
	var glass_material_source := FileAccess.get_file_as_string(GLASS_MATERIAL)
	var glass_material := load(GLASS_MATERIAL) as StandardMaterial3D
	if glass_material == null or glass_material.albedo_texture == null or glass_material.albedo_texture.resource_path != GLASS_ALBEDO:
		_fail("The Glass fence must load the new Albedo texture.")
		return
	if not glass_material.normal_enabled or glass_material.normal_texture == null or glass_material.normal_texture.resource_path != GLASS_NORMAL or glass_material.roughness_texture == null or glass_material.roughness_texture.resource_path != GLASS_ROUGHNESS or not glass_material.ao_enabled or glass_material.ao_texture == null or glass_material.ao_texture.resource_path != GLASS_AO:
		_fail("The Glass fence must use the new Normal, Roughness and AO maps.")
		return
	if glass_material_source.contains("Displacement") or glass_material_source.contains("heightmap"):
		_fail("The Glass fence material must not reference displacement or height mapping.")
		return
	for visual_value in glass_visuals:
		var visual := visual_value as GeometryInstance3D
		if visual == null or not visual.visible:
			_fail("Every authored glass fence batch must become visible when Glass is selected.")
			return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_fence_type_id")).is_empty():
		_fail("A successful Glass fence change must consume the selection and hide the Change control.")
		return

	if not bool(_world.call("transport_to_world_plot", 2)):
		_fail("World must still allow travel to Plot_03 after a Brick fence change.")
		return
	var plot_three_fence := world_fences.get_node_or_null("PlotFence_03") as Node3D
	var plot_three_brick_fence := plot_three_fence.get_node_or_null("BrickFence") as Node3D if plot_three_fence != null else null
	var plot_three_metal_fence := plot_three_fence.get_node_or_null("MetalFence") as Node3D if plot_three_fence != null else null
	var plot_three_glass_fence := plot_three_fence.get_node_or_null("GlassFence") as Node3D if plot_three_fence != null else null
	var plot_three_wood_physics := plot_three_fence.get_node_or_null("FencePhysics") as StaticBody3D if plot_three_fence != null else null
	if plot_three_fence == null or plot_three_wood_physics == null or plot_three_brick_fence != null or plot_three_metal_fence != null or plot_three_glass_fence != null:
		_fail("Plot_03 must start with only its default Wood fence loaded.")
		return
	if not bool(_world.call("set_fence_change_mode", "wood_fence")) or floor_label.text != "WOOD FENCE" or change_floor_button.disabled:
		_fail("Selecting Wood must arm the World Change control while inside Plot_03.")
		return
	change_floor_button.pressed.emit()
	if plot_three_fence.get_node_or_null("BrickFence") != null or plot_three_wood_physics.collision_layer != 1 or str(plot_three_fence.get_meta("active_fence_type", "")) != "wood_fence":
		_fail("Changing Plot_03 to Wood must restore its wooden perimeter and disable Brick collision.")
		return
	if str(plot_two_fence.get_meta("active_fence_type", "")) != "glass_fence" or not plot_two_glass_fence.visible or plot_two_glass_physics.collision_layer != 1 or floor_controls.visible or floor_panel.visible or not str(_world.get("_selected_fence_type_id")).is_empty():
		_fail("Fence changes must stay isolated to the selected plot and preserve the Glass fence on Plot_02.")
		return

	# Gate selection must survive the Worksite-to-World handoff and reuse the
	# exact same one-plot Change control as floor and fence selections.
	var plot_three_north_wood_gate := plot_three_fence.get_node_or_null("NorthWoodGate") as Node3D if plot_three_fence != null else null
	var plot_three_south_wood_gate := plot_three_fence.get_node_or_null("SouthWoodGate") as Node3D if plot_three_fence != null else null
	var plot_three_north_standard_gate := plot_three_fence.get_node_or_null("NorthStandardGate") as Node3D if plot_three_fence != null else null
	var plot_three_south_standard_gate := plot_three_fence.get_node_or_null("SouthStandardGate") as Node3D if plot_three_fence != null else null
	var plot_two_north_wood_gate := plot_two_fence.get_node_or_null("NorthWoodGate") as Node3D if plot_two_fence != null else null
	if plot_three_north_wood_gate == null or plot_three_south_wood_gate == null or plot_three_north_standard_gate != null or plot_three_south_standard_gate != null or plot_two_north_wood_gate == null:
		_fail("World must load only Plot_03 Wood gates by default and keep Plot_02's independent Wood gate.")
		return

	if not bool(_world.call("set_gate_change_mode", "wood_gate")) or not floor_controls.visible or not floor_panel.visible or floor_label.text != "WOOD GATE":
		_fail("Selecting Wood Gate must reveal the shared World Change control with the Wood Gate label.")
		return
	# This is the same visibility handoff performed after the Worksite overlay
	# closes. Gate selection must not be lost while restoring World controls.
	_world.call("set_world_controls_visible", false)
	_world.call("set_world_controls_visible", true)
	if not floor_controls.visible or not floor_panel.visible or floor_label.text != "WOOD GATE":
		_fail("Restoring World controls after selecting Wood Gate must keep the Change panel visible.")
		return
	player.global_position = Vector3.ZERO
	_world.call("_update_floor_change_button_state")
	if not change_floor_button.disabled:
		_fail("The selected Wood Gate Change button must be disabled while the player is on a road.")
		return
	if not bool(_world.call("transport_to_world_plot", 2)) or change_floor_button.disabled:
		_fail("The Wood Gate Change button must enable again when entering Plot_03.")
		return
	change_floor_button.pressed.emit()
	if not plot_three_north_wood_gate.visible or not plot_three_south_wood_gate.visible or plot_three_north_standard_gate != null or plot_three_south_standard_gate != null:
		_fail("Changing Plot_03 to Wood must show both Wood gates while keeping the unselected Standard gates uninstantiated.")
		return
	if not bool(plot_three_north_wood_gate.get_meta("gate_enabled", false)) or not bool(plot_three_south_wood_gate.get_meta("gate_enabled", false)):
		_fail("Wood Gate selection must enable only the Wood gate physics and interactions.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_gate_type_id")).is_empty() or bool(_world.get_meta("gate_change_mode_armed", true)):
		_fail("A successful Wood Gate change must consume the selection and hide the shared Change control.")
		return
	if not plot_two_north_wood_gate.visible or not bool(plot_two_north_wood_gate.get_meta("gate_enabled", false)):
		_fail("Changing Plot_03 to Wood must not alter the independent gate on Plot_02.")
		return

	# Switch the same plot from Wood to Standard using a fresh Worksite-style
	# selection. Both gate types must use the exact same one-shot workflow.
	if not bool(_world.call("set_gate_change_mode", "standard_gate")) or not floor_controls.visible or not floor_panel.visible or floor_label.text != "STANDARD GATE" or change_floor_button.disabled:
		_fail("Selecting Standard Gate must arm the shared Change control inside Plot_03.")
		return
	change_floor_button.pressed.emit()
	if not await _wait_for_world_meta("last_gate_changed_type", "standard_gate"):
		_fail("Threaded Standard gate loading did not finish for Plot_03.")
		return
	plot_three_north_standard_gate = plot_three_fence.get_node_or_null("NorthStandardGate") as Node3D
	plot_three_south_standard_gate = plot_three_fence.get_node_or_null("SouthStandardGate") as Node3D
	if plot_three_north_standard_gate == null or plot_three_south_standard_gate == null:
		_fail("The Standard gates were not fitted on demand to Plot_03.")
		return
	if plot_three_north_wood_gate.visible or plot_three_south_wood_gate.visible or not plot_three_north_standard_gate.visible or not plot_three_south_standard_gate.visible:
		_fail("Changing Plot_03 to Standard must show both Standard gates and hide both Wood gates.")
		return
	if bool(plot_three_north_wood_gate.get_meta("gate_enabled", true)) or bool(plot_three_south_wood_gate.get_meta("gate_enabled", true)) or not bool(plot_three_north_standard_gate.get_meta("gate_enabled", false)) or not bool(plot_three_south_standard_gate.get_meta("gate_enabled", false)):
		_fail("Standard Gate selection must disable Wood collision and enable Standard gate physics and interactions.")
		return
	if str(plot_three.get_meta("gate_type", "")) != "standard_gate" or str(_world.get_meta("last_gate_changed_type", "")) != "standard_gate" or str(_world.get_meta("last_gate_changed_plot_id", "")) != "WORLD-03":
		_fail("The applied Standard Gate must be recorded against Plot_03 only.")
		return
	if not plot_two_north_wood_gate.visible or not bool(plot_two_north_wood_gate.get_meta("gate_enabled", false)):
		_fail("Changing Plot_03 to Standard must leave Plot_02's default Wood gate active.")
		return
	if floor_controls.visible or floor_panel.visible or not change_floor_button.disabled or not str(_world.get("_selected_gate_type_id")).is_empty():
		_fail("A successful Standard Gate change must also consume the selection and hide the Change control.")
		return

	if _world.get_node_or_null("GrassShrubField") != null or _world.get_node_or_null("RockyGround") != null:
		_fail("World still contains legacy shrubs or alternate ground scenes.")
		return

	print("WORLD_RUNTIME_STARTUP_SMOKE_TEST: PASS (World loaded; tone-mapped panorama; upper-sky pixels validated; display-backed sky capture in three headings when available; active first-person camera; phone; 30 plots; street traversal; isolated Concrete and Interlock floor changes; one-plot Wood, Brick, Metal and Glass fence changes)")
	call_deferred("_cleanup_and_exit", 0)



func _sample_rendered_sky_luminance(image: Image) -> float:
	var x_start := int(image.get_width() * 0.25)
	var x_end := int(image.get_width() * 0.75)
	var y_start := int(image.get_height() * 0.18)
	var y_end := int(image.get_height() * 0.58)
	var x_step := maxi(1, int(image.get_width() / 24.0))
	var y_step := maxi(1, int(image.get_height() / 20.0))
	var luminance_total := 0.0
	var sample_count := 0
	for y in range(y_start, y_end, y_step):
		for x in range(x_start, x_end, x_step):
			luminance_total += image.get_pixel(x, y).srgb_to_linear().get_luminance()
			sample_count += 1
	return luminance_total / maxf(float(sample_count), 1.0)


func _wait_for_world_meta(meta_name: String, expected_value: String, max_frames: int = 600) -> bool:
	for _frame_index in range(max_frames):
		if str(_world.get_meta(meta_name, "")) == expected_value:
			return true
		await process_frame
	return str(_world.get_meta(meta_name, "")) == expected_value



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
