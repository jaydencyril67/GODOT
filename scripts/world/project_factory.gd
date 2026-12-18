extends Node3D
signal back_requested
signal setup_completed
const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const StepUp = preload("res://scripts/world/humanoid_step_up_controller.gd")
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

func _ready() -> void:
	set_meta("project_factory_requires_account", false)
	set_meta("project_factory_view", "walkable_first_person_campus_studio")
	set_meta("project_factory_environment_source", "company_campus._build_environment_batched")
	set_meta("project_factory_ground_source", "company_campus._create_grass_texture_batched")
	set_meta("project_factory_movement_source", "company_campus_first_person_character_controller")
	set_meta("project_factory_uses_imported_assets", false)
	_build_environment()
	await _build_grass()
	_build_studio()
	_build_player()
	_build_camera()
	_build_controls()
	_update_camera()
	set_meta("project_factory_ready", true)
	set_meta("project_factory_walkable_area_metres", Vector2(AREA, AREA))
	set_meta("project_factory_walk_speed", WALK)
	set_meta("project_factory_run_speed", RUN)
	setup_completed.emit()

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3e82bd")
	sky_mat.sky_horizon_color = Color("#b9d7ed")
	sky_mat.ground_bottom_color = Color("#34483b")
	sky_mat.ground_horizon_color = Color("#a9b9aa")
	sky_mat.sky_curve = 0.16
	sky_mat.sky_energy_multiplier = 1.08
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.82
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.fog_enabled = true
	env.fog_light_color = Color("#AEC4D1")
	env.fog_light_energy = 0.74
	env.fog_sun_scatter = 0.0
	env.fog_depth_begin = 165.0
	env.fog_depth_end = 300.0
	env.fog_depth_curve = 1.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	var world := WorldEnvironment.new()
	world.name = "Campus_Matched_World_Environment"
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Campus_Matched_Soft_Daylight"
	sun.rotation_degrees = Vector3(-43, -32, 0)
	sun.light_color = Color("#FFF0D8")
	sun.light_energy = 1.18
	sun.light_indirect_energy = 0.62
	sun.shadow_enabled = false
	sun.directional_shadow_max_distance = 72
	add_child(sun)

func _build_grass() -> void:
	# Reuses the campus plot's deterministic grass-noise and blade-stroke recipe.
	var image := Image.create(512, 512, false, Image.FORMAT_RGB8)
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
	for y in range(512):
		for x in range(512):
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
	for i in range(9000):
		var sx := rng.randi_range(0, 511)
		var sy := rng.randi_range(0, 511)
		var length := rng.randi_range(3, 11)
		var drift := rng.randf_range(-1.5, 1.5)
		var tone := rng.randf_range(0.78, 1.22)
		var light_blade := rng.randf() > 0.44
		for step in range(length):
			var px := wrapi(sx + roundi(drift * float(step) / float(length)), 0, 512)
			var py := wrapi(sy + step, 0, 512)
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
	grass.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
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

