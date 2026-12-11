extends Node3D

const FabricMaterialLibrary = preload("res://scripts/world/fabric_material_library.gd")
## Step 3 Clothing Factory: a white T-shirt with fabric thickness and finished construction.
## Textures, character fitting, rigging and production garment variants remain later stages.

signal back_requested

const FABRIC_THICKNESS := 0.006
const TORSO_RADIAL_SEGMENTS := 48
const SLEEVE_RADIAL_SEGMENTS := 32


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

	var torso_rings := _get_torso_rings()
	_append_ringed_shell(surface, torso_rings, TORSO_RADIAL_SEGMENTS, 0.0, false, 1.0)
	_append_ringed_shell(surface, torso_rings, TORSO_RADIAL_SEGMENTS, FABRIC_THICKNESS, true, 1.0)
	_append_torso_edge_return(surface, torso_rings[0], 0.0)
	_append_torso_edge_return(surface, torso_rings[torso_rings.size() - 1], 1.0)

	_append_sleeve_construction(surface, -1.0)
	_append_sleeve_construction(surface, 1.0)
	_append_collar_construction(surface)
	_append_lower_hem_construction(surface)
	_append_sleeve_cuff_details(surface, -1.0)
	_append_sleeve_cuff_details(surface, 1.0)

	surface.index()
	surface.generate_normals()
	surface.generate_tangents()

	var shirt_mesh := surface.commit()
	if shirt_mesh == null or shirt_mesh.get_surface_count() == 0:
		push_error("[ClothingFactory] The constructed raw T-shirt mesh could not be generated.")
		return

	var cloth_material := FabricMaterialLibrary.create_cotton_material()
	if cloth_material == null or cloth_material.albedo_texture == null or cloth_material.normal_texture == null or cloth_material.roughness_texture == null:
		push_error("[ClothingFactory] The procedural cotton material could not create all required texture maps.")
		return

	var shirt := MeshInstance3D.new()
	shirt.name = "RawWhiteTShirtMesh"
	shirt.mesh = shirt_mesh
	shirt.position = Vector3.ZERO
	shirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shirt.material_override = cloth_material
	shirt.set_meta("fabric_thickness_m", FABRIC_THICKNESS)
	shirt.set_meta("fabric_material_type", "procedural_cotton_plain_weave")
	shirt.set_meta("fabric_texture_size", FabricMaterialLibrary.TEXTURE_SIZE)
	shirt.set_meta("fabric_uv_tile_scale", FabricMaterialLibrary.UV_TILE_SCALE)
	shirt.set_meta("constructed_features", PackedStringArray([
		"fabric_inner_surface",
		"closed_edge_returns",
		"crew_neck_collar",
		"finished_lower_hem",
		"finished_sleeve_cuffs",
		"raised_seam_details",
		"subtle_drape_folds"
	]))
	add_child(shirt)


