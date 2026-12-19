extends Node3D
signal back_requested
signal setup_completed
const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const StepUp = preload("res://scripts/world/humanoid_step_up_controller.gd")
const CampusEnvironmentProfile = preload("res://scripts/world/campus_environment_profile.gd")
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")
const StandardGateScene: PackedScene = preload("res://scenes/gates/standard_gate.tscn")
const PremiumGateScene: PackedScene = preload("res://scenes/gates/premium_gate.tscn")
const LuxuryGateScene: PackedScene = preload("res://scenes/gates/luxury_gate.tscn")
const EliteGateScene: PackedScene = preload("res://scenes/gates/elite_gate.tscn")
const AREA := 64.0
const HALF := 32.0
const WALK := 2.5
const RUN := 5.5
const GRAVITY := 9.8
const EYE := 1.62
const BENT_EYE := 1.02
const STAND_HEIGHT := 1.84
const BENT_HEIGHT := 1.10
const JUMP := 4.8
const LOOK_SENSITIVITY := 0.004675
var player: CharacterBody3D
var camera: Camera3D
var capsule_node: CollisionShape3D
var joystick: Control
var run_button: Button
var bend_button: Button
var yaw := 0.0
var pitch := 0.0
var eye_height := EYE
var running := false
var camera_touch_id := -1
var camera_touch_start := Vector2.ZERO
var camera_dragging := false
var mouse_look_start := Vector2.ZERO
var mouse_look_active := false
var mouse_look_dragging := false
var standard_gate: StaticBody3D
var premium_gate: StaticBody3D
var luxury_gate: StaticBody3D
var elite_gate: StaticBody3D
var gate_operation_button: Button
var premium_gate_operation_button: Button
var luxury_gate_operation_button: Button
var elite_gate_operation_button: Button
const GRASS_TEXTURE_RESOLUTION := 384
const GRASS_BLADE_STROKES := 7000

func _ready() -> void:
	set_meta("project_factory_requires_account", false)
	set_meta("project_factory_view", "walkable_campus_gate_design_workspace")
	set_meta("project_factory_environment_source", "shared_campus_environment_profile")
	set_meta("project_factory_ground_source", "company_campus._create_grass_texture_batched")
	set_meta("project_factory_movement_source", "company_campus_first_person_character_controller")
	set_meta("project_factory_uses_imported_assets", false)
	set_meta("project_factory_ready", false)
	set_meta("project_factory_build_mode", "frame_budgeted_staged_loading")
	set_meta("project_factory_performance_profile", "mobile_clear_midday_without_shadow_maps")
	set_meta("project_factory_loading_stage", "environment")
	set_meta("project_factory_uses_shared_campus_environment", true)
	_build_environment()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "grass_generation")
	await _build_grass()
	set_meta("project_factory_loading_stage", "player")
	_build_player()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "camera")
	_build_camera()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "controls")
	_build_controls()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "standard_gate_authored_geometry")
	_build_standard_gate_preview()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "premium_gate_authored_geometry")
	_build_premium_gate_preview()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "luxury_gate_authored_geometry")
	_build_luxury_gate_preview()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "elite_gate_authored_geometry")
	_build_elite_gate_preview()
	await get_tree().process_frame
	set_meta("project_factory_loading_stage", "finalizing")
	_update_camera()
	set_meta("project_factory_studio_geometry_removed", true)
	set_meta("project_factory_world_labels_removed", true)
	set_meta("project_factory_ready", true)
	set_meta("project_factory_loading_stage", "complete")
	set_meta("project_factory_build_batches_completed", 9)
	set_meta("project_factory_walkable_area_metres", Vector2(AREA, AREA))
	set_meta("project_factory_walk_speed", WALK)
	set_meta("project_factory_run_speed", RUN)
	setup_completed.emit()

