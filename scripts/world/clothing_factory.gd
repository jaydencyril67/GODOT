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
	environment.ambient_light_energy = 0.42
	world_environment.environment = environment
	add_child(world_environment)

	var camera := Camera3D.new()
	camera.name = "ClothingFactoryCamera"
	camera.position = Vector3(0.0, 0.0, 2.8)
	camera.fov = 40.0
	camera.current = true
	add_child(camera)

	var key_light := DirectionalLight3D.new()
	key_light.name = "ClothingFactorySoftKey"
	key_light.rotation_degrees = Vector3(-24.0, -28.0, 0.0)
	key_light.light_energy = 1.05
	key_light.shadow_enabled = false
	add_child(key_light)

	_build_raw_t_shirt()
	_build_navigation()


func _build_raw_t_shirt() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_torso_shell(surface)
	_append_sleeve_shell(surface, -1.0)
	_append_sleeve_shell(surface, 1.0)
	surface.generate_normals()

	var shirt_mesh := surface.commit()
	if shirt_mesh == null or shirt_mesh.get_surface_count() == 0:
		push_error("[ClothingFactory] The raw T-shirt mesh could not be generated.")
		return

	var cloth_material := StandardMaterial3D.new()
	cloth_material.albedo_color = Color.WHITE
	cloth_material.roughness = 0.96
	cloth_material.metallic = 0.0
	cloth_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shirt_mesh.surface_set_material(0, cloth_material)

	var shirt := MeshInstance3D.new()
	shirt.name = "RawWhiteTShirtMesh"
	shirt.mesh = shirt_mesh
	shirt.position = Vector3(0.0, 0.0, 0.0)
	shirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shirt)


func _append_torso_shell(surface: SurfaceTool) -> void:
	# Cross-sections describe a simple crew-neck T-shirt from waist to neckline.
	# The open lower and upper boundaries are intentional garment openings.
	var rings: Array[Dictionary] = [
		{"y": -0.46, "width": 0.225, "depth": 0.125},
		{"y": -0.32, "width": 0.235, "depth": 0.132},
		{"y": -0.08, "width": 0.252, "depth": 0.142},
		{"y": 0.12, "width": 0.258, "depth": 0.142},
		{"y": 0.25, "width": 0.245, "depth": 0.132},
		{"y": 0.32, "width": 0.188, "depth": 0.105},
		{"y": 0.365, "width": 0.092, "depth": 0.078}
	]
	const RADIAL_SEGMENTS := 32
	for ring_index in range(rings.size() - 1):
		var lower: Dictionary = rings[ring_index]
		var upper: Dictionary = rings[ring_index + 1]
		for segment in range(RADIAL_SEGMENTS):
			var next_segment := (segment + 1) % RADIAL_SEGMENTS
			var a := _torso_point(lower, segment, RADIAL_SEGMENTS)
			var b := _torso_point(upper, segment, RADIAL_SEGMENTS)
			var c := _torso_point(upper, next_segment, RADIAL_SEGMENTS)
			var d := _torso_point(lower, next_segment, RADIAL_SEGMENTS)
			_add_triangle(surface, a, b, c)
			_add_triangle(surface, a, c, d)


func _torso_point(ring: Dictionary, segment: int, segment_count: int) -> Vector3:
	var angle := TAU * float(segment) / float(segment_count)
	return Vector3(
		cos(angle) * float(ring["width"]),
		float(ring["y"]),
		sin(angle) * float(ring["depth"])
	)


func _append_sleeve_shell(surface: SurfaceTool, side: float) -> void:
	# Short sleeves angle very slightly down from the shoulder and remain open
	# at the cuff. They overlap the torso shell to avoid visible shoulder gaps.
	const LONGITUDINAL_SEGMENTS := 6
	const RADIAL_SEGMENTS := 20
	const SHOULDER_X := 0.185
	const SLEEVE_LENGTH := 0.465
	for length_index in range(LONGITUDINAL_SEGMENTS - 1):
		var t := float(length_index) / float(LONGITUDINAL_SEGMENTS - 1)
		var next_t := float(length_index + 1) / float(LONGITUDINAL_SEGMENTS - 1)
		for segment in range(RADIAL_SEGMENTS):
			var next_segment := (segment + 1) % RADIAL_SEGMENTS
			var a := _sleeve_point(side, t, segment, RADIAL_SEGMENTS, SHOULDER_X, SLEEVE_LENGTH)
			var b := _sleeve_point(side, next_t, segment, RADIAL_SEGMENTS, SHOULDER_X, SLEEVE_LENGTH)
			var c := _sleeve_point(side, next_t, next_segment, RADIAL_SEGMENTS, SHOULDER_X, SLEEVE_LENGTH)
			var d := _sleeve_point(side, t, next_segment, RADIAL_SEGMENTS, SHOULDER_X, SLEEVE_LENGTH)
			if side > 0.0:
				_add_triangle(surface, a, d, c)
				_add_triangle(surface, a, c, b)
			else:
				_add_triangle(surface, a, c, d)
				_add_triangle(surface, a, b, c)


func _sleeve_point(
	side: float,
	progress: float,
	segment: int,
	segment_count: int,
	shoulder_x: float,
	sleeve_length: float
) -> Vector3:
	var angle := TAU * float(segment) / float(segment_count)
	var sleeve_radius_y := lerpf(0.142, 0.116, progress)
	var sleeve_radius_z := lerpf(0.132, 0.112, progress)
	var x := side * (shoulder_x + sleeve_length * progress)
	var center_y := lerpf(0.245, 0.205, progress)
	return Vector3(
		x,
		center_y + cos(angle) * sleeve_radius_y,
		sin(angle) * sleeve_radius_z
	)


func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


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