func _build_studio() -> void:
	var charcoal := _mat("#30383B", 0.72, 0.42)
	var steel := _mat("#69777B", 0.38, 0.72)
	var pale := _mat("#D5D9D6", 0.78, 0.0)
	var timber := _mat("#B9A17D", 0.68, 0.0)
	var dark := _mat("#20282B", 0.55, 0.32)
	var gold := _mat("#C58A3A", 0.48, 0.24)
	var concrete := _mat("#858D8D", 0.94, 0.0)
	# Open-sided canopy with three walk-through work bays.
	_add_box("Studio_Back_Beam", Vector3(40, 0.32, 0.38), Vector3(0, 5.4, -15), steel)
	_add_box("Studio_Front_Beam", Vector3(40, 0.32, 0.38), Vector3(0, 5.4, -2), steel)
	_add_box("Studio_Left_Beam", Vector3(0.38, 0.32, 13), Vector3(-20, 5.4, -8.5), steel)
	_add_box("Studio_Right_Beam", Vector3(0.38, 0.32, 13), Vector3(20, 5.4, -8.5), steel)
	_add_box("Studio_Canopy_Roof", Vector3(40, 0.18, 13), Vector3(0, 5.58, -8.5), charcoal, false)
	for x in [-19.7, -7.0, 7.0, 19.7]:
		_add_box("Studio_Pillar_%s" % str(x), Vector3(0.32, 5.35, 0.32), Vector3(x, 2.68, -14.8), steel)
		_add_box("Studio_Front_Pillar_%s" % str(x), Vector3(0.32, 5.35, 0.32), Vector3(x, 2.68, -2.2), steel)
	for i in range(3):
		var cx := float(i - 1) * 13.0
		_add_box("Project_Bay_%02d_Floor" % (i + 1), Vector3(11.4, 0.10, 9.2), Vector3(cx, 0.055, -8.5), concrete)
		_add_bench(i + 1, cx - 2.2, -8.2, dark, steel, pale)
		_add_bench(i + 1, cx + 2.2, -8.2, dark, steel, pale)
		_add_box("Bay_%02d_Accent_Rail" % (i + 1), Vector3(0.12, 0.12, 8.4), Vector3(cx, 4.45, -8.5), gold, false)
		var sign := Label3D.new()
		sign.name = "Project_Bay_%02d_Title" % (i + 1)
		sign.text = ["GEOMETRY & FORMS", "STRUCTURES & ASSEMBLY", "SURFACES & FINISHES"][i]
		sign.font_size = 48
		sign.pixel_size = 0.006
		sign.position = Vector3(cx, 4.8, -1.78)
		sign.modulate = Color("#F2F0E8")
		sign.outline_size = 8
		sign.outline_modulate = Color("#20282B")
		add_child(sign)
	for i in range(6):
		var x := -22.5 + float(i) * 9.0
		_add_box("Sample_Plinth_%02d" % i, Vector3(2.2, 0.42, 2.2), Vector3(x, 0.21, 9), charcoal)
		_add_box("Sample_Top_%02d" % i, Vector3(2.12, 0.08, 2.12), Vector3(x, 0.46, 9), pale, false)
		_add_box("Sample_Form_%02d" % i, Vector3(0.82, 1.1 + float(i % 3) * 0.35, 0.82), Vector3(x, 1.05 + float(i % 3) * 0.175, 9), timber, false)
	_add_box("Welcome_Plinth", Vector3(9, 0.35, 1.8), Vector3(0, 0.175, 18), charcoal)
	_add_box("Welcome_Inlay", Vector3(8.6, 0.06, 1.5), Vector3(0, 0.38, 18), gold, false)
	var welcome := Label3D.new()
	welcome.name = "Project_Factory_Welcome_Sign"
	welcome.text = "PROJECT FACTORY"
	welcome.font_size = 64
	welcome.pixel_size = 0.008
	welcome.position = Vector3(0, 1.65, 18)
	welcome.modulate = Color("#F4F1E8")
	welcome.outline_size = 10
	welcome.outline_modulate = Color("#20282B")
	add_child(welcome)
	set_meta("project_factory_project_bay_count", 3)
	set_meta("project_factory_procedural_studio_geometry", true)

func _add_bench(i: int, x: float, z: float, top: Material, frame: Material, detail: Material) -> void:
	_add_box("Bench_%02d_Top_%s" % [i, str(x)], Vector3(3, 0.16, 1.35), Vector3(x, 1, z), top)
	for dx in [-1.28, 1.28]:
		for dz in [-0.48, 0.48]:
			_add_box("Bench_%02d_Leg_%s_%s" % [i, str(x), str(dx + dz)], Vector3(0.12, 0.92, 0.12), Vector3(x + dx, 0.46, z + dz), frame)
	_add_box("Bench_%02d_Trim_%s" % [i, str(x)], Vector3(2.8, 0.045, 0.055), Vector3(x, 1.105, z - 0.62), detail, false)
	_add_box("Bench_%02d_Sample_%s" % [i, str(x)], Vector3(0.72, 0.42, 0.52), Vector3(x, 1.29, z), detail, false)

func _add_box(node_name: String, dimensions: Vector3, location: Vector3, material: Material, with_collision: bool = true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = mesh
	visual.position = location
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	if not with_collision:
		return
	var body := StaticBody3D.new()
	body.name = node_name + "_Collision"
	body.position = location
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _mat(hex: String, rough: float, metal: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = rough
	material.metallic = metal
	return material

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
	camera.far = 300.0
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
	var title := Label.new()
	title.name = "FactoryTitle"
	title.text = "PROJECT FACTORY"
	title.position = Vector2(22, 16)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#F2F0E8"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)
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