func _build_standard_gate_preview() -> void:
	var gate := StandardGateScene.instantiate() as StaticBody3D
	if not is_instance_valid(gate):
		push_error("[Project Factory] The new authored Standard Gate scene could not be instantiated.")
		return
	gate.name = "Standard_Gate_Preview"
	standard_gate = gate
	gate.position = Vector3(0.0, 0.0, 10.0)
	add_child(gate)
	var model := gate.get_node_or_null("GateModel_standard") as Node3D
	if not is_instance_valid(model):
		push_error("[Project Factory] The Standard Gate authored model hierarchy is incomplete.")
		return
	if not _apply_factory_gate_surface_finish(gate, model, "standard"):
		return
	if not gate.has_method("configure_gate_operation") or not bool(gate.call("configure_gate_operation")):
		push_error("[Project Factory] The Standard Gate two-leaf operating mechanism could not initialize.")
		return
	if is_instance_valid(gate_operation_button):
		gate_operation_button.disabled = false
		gate_operation_button.text = "OPEN GATE"
	set_meta("project_factory_standard_gate_present", true)
	set_meta("project_factory_standard_gate_scene_path", "res://scenes/gates/standard_gate.tscn")
	set_meta("project_factory_standard_gate_leaf_count", 2)
	set_meta("project_factory_standard_gate_opening_width_metres", 6.70)
	set_meta("project_factory_standard_gate_leaf_width_metres", 3.35)
	set_meta("project_factory_standard_gate_leaf_height_metres", 2.10)
	set_meta("project_factory_standard_gate_white_geometry_only", false)
	set_meta("project_factory_standard_gate_metallic_grey_finish", true)
	set_meta("project_factory_standard_gate_colour_profile", "painted_black_silver_multitone")
	set_meta("project_factory_standard_gate_environment_reflections", true)

func _build_premium_gate_preview() -> void:
	var gate := PremiumGateScene.instantiate() as StaticBody3D
	if not is_instance_valid(gate):
		push_error("[Project Factory] The authored Premium Gate scene could not be instantiated.")
		return
	gate.name = "Premium_Gate_Preview"
	gate.position = Vector3(17.0, 0.0, -10.0)
	gate.rotation.y = PI * 0.5
	premium_gate = gate
	add_child(gate)
	var model := gate.get_node_or_null("GateModel_premium") as Node3D
	if not is_instance_valid(model):
		push_error("[Project Factory] The Premium Gate authored model hierarchy is incomplete.")
		return
	if not _apply_factory_gate_surface_finish(gate, model, "premium"):
		return
	if not gate.has_method("configure_gate_operation") or not bool(gate.call("configure_gate_operation")):
		push_error("[Project Factory] The Premium Gate two-leaf operating mechanism could not initialize.")
		return
	if is_instance_valid(premium_gate_operation_button):
		premium_gate_operation_button.disabled = false
		premium_gate_operation_button.text = "OPEN PREMIUM"
	set_meta("project_factory_premium_gate_present", true)
	set_meta("project_factory_premium_gate_scene_path", "res://scenes/gates/premium_gate.tscn")
	set_meta("project_factory_premium_gate_leaf_count", 2)
	set_meta("project_factory_premium_gate_opening_width_metres", 6.70)
	set_meta("project_factory_premium_gate_leaf_width_metres", 3.35)
	set_meta("project_factory_premium_gate_leaf_height_metres", 2.10)
	set_meta("project_factory_premium_gate_colour_profile", "painted_black_emerald_multitone")
	set_meta("project_factory_premium_gate_material_tone_count", 13)
	set_meta("project_factory_premium_gate_textures_used", true)
	set_meta("project_factory_premium_gate_environment_reflections", true)
	set_meta("project_factory_gate_count", 2)