func _get_torso_rings() -> Array[Dictionary]:
	return [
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


func _append_ringed_shell(
	surface: SurfaceTool,
	rings: Array[Dictionary],
	radial_segments: int,
	inset: float,
	reverse_winding: bool,
	fold_strength: float
) -> void:
	for ring_index in range(rings.size() - 1):
		var lower: Dictionary = rings[ring_index]
		var upper: Dictionary = rings[ring_index + 1]
		var lower_v := float(ring_index) / float(rings.size() - 1)
		var upper_v := float(ring_index + 1) / float(rings.size() - 1)
		for segment in range(radial_segments):
			var next_segment := (segment + 1) % radial_segments
			var u0 := float(segment) / float(radial_segments)
			var u1 := float(segment + 1) / float(radial_segments)
			var a := _torso_point(lower, segment, radial_segments, inset, fold_strength)
			var b := _torso_point(upper, segment, radial_segments, inset, fold_strength)
			var c := _torso_point(upper, next_segment, radial_segments, inset, fold_strength)
			var d := _torso_point(lower, next_segment, radial_segments, inset, fold_strength)
			if reverse_winding:
				_add_triangle(surface, a, c, b, Vector2(u0, lower_v), Vector2(u1, upper_v), Vector2(u0, upper_v))
				_add_triangle(surface, a, d, c, Vector2(u0, lower_v), Vector2(u1, lower_v), Vector2(u1, upper_v))
			else:
				_add_triangle(surface, a, b, c, Vector2(u0, lower_v), Vector2(u0, upper_v), Vector2(u1, upper_v))
				_add_triangle(surface, a, c, d, Vector2(u0, lower_v), Vector2(u1, upper_v), Vector2(u1, lower_v))


func _torso_point(
	ring: Dictionary,
	segment: int,
	segment_count: int,
	inset: float,
	fold_strength: float
) -> Vector3:
	var angle := TAU * float(segment) / float(segment_count)
	var y := float(ring["y"])
	var fold_envelope := clampf(1.0 - absf(y + 0.22) / 0.44, 0.0, 1.0)
	var fold_wave := sin(angle * 7.0 + y * 18.0) * 0.0011
	fold_wave += sin(angle * 13.0 - y * 11.0) * 0.00045
	var fold := fold_wave * fold_envelope * fold_strength
	var width := maxf(0.01, float(ring["width"]) - inset + fold)
	var depth := maxf(0.01, float(ring["depth"]) - inset + fold * 0.72)
	var front_profile := 1.0 + 0.025 * maxf(0.0, -sin(angle))
	return Vector3(
		cos(angle) * width,
		y,
		sin(angle) * depth * front_profile
	)


func _append_torso_edge_return(surface: SurfaceTool, ring: Dictionary, uv_v: float) -> void:
	for segment in range(TORSO_RADIAL_SEGMENTS):
		var next_segment := (segment + 1) % TORSO_RADIAL_SEGMENTS
		var u0 := float(segment) / float(TORSO_RADIAL_SEGMENTS)
		var u1 := float(segment + 1) / float(TORSO_RADIAL_SEGMENTS)
		var outer_a := _torso_point(ring, segment, TORSO_RADIAL_SEGMENTS, 0.0, 1.0)
		var outer_b := _torso_point(ring, next_segment, TORSO_RADIAL_SEGMENTS, 0.0, 1.0)
		var inner_a := _torso_point(ring, segment, TORSO_RADIAL_SEGMENTS, FABRIC_THICKNESS, 1.0)
		var inner_b := _torso_point(ring, next_segment, TORSO_RADIAL_SEGMENTS, FABRIC_THICKNESS, 1.0)
		_add_triangle(surface, outer_a, inner_a, inner_b, Vector2(u0, uv_v), Vector2(u0, uv_v), Vector2(u1, uv_v))
		_add_triangle(surface, outer_a, inner_b, outer_b, Vector2(u0, uv_v), Vector2(u1, uv_v), Vector2(u1, uv_v))


func _append_sleeve_construction(surface: SurfaceTool, side: float) -> void:
	_append_sleeve_surface(surface, side, 0.0, false)
	_append_sleeve_surface(surface, side, FABRIC_THICKNESS, true)
	_append_sleeve_edge_return(surface, side, 0.0)
	_append_sleeve_edge_return(surface, side, 1.0)


func _append_sleeve_surface(surface: SurfaceTool, side: float, inset: float, reverse_winding: bool) -> void:
	var longitudinal_segments := 12
	for length_index in range(longitudinal_segments - 1):
		var t := float(length_index) / float(longitudinal_segments - 1)
		var next_t := float(length_index + 1) / float(longitudinal_segments - 1)
		for segment in range(SLEEVE_RADIAL_SEGMENTS):
			var next_segment := (segment + 1) % SLEEVE_RADIAL_SEGMENTS
			var a := _sleeve_point(side, t, segment, inset)
			var b := _sleeve_point(side, next_t, segment, inset)
			var c := _sleeve_point(side, next_t, next_segment, inset)
			var d := _sleeve_point(side, t, next_segment, inset)
			var uv_a := Vector2(t, float(segment) / float(SLEEVE_RADIAL_SEGMENTS))
			var uv_b := Vector2(next_t, float(segment) / float(SLEEVE_RADIAL_SEGMENTS))
			var uv_c := Vector2(next_t, float(segment + 1) / float(SLEEVE_RADIAL_SEGMENTS))
			var uv_d := Vector2(t, float(segment + 1) / float(SLEEVE_RADIAL_SEGMENTS))
			if (side > 0.0) != reverse_winding:
				_add_triangle(surface, a, d, c, uv_a, uv_d, uv_c)
				_add_triangle(surface, a, c, b, uv_a, uv_c, uv_b)
			else:
				_add_triangle(surface, a, c, d, uv_a, uv_c, uv_d)
				_add_triangle(surface, a, b, c, uv_a, uv_b, uv_c)


func _sleeve_point(side: float, progress: float, segment: int, inset: float) -> Vector3:
	var angle := TAU * float(segment) / float(SLEEVE_RADIAL_SEGMENTS)
	var wrinkle := sin(progress * PI * 5.0 + angle * 4.0) * 0.0010 * progress
	var sleeve_radius_y := lerpf(0.132, 0.108, progress) - inset + wrinkle
	var sleeve_radius_z := lerpf(0.124, 0.105, progress) - inset + wrinkle
	var shoulder_x := 0.188
	var sleeve_length := 0.482
	var x := side * (shoulder_x + sleeve_length * progress)
	var center_y := lerpf(0.236, 0.198, progress)
	return Vector3(
		x,
		center_y + cos(angle) * sleeve_radius_y,
		sin(angle) * sleeve_radius_z
	)


func _append_sleeve_edge_return(surface: SurfaceTool, side: float, progress: float) -> void:
	for segment in range(SLEEVE_RADIAL_SEGMENTS):
		var next_segment := (segment + 1) % SLEEVE_RADIAL_SEGMENTS
		var u0 := float(segment) / float(SLEEVE_RADIAL_SEGMENTS)
		var u1 := float(segment + 1) / float(SLEEVE_RADIAL_SEGMENTS)
		var outer_a := _sleeve_point(side, progress, segment, 0.0)
		var outer_b := _sleeve_point(side, progress, next_segment, 0.0)
		var inner_a := _sleeve_point(side, progress, segment, FABRIC_THICKNESS)
		var inner_b := _sleeve_point(side, progress, next_segment, FABRIC_THICKNESS)
		_add_triangle(surface, outer_a, inner_a, inner_b, Vector2(progress, u0), Vector2(progress, u0), Vector2(progress, u1))
		_add_triangle(surface, outer_a, inner_b, outer_b, Vector2(progress, u0), Vector2(progress, u1), Vector2(progress, u1))


func _append_collar_construction(surface: SurfaceTool) -> void:
	var collar_rings: Array[Dictionary] = [
		{"y": 0.365, "width": 0.105, "depth": 0.080},
		{"y": 0.372, "width": 0.104, "depth": 0.079},
		{"y": 0.385, "width": 0.101, "depth": 0.077},
		{"y": 0.394, "width": 0.098, "depth": 0.075}
	]
	_append_ringed_shell(surface, collar_rings, TORSO_RADIAL_SEGMENTS, 0.0, false, 0.0)
	_append_ringed_shell(surface, collar_rings, TORSO_RADIAL_SEGMENTS, FABRIC_THICKNESS, true, 0.0)
	_append_torso_edge_return(surface, collar_rings[collar_rings.size() - 1], 1.0)


func _append_lower_hem_construction(surface: SurfaceTool) -> void:
	# A narrow, slightly proud fold-over band gives the raw shell a finished hem.
	var hem_rings: Array[Dictionary] = [
		{"y": -0.495, "width": 0.225, "depth": 0.127},
		{"y": -0.489, "width": 0.227, "depth": 0.129},
		{"y": -0.466, "width": 0.227, "depth": 0.129},
		{"y": -0.456, "width": 0.225, "depth": 0.127}
	]
	_append_ringed_shell(surface, hem_rings, TORSO_RADIAL_SEGMENTS, 0.0, false, 0.25)


func _append_sleeve_cuff_details(surface: SurfaceTool, side: float) -> void:
	# A fine raised cuff fold and a second narrow ridge read as a stitched finish.
	var sleeve_progresses := [0.885, 0.905, 0.965, 0.985]
	_append_sleeve_cuff_band(surface, side, sleeve_progresses)


func _get_sleeve_profile(progress: float) -> Dictionary:
	return {
		"center_y": lerpf(0.236, 0.198, progress),
		"radius_y": lerpf(0.132, 0.108, progress),
		"radius_z": lerpf(0.124, 0.105, progress)
	}


func _append_sleeve_cuff_band(surface: SurfaceTool, side: float, progresses: Array) -> void:
	for band_index in range(progresses.size() - 1):
		var progress_a := float(progresses[band_index])
		var progress_b := float(progresses[band_index + 1])
		for segment in range(SLEEVE_RADIAL_SEGMENTS):
			var next_segment := (segment + 1) % SLEEVE_RADIAL_SEGMENTS
			var a := _sleeve_band_point(side, progress_a, segment)
			var b := _sleeve_band_point(side, progress_b, segment)
			var c := _sleeve_band_point(side, progress_b, next_segment)
			var d := _sleeve_band_point(side, progress_a, next_segment)
			var uv_a := Vector2(progress_a, float(segment) / float(SLEEVE_RADIAL_SEGMENTS))
			var uv_b := Vector2(progress_b, float(segment) / float(SLEEVE_RADIAL_SEGMENTS))
			var uv_c := Vector2(progress_b, float(segment + 1) / float(SLEEVE_RADIAL_SEGMENTS))
			var uv_d := Vector2(progress_a, float(segment + 1) / float(SLEEVE_RADIAL_SEGMENTS))
			if side > 0.0:
				_add_triangle(surface, a, d, c, uv_a, uv_d, uv_c)
				_add_triangle(surface, a, c, b, uv_a, uv_c, uv_b)
			else:
				_add_triangle(surface, a, c, d, uv_a, uv_c, uv_d)
				_add_triangle(surface, a, b, c, uv_a, uv_b, uv_c)


func _sleeve_band_point(side: float, progress: float, segment: int) -> Vector3:
	var angle := TAU * float(segment) / float(SLEEVE_RADIAL_SEGMENTS)
	var profile := _get_sleeve_profile(progress)
	var radius_y := float(profile["radius_y"]) + 0.002
	var radius_z := float(profile["radius_z"]) + 0.002
	var center_y := float(profile["center_y"])
	var x := side * (0.188 + 0.482 * progress)
	return Vector3(x, center_y + cos(angle) * radius_y, sin(angle) * radius_z)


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
