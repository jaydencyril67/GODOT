extends Node3D
## Step 2 Clothing Factory: refined raw T-shirt panels with UV-ready topology.
## Fabric thickness, collar construction, seams, texturing and character fitting
## are intentionally deferred to their own stages.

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
	surface.index()
	surface.generate_normals()

	var shirt_mesh := surface.commit()
	if shirt_mesh == null or shirt_mesh.get_surface_count() == 0:
		push_error("[ClothingFactory] The refined raw T-shirt mesh could not be generated.")
		return

	var cloth_material := StandardMaterial3D.new()
	cloth_material.albedo_color = Color.WHITE
	cloth_material.roughness = 0.96
	cloth_material.metallic = 0.0
	cloth_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var shirt := MeshInstance3D.new()
	shirt.name = "RawWhiteTShirtMesh"
	shirt.mesh = shirt_mesh
	shirt.position = Vector3.ZERO
	shirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shirt.material_override = cloth_material
	add_child(shirt)


func _append_torso_shell(surface: SurfaceTool) -> void:
	# Closely spaced cross-sections create a smoother waist-to-chest profile.
	# The upper and lower boundary loops remain open for later collar/hem work.
	var rings: Array[Dictionary] = [
		{"y": -0.490, "width": 0.222, "depth": 0.124},
		{"y": -0.445, "width": 0.224, "depth": 0.126},
		{"y": -0.355, "width": 0.229, "depth": 0.129},
		{"y": -0.225, "width": 0.238, "depth": 0.134},
		{"y": -0.075, "width": 0.249, "depth": 0.139},
		{"y": 0.075, "width": 0.256, "depth": 0.141},
		{"y": 0.185, "width": 0.251, "depth": 0.137},
		{"y": 0.255, "width": 0.235, "depth": 0.128},
		{"y": 0.305, "width": 0.205, "depth": 0.114},
		{"y": 0.342, "width": 0.155, "depth": 0.096},
		{"y": 0.365, "width": 0.105, "depth": 0.080}
	]
	var radial_segments := 48
	for ring_index in range(rings.size() - 1):
		var lower: Dictionary = rings[ring_index]
		var upper: Dictionary = rings[ring_index + 1]
		var lower_v := float(ring_index) / float(rings.size() - 1)
		var upper_v := float(ring_index + 1) / float(rings.size() - 1)
		for segment in range(radial_segments):
			var next_segment := (segment + 1) % radial_segments
			var u0 := float(segment) / float(radial_segments)
			var u1 := float(segment + 1) / float(radial_segments)
			var a := _torso_point(lower, segment, radial_segments)
			var b := _torso_point(upper, segment, radial_segments)
			var c := _torso_point(upper, next_segment, radial_segments)
			var d := _torso_point(lower, next_segment, radial_segments)
			_add_triangle(surface, a, b, c, Vector2(u0, lower_v), Vector2(u0, upper_v), Vector2(u1, upper_v))
			_add_triangle(surface, a, c, d, Vector2(u0, lower_v), Vector2(u1, upper_v), Vector2(u1, lower_v))


func _torso_point(ring: Dictionary, segment: int, segment_count: int) -> Vector3:
	var angle := TAU * float(segment) / float(segment_count)
	var width := float(ring["width"])
	var depth := float(ring["depth"])
	# A very subtle front/back profile keeps the shell from reading as a perfect tube.
	var front_profile := 1.0 + 0.025 * maxf(0.0, -sin(angle))
	var x := cos(angle) * width
	var z := sin(angle) * depth * front_profile
	return Vector3(x, float(ring["y"]), z)


func _append_sleeve_shell(surface: SurfaceTool, side: float) -> void:
	# The sleeves use evenly spaced quad strips. Their inner ends overlap the
	# shoulder shell, avoiding visible holes while keeping a distinct sleeve panel.
	var longitudinal_segments := 10
	var radial_segments := 32
	var shoulder_x := 0.188
	var sleeve_length := 0.482
	for length_index in range(longitudinal_segments - 1):
		var t := float(length_index) / float(longitudinal_segments - 1)
		var next_t := float(length_index + 1) / float(longitudinal_segments - 1)
		for segment in range(radial_segments):
			var next_segment := (segment + 1) % radial_segments
			var a := _sleeve_point(side, t, segment, radial_segments, shoulder_x, sleeve_length)
			var b := _sleeve_point(side, next_t, segment, radial_segments, shoulder_x, sleeve_length)
			var c := _sleeve_point(side, next_t, next_segment, radial_segments, shoulder_x, sleeve_length)
			var d := _sleeve_point(side, t, next_segment, radial_segments, shoulder_x, sleeve_length)
			var uv_a := Vector2(t, float(segment) / float(radial_segments))
			var uv_b := Vector2(next_t, float(segment) / float(radial_segments))
			var uv_c := Vector2(next_t, float(segment + 1) / float(radial_segments))
			var uv_d := Vector2(t, float(segment + 1) / float(radial_segments))
			if side > 0.0:
				_add_triangle(surface, a, d, c, uv_a, uv_d, uv_c)
				_add_triangle(surface, a, c, b, uv_a, uv_c, uv_b)
			else:
				_add_triangle(surface, a, c, d, uv_a, uv_c, uv_d)
				_add_triangle(surface, a, b, c, uv_a, uv_b, uv_c)


func _sleeve_point(
	side: float,
	progress: float,
	segment: int,
	segment_count: int,
	shoulder_x: float,
	sleeve_length: float
) -> Vector3:
	var angle := TAU * float(segment) / float(segment_count)
	# The sleeve tapers gently toward the cuff instead of staying cylindrical.
	var sleeve_radius_y := lerpf(0.132, 0.108, progress)
	var sleeve_radius_z := lerpf(0.124, 0.105, progress)
	var x := side * (shoulder_x + sleeve_length * progress)
	var center_y := lerpf(0.236, 0.198, progress)
	return Vector3(
		x,
		center_y + cos(angle) * sleeve_radius_y,
		sin(angle) * sleeve_radius_z
	)


func _add_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2
) -> void:
	surface.set_uv(uv_a)
	surface.add_vertex(a)
	surface.set_uv(uv_b)
	surface.add_vertex(b)
	surface.set_uv(uv_c)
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