func _build_luxury_gate_preview() -> void:
	var gate := LuxuryGateScene.instantiate() as StaticBody3D
	if not is_instance_valid(gate):
		push_error("[Project Factory] The authored Luxury Gate scene could not be instantiated.")
		return
	gate.name = "Luxury_Gate_Preview"
	gate.position = Vector3(-17.0, 0.0, -10.0)
	gate.rotation.y = -PI * 0.5
	luxury_gate = gate
	add_child(gate)
	var model := gate.get_node_or_null("GateModel_luxury") as Node3D
	if not is_instance_valid(model) or model.get_node_or_null("GateSlidePanel") == null or gate.get_node_or_null("GatePanelCollision") == null:
		push_error("[Project Factory] The Luxury Gate authored sliding-panel hierarchy or collider is incomplete.")
		return
	if not _apply_factory_gate_surface_finish(gate, model, "luxury"):
		return
	if not gate.has_method("configure_gate_operation") or not bool(gate.call("configure_gate_operation")):
		push_error("[Project Factory] The Luxury Gate sliding mechanism could not initialize.")
		return
	if is_instance_valid(luxury_gate_operation_button):
		luxury_gate_operation_button.disabled = false
		luxury_gate_operation_button.text = "OPEN LUXURY"
	set_meta("project_factory_luxury_gate_present", true)
	set_meta("project_factory_luxury_gate_scene_path", "res://scenes/gates/luxury_gate.tscn")
	set_meta("project_factory_luxury_gate_operation_mode", "single_panel_sliding")
	set_meta("project_factory_luxury_gate_panel_count", 1)
	set_meta("project_factory_luxury_gate_leaf_count", 0)
	set_meta("project_factory_luxury_gate_opening_width_metres", 8.10)
	set_meta("project_factory_luxury_gate_panel_width_metres", 8.10)
	set_meta("project_factory_luxury_gate_panel_height_metres", 2.45)
	set_meta("project_factory_luxury_gate_slide_travel_metres", 8.55)
	set_meta("project_factory_luxury_gate_colour_profile", "painted_black_crimson_multitone")
	set_meta("project_factory_luxury_gate_material_tone_count", 13)
	set_meta("project_factory_luxury_gate_textures_used", true)
	set_meta("project_factory_luxury_gate_environment_reflections", true)
	set_meta("project_factory_gate_count", 3)


func _build_elite_gate_preview() -> void:
	var gate := EliteGateScene.instantiate() as StaticBody3D
	if not is_instance_valid(gate):
		push_error("[Project Factory] The authored Elite Gate scene could not be instantiated.")
		return
	gate.name = "Elite_Gate_Preview"
	gate.position = Vector3(0.0, 0.0, -24.0)
	gate.rotation.y = PI
	elite_gate = gate
	add_child(gate)
	var model := gate.get_node_or_null("GateModel_elite") as Node3D
	if not is_instance_valid(model) or model.get_node_or_null("GateSlidingPanel") == null or gate.get_node_or_null("GatePanelCollision") == null:
		push_error("[Project Factory] The Elite Gate authored sliding-panel hierarchy or collider is incomplete.")
		return
	if not _apply_factory_gate_surface_finish(gate, model, "elite"):
		return
	if not gate.has_method("configure_gate_operation") or not bool(gate.call("configure_gate_operation")):
		push_error("[Project Factory] The Elite Gate sliding mechanism could not initialize.")
		return
	if is_instance_valid(elite_gate_operation_button):
		elite_gate_operation_button.disabled = false
		elite_gate_operation_button.text = "OPEN ELITE"
	set_meta("project_factory_elite_gate_present", true)
	set_meta("project_factory_elite_gate_scene_path", "res://scenes/gates/elite_gate.tscn")
	set_meta("project_factory_elite_gate_operation_mode", "single_panel_sliding")
	set_meta("project_factory_elite_gate_panel_count", 1)
	set_meta("project_factory_elite_gate_leaf_count", 0)
	set_meta("project_factory_elite_gate_opening_width_metres", 7.20)
	set_meta("project_factory_elite_gate_panel_width_metres", 7.90)
	set_meta("project_factory_elite_gate_panel_height_metres", 2.62)
	set_meta("project_factory_elite_gate_slide_travel_metres", 8.35)
	set_meta("project_factory_elite_gate_colour_profile", "painted_obsidian_gold_sapphire_multitone_gradient")
	set_meta("project_factory_elite_gate_material_tone_count", 17)
	set_meta("project_factory_elite_gate_textures_used", true)
	set_meta("project_factory_elite_gate_environment_reflections", true)
	set_meta("project_factory_gate_count", 4)

func _apply_factory_gate_surface_finish(gate: StaticBody3D, model: Node3D, gate_id: String) -> bool:
	var textured_surface_count := GateMaterialLibraryScript.apply_project_factory_finish(model)
	if textured_surface_count <= 0:
		push_error("[Project Factory] The " + gate_id + " gate did not receive its shared mobile surface finish.")
		return false
	gate.set_meta("gate_textures_used", true)
	gate.set_meta("gate_textured_surface_count", textured_surface_count)
	gate.set_meta("gate_material_pipeline", "shared_128px_mobile_factory_surface_finish")
	gate.set_meta("gate_environment_reflections", true)
	gate.set_meta("gate_factory_realtime_lights_added", 0)
	model.set_meta("gate_textures_used", true)
	set_meta("project_factory_" + gate_id + "_gate_textures_used", true)
	set_meta("project_factory_" + gate_id + "_gate_textured_surface_count", textured_surface_count)
	return true


func _build_environment() -> void:
	# Reuse the exact campus midday profile; the smaller factory does not need fog.
	CampusEnvironmentProfile.add_to_scene(
		self,
		"Campus_Matched_World_Environment",
		"Campus_Matched_Soft_Daylight",
		false
	)

func _build_grass() -> void:
	# Reuses the campus plot's deterministic grass-noise and blade-stroke recipe.
	var image := Image.create(GRASS_TEXTURE_RESOLUTION, GRASS_TEXTURE_RESOLUTION, false, Image.FORMAT_RGB8)
	var broad := FastNoiseLite.new()
	broad.seed = 4817
	broad.frequency = 0.012
	broad.fractal_octaves = 4
	var mid := FastNoiseLite.new()
	mid.seed = 9127
	mid.frequency = 0.075
	mid.fractal_octaves = 3
	var fine := FastNoiseLite.new()
	fine.seed = 7319
	fine.frequency = 0.34
	for y in range(GRASS_TEXTURE_RESOLUTION):
		for x in range(GRASS_TEXTURE_RESOLUTION):
			var b := broad.get_noise_2d(float(x), float(y))
			var m := mid.get_noise_2d(float(x), float(y))
			var f := fine.get_noise_2d(float(x), float(y))
			var patch := clampf(0.54 + b * 0.23 + m * 0.14, 0.0, 1.0)
			var dry := maxf(0.0, m - 0.18) * 0.08
			var micro := f * 0.025
			image.set_pixel(x, y, Color(0.075 + patch * 0.050 + dry * 0.55 + micro * 0.42, 0.175 + patch * 0.115 - dry * 0.16 + micro, 0.038 + patch * 0.040 + dry * 0.16 + micro * 0.25))
		if (y + 1) % 32 == 0:
			await get_tree().process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 490217
	for i in range(GRASS_BLADE_STROKES):
		var sx := rng.randi_range(0, GRASS_TEXTURE_RESOLUTION - 1)
		var sy := rng.randi_range(0, GRASS_TEXTURE_RESOLUTION - 1)
		var length := rng.randi_range(3, 11)
		var drift := rng.randf_range(-1.5, 1.5)
		var tone := rng.randf_range(0.78, 1.22)
		var light_blade := rng.randf() > 0.44
		for step in range(length):
			var px := wrapi(sx + roundi(drift * float(step) / float(length)), 0, GRASS_TEXTURE_RESOLUTION)
			var py := wrapi(sy + step, 0, GRASS_TEXTURE_RESOLUTION)
			var blade := Color(0.25, 0.38, 0.13) if light_blade else Color(0.08, 0.19, 0.035)
			image.set_pixel(px, py, image.get_pixel(px, py).lerp(blade * tone, 0.42))
		if (i + 1) % 1500 == 0:
			await get_tree().process_frame
	image.generate_mipmaps()
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = ImageTexture.create_from_image(image)
	grass.uv1_scale = Vector3(6.72, 6.83, 1)
	grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	grass.roughness = 1.0
	grass.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	grass.set_meta("ground_type", "natural_grass")
	grass.set_meta("ground_surface_style", "campus_plot_noise_and_hand_drawn_grass_blades")
	grass.set_meta("campus_plot_material_match", true)
	var plane := PlaneMesh.new()
	plane.size = Vector2(AREA, AREA)
	plane.material = grass
	var ground := MeshInstance3D.new()
	ground.name = "Campus_Matched_Natural_Grass_Ground"
	ground.mesh = plane
	ground.position.y = -0.025
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.set_meta("campus_plot_grass_material", true)
	add_child(ground)
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundCollision"
	ground_body.position.y = -0.5
	var ground_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(AREA, 1, AREA)
	ground_shape.shape = box
	ground_body.add_child(ground_shape)
	add_child(ground_body)
	set_meta("project_factory_campus_grass_material_applied", true)
	set_meta("project_factory_grass_texture_seed", 4817)
	set_meta("project_factory_grass_texture_resolution", Vector2i(GRASS_TEXTURE_RESOLUTION, GRASS_TEXTURE_RESOLUTION))
	set_meta("project_factory_grass_blade_strokes", GRASS_BLADE_STROKES)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0, 0, 25)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = StepUp.MAX_STEP_HEIGHT_METRES + StepUp.FLOOR_SNAP_PADDING_METRES
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("walk_speed_max_metres_per_second", WALK)
	player.set_meta("run_speed_max_metres_per_second", RUN)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = STAND_HEIGHT
	capsule_node = CollisionShape3D.new()
	capsule_node.name = "Humanoid_Collision"
	capsule_node.shape = capsule
	capsule_node.position.y = STAND_HEIGHT * 0.5
	player.add_child(capsule_node)
	add_child(player)
	player.get_global_transform_interpolated()
	player.reset_physics_interpolation()

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.fov = 78.0
	camera.near = 0.08
	camera.far = 100.0
	camera.cull_mask = 1
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()

func _build_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Project_Factory_Controls_Layer"
	layer.layer = 30
	add_child(layer)
	var root := Control.new()
	root.name = "ProjectFactoryHUD"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var back := Button.new()
	back.name = "BackButton"
	back.text = "BACK"
	back.position = Vector2(20, 48)
	back.custom_minimum_size = Vector2(100, 42)
	back.focus_mode = Control.FOCUS_NONE
	back.tooltip_text = "Return to the landing page"
	back.add_theme_font_size_override("font_size", 11)
	back.add_theme_color_override("font_color", Color.WHITE)
	back.add_theme_stylebox_override("normal", _button_style(Color("#27363B")))
	back.add_theme_stylebox_override("hover", _button_style(Color("#3C5056")))
	back.add_theme_stylebox_override("pressed", _button_style(Color("#C58A3A")))
	back.pressed.connect(func(): back_requested.emit())
	root.add_child(back)
	gate_operation_button = Button.new()
	gate_operation_button.name = "StandardGateOpenCloseButton"
	gate_operation_button.text = "OPEN GATE"
	gate_operation_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	gate_operation_button.offset_left = -150.0
	gate_operation_button.offset_top = -112.0
	gate_operation_button.offset_right = -20.0
	gate_operation_button.offset_bottom = -62.0
	gate_operation_button.custom_minimum_size = Vector2(130.0, 50.0)
	gate_operation_button.focus_mode = Control.FOCUS_NONE
	gate_operation_button.mouse_filter = Control.MOUSE_FILTER_STOP
	gate_operation_button.add_theme_font_size_override("font_size", 12)
	gate_operation_button.add_theme_color_override("font_color", Color.WHITE)
	gate_operation_button.add_theme_stylebox_override("normal", _button_style(Color("#344B52")))
	gate_operation_button.add_theme_stylebox_override("hover", _button_style(Color("#49656D")))
	gate_operation_button.add_theme_stylebox_override("pressed", _button_style(Color("#28745F")))
	gate_operation_button.disabled = true
	gate_operation_button.pressed.connect(_toggle_standard_gate)
	root.add_child(gate_operation_button)
	premium_gate_operation_button = Button.new()
	premium_gate_operation_button.name = "PremiumGateOpenCloseButton"
	premium_gate_operation_button.text = "OPEN PREMIUM"
	premium_gate_operation_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	premium_gate_operation_button.offset_left = -150.0
	premium_gate_operation_button.offset_top = -58.0
	premium_gate_operation_button.offset_right = -20.0
	premium_gate_operation_button.offset_bottom = -8.0
	premium_gate_operation_button.custom_minimum_size = Vector2(130.0, 50.0)
	premium_gate_operation_button.focus_mode = Control.FOCUS_NONE
	premium_gate_operation_button.mouse_filter = Control.MOUSE_FILTER_STOP
	premium_gate_operation_button.add_theme_font_size_override("font_size", 12)
	premium_gate_operation_button.add_theme_color_override("font_color", Color.WHITE)
	premium_gate_operation_button.add_theme_stylebox_override("normal", _button_style(Color("#174735")))
	premium_gate_operation_button.add_theme_stylebox_override("hover", _button_style(Color("#216448")))
	premium_gate_operation_button.add_theme_stylebox_override("pressed", _button_style(Color("#2A8B57")))
	premium_gate_operation_button.disabled = true
	premium_gate_operation_button.pressed.connect(_toggle_premium_gate)
	root.add_child(premium_gate_operation_button)
	luxury_gate_operation_button = Button.new()
	luxury_gate_operation_button.name = "LuxuryGateOpenCloseButton"
	luxury_gate_operation_button.text = "OPEN LUXURY"
	luxury_gate_operation_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	luxury_gate_operation_button.offset_left = -150.0
	luxury_gate_operation_button.offset_top = -170.0
	luxury_gate_operation_button.offset_right = -20.0
	luxury_gate_operation_button.offset_bottom = -120.0
	luxury_gate_operation_button.custom_minimum_size = Vector2(130.0, 50.0)
	luxury_gate_operation_button.focus_mode = Control.FOCUS_NONE
	luxury_gate_operation_button.mouse_filter = Control.MOUSE_FILTER_STOP
	luxury_gate_operation_button.add_theme_font_size_override("font_size", 12)
	luxury_gate_operation_button.add_theme_color_override("font_color", Color.WHITE)
	luxury_gate_operation_button.add_theme_stylebox_override("normal", _button_style(Color("#50121C")))
	luxury_gate_operation_button.add_theme_stylebox_override("hover", _button_style(Color("#7A1B2B")))
	luxury_gate_operation_button.add_theme_stylebox_override("pressed", _button_style(Color("#A82940")))
	luxury_gate_operation_button.disabled = true
	luxury_gate_operation_button.pressed.connect(_toggle_luxury_gate)
	root.add_child(luxury_gate_operation_button)
	elite_gate_operation_button = Button.new()
	elite_gate_operation_button.name = "EliteGateOpenCloseButton"
	elite_gate_operation_button.text = "OPEN ELITE"
	elite_gate_operation_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	elite_gate_operation_button.offset_left = -150.0
	elite_gate_operation_button.offset_top = -226.0
	elite_gate_operation_button.offset_right = -20.0
	elite_gate_operation_button.offset_bottom = -176.0
	elite_gate_operation_button.custom_minimum_size = Vector2(130.0, 50.0)
	elite_gate_operation_button.focus_mode = Control.FOCUS_NONE
	elite_gate_operation_button.mouse_filter = Control.MOUSE_FILTER_STOP
	elite_gate_operation_button.add_theme_font_size_override("font_size", 12)
	elite_gate_operation_button.add_theme_color_override("font_color", Color.WHITE)
	elite_gate_operation_button.add_theme_stylebox_override("normal", _button_style(Color("#17243A")))
	elite_gate_operation_button.add_theme_stylebox_override("hover", _button_style(Color("#263E62")))
	elite_gate_operation_button.add_theme_stylebox_override("pressed", _button_style(Color("#8A6829")))
	elite_gate_operation_button.disabled = true
	elite_gate_operation_button.pressed.connect(_toggle_elite_gate)
	root.add_child(elite_gate_operation_button)
	joystick = JoystickScript.new() as Control
	joystick.name = "MovementJoystick"
	joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 22.0
	joystick.offset_top = -257.2
	joystick.offset_right = 257.2
	joystick.offset_bottom = -22.0
	joystick.custom_minimum_size = Vector2(235.2, 235.2)
	root.add_child(joystick)
	run_button = _action_button("RUN", "SprintButton", -198.0)
	run_button.toggle_mode = true
	run_button.toggled.connect(_set_running)
	root.add_child(run_button)
	var jump := _action_button("JUMP", "JumpButton", -290.0)
	jump.pressed.connect(_jump)
	root.add_child(jump)
	bend_button = _action_button("BEND", "BendButton", -106.0)
	bend_button.toggle_mode = true
	bend_button.toggled.connect(_set_bent)
	root.add_child(bend_button)
	set_meta("project_factory_has_campus_joystick", true)
	set_meta("project_factory_has_run_jump_bend", true)

func _toggle_standard_gate() -> void:
	if not is_instance_valid(standard_gate) or not standard_gate.has_method("toggle_gate"):
		return
	if bool(standard_gate.call("toggle_gate")):
		var target_open := bool(standard_gate.get_meta("gate_target_open", false))
		gate_operation_button.text = "CLOSING..." if not target_open else "OPENING..."
		var gate_ref: WeakRef = weakref(standard_gate)
		await get_tree().create_timer(1.45).timeout
		var gate_value: StaticBody3D = gate_ref.get_ref() as StaticBody3D
		if is_instance_valid(gate_value) and is_instance_valid(gate_operation_button):
			gate_operation_button.text = "CLOSE GATE" if bool(gate_value.get_meta("gate_target_open", false)) else "OPEN GATE"

func _toggle_premium_gate() -> void:
	if not is_instance_valid(premium_gate) or not premium_gate.has_method("toggle_gate"):
		return
	if bool(premium_gate.call("toggle_gate")):
		var target_open := bool(premium_gate.get_meta("gate_target_open", false))
		premium_gate_operation_button.text = "OPENING..." if target_open else "CLOSING..."
		var gate_ref: WeakRef = weakref(premium_gate)
		await get_tree().create_timer(1.45).timeout
		var gate_value: StaticBody3D = gate_ref.get_ref() as StaticBody3D
		if is_instance_valid(gate_value) and is_instance_valid(premium_gate_operation_button):
			premium_gate_operation_button.text = "CLOSE PREMIUM" if bool(gate_value.get_meta("gate_target_open", false)) else "OPEN PREMIUM"

func _toggle_luxury_gate() -> void:
	if not is_instance_valid(luxury_gate) or not luxury_gate.has_method("toggle_gate"):
		return
	if bool(luxury_gate.call("toggle_gate")):
		var target_open := bool(luxury_gate.get_meta("gate_target_open", false))
		luxury_gate_operation_button.text = "OPENING..." if target_open else "CLOSING..."
		var gate_ref: WeakRef = weakref(luxury_gate)
		await get_tree().create_timer(2.30).timeout
		var gate_value: StaticBody3D = gate_ref.get_ref() as StaticBody3D
		if is_instance_valid(gate_value) and is_instance_valid(luxury_gate_operation_button):
			luxury_gate_operation_button.text = "CLOSE LUXURY" if bool(gate_value.get_meta("gate_target_open", false)) else "OPEN LUXURY"


func _toggle_elite_gate() -> void:
	if not is_instance_valid(elite_gate) or not elite_gate.has_method("toggle_gate"):
		return
	if bool(elite_gate.call("toggle_gate")):
		var target_open := bool(elite_gate.get_meta("gate_target_open", false))
		elite_gate_operation_button.text = "OPENING..." if target_open else "CLOSING..."
		var gate_ref: WeakRef = weakref(elite_gate)
		await get_tree().create_timer(2.40).timeout
		var gate_value: StaticBody3D = gate_ref.get_ref() as StaticBody3D
		if is_instance_valid(gate_value) and is_instance_valid(elite_gate_operation_button):
			elite_gate_operation_button.text = "CLOSE ELITE" if bool(gate_value.get_meta("gate_target_open", false)) else "OPEN ELITE"

func _action_button(caption: String, node_name: String, top: float) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 270
	button.offset_top = top
	button.offset_right = 352
	button.offset_bottom = top + 82
	button.custom_minimum_size = Vector2(82, 82)
	button.size = Vector2(82, 82)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color("#173B42")))
	button.add_theme_stylebox_override("hover", _button_style(Color("#24515A")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#28745F")))
	return button

func _button_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color("#A9C6C6", 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	return style

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var input_value := _move_input()
	var sprinting := (running or Input.is_key_pressed(KEY_SHIFT)) and input_value.length_squared() > 0.0
	var target := _velocity_for_input(input_value, sprinting)
	var current := Vector3(player.velocity.x, 0, player.velocity.z)
	var acceleration := 20.0 if target.length_squared() <= 0.000001 else (18.0 if sprinting else 16.0)
	var blended := current.move_toward(target, acceleration * delta)
	player.velocity.x = blended.x
	player.velocity.z = blended.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	if player.is_on_floor():
		StepUp.try_step_up(player, Vector3(player.velocity.x, 0, player.velocity.z) * delta)
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -HALF + 1, HALF - 1)
	player.global_position.z = clampf(player.global_position.z, -HALF + 1, HALF - 1)
	player.rotation.y = -yaw

func _process(_delta: float) -> void:
	_update_camera()

func _move_input() -> Vector2:
	if is_instance_valid(joystick):
		var value: Variant = joystick.call("get_value")
		if value is Vector2 and value != Vector2.ZERO:
			return value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

func _velocity_for_input(value: Vector2, sprinting: bool) -> Vector3:
	var strength := clampf(value.length(), 0.0, 1.0)
	if strength <= 0.0:
		return Vector3.ZERO
	var forward := Vector3(sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, sin(yaw))
	var direction := right * value.x + forward * value.y
	if direction.length_squared() <= 0.000001:
		return Vector3.ZERO
	var speed := strength * 4.0 if strength <= 0.25 else 1.0 + (strength - 0.25) * 2.0
	return direction.normalized() * (speed * RUN / WALK if sprinting else speed)

func _set_running(pressed: bool) -> void:
	running = pressed
	if is_instance_valid(run_button):
		run_button.modulate = Color("#B7F3D8") if pressed else Color.WHITE

func _jump() -> void:
	if is_instance_valid(player) and player.is_on_floor():
		player.velocity.y = JUMP

func _set_bent(pressed: bool) -> void:
	if not is_instance_valid(capsule_node):
		return
	var capsule := capsule_node.shape as CapsuleShape3D
	if capsule == null:
		return
	capsule.height = BENT_HEIGHT if pressed else STAND_HEIGHT
	capsule_node.position.y = capsule.height * 0.5
	eye_height = BENT_EYE if pressed else EYE

func _rotate_camera(motion: Vector2) -> void:
	yaw += motion.x * LOOK_SENSITIVITY
	pitch = clampf(pitch + motion.y * LOOK_SENSITIVITY * 0.72, -1.42, 1.25)

func _update_camera() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player):
		return
	camera.global_position = player.get_global_transform_interpolated().origin + Vector3.UP * eye_height
	var direction := Vector3(sin(yaw) * cos(pitch), -sin(pitch), -cos(yaw) * cos(pitch))
	camera.look_at(camera.global_position + direction, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	var start_x := maxf(220.0, get_viewport().get_visible_rect().size.x * 0.52)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= start_x and camera_touch_id == -1:
				camera_touch_id = touch.index
				camera_touch_start = touch.position
				camera_dragging = false
		elif touch.index == camera_touch_id:
			camera_touch_id = -1
			camera_dragging = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_id:
			var total: Vector2 = drag.position - camera_touch_start
			if total.length() >= 9.0:
				_rotate_camera(total if not camera_dragging else drag.relative)
				camera_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_look_start = event.position
			mouse_look_dragging = false
			mouse_look_active = event.position.x >= start_x
		else:
			mouse_look_active = false
			mouse_look_dragging = false
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total: Vector2 = event.position - mouse_look_start
		if total.length() >= 9.0:
			_rotate_camera(total if not mouse_look_dragging else event.relative)
			mouse_look_dragging = true
