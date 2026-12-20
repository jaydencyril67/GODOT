extends MeshInstance3D

# One flat indexed grid carries the complete asphalt colour finish.
# No height displacement, albedo texture, decals, or per-frame material work.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GRID_COLUMNS := 128
const GRID_ROWS := 104

var _ground_built := false


func _ready() -> void:
	set_meta("ground_surface_type", "asphalt")
	set_meta("ground_surface_style", "flat_multicolour_dark_charcoal_asphalt_vertex_gradients")
	set_meta("ground_render_strategy", "single_flat_indexed_vertex_colour_mesh")
	set_meta("ground_uses_texture", false)


func ensure_mesh_built() -> void:
	if _ground_built:
		return
	_build_flat_ground()
	_ground_built = true


func _build_flat_ground() -> void:
	var broad_noise := _make_noise(7103, 0.0045, 3)
	var medium_noise := _make_noise(8101, 0.018, 2)
	var patch_noise := _make_noise(9109, 0.052, 2)
	var aggregate_noise := _make_noise(10111, 0.14, 1)
	var micro_noise := _make_noise(11117, 0.31, 1)

	var vertex_count := (GRID_COLUMNS + 1) * (GRID_ROWS + 1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	vertices.resize(vertex_count)
	normals.resize(vertex_count)
	colours.resize(vertex_count)
	uvs.resize(vertex_count)

	for row in range(GRID_ROWS + 1):
		var v := float(row) / float(GRID_ROWS)
		var world_z := (v - 0.5) * WORLD_DEPTH
		for column in range(GRID_COLUMNS + 1):
			var u := float(column) / float(GRID_COLUMNS)
			var world_x := (u - 0.5) * WORLD_WIDTH
			var index := row * (GRID_COLUMNS + 1) + column
			vertices[index] = Vector3(world_x, 0.0, world_z)
			normals[index] = Vector3.UP
			uvs[index] = Vector2(u, v)
			colours[index] = _sample_asphalt_colour(
				world_x,
				world_z,
				broad_noise,
				medium_noise,
				patch_noise,
				aggregate_noise,
				micro_noise
			)

	var indices := PackedInt32Array()
	indices.resize(GRID_COLUMNS * GRID_ROWS * 6)
	var write_index := 0
	for row in range(GRID_ROWS):
		for column in range(GRID_COLUMNS):
			var top_left := row * (GRID_COLUMNS + 1) + column
			var top_right := top_left + 1
			var bottom_left := top_left + GRID_COLUMNS + 1
			var bottom_right := bottom_left + 1
			# Clockwise winding from above gives upward-facing, perfectly flat triangles.
			indices[write_index] = top_left
			indices[write_index + 1] = bottom_left
			indices[write_index + 2] = top_right
			indices[write_index + 3] = top_right
			indices[write_index + 4] = bottom_left
			indices[write_index + 5] = bottom_right
			write_index += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var ground_mesh := ArrayMesh.new()
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = ground_mesh

	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color.WHITE
	ground_material.vertex_color_use_as_albedo = true
	ground_material.roughness = 1.0
	ground_material.metallic = 0.0
	ground_material.metallic_specular = 0.0
	ground_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = ground_material

	set_meta("ground_grid_dimensions", Vector2i(GRID_COLUMNS + 1, GRID_ROWS + 1))
	set_meta("ground_vertex_count", vertex_count)
	set_meta("ground_triangle_count", GRID_COLUMNS * GRID_ROWS * 2)


func _make_noise(seed_value: int, frequency_value: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = frequency_value
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.48
	return noise


func _sample_asphalt_colour(
	world_x: float,
	world_z: float,
	broad_noise: FastNoiseLite,
	medium_noise: FastNoiseLite,
	patch_noise: FastNoiseLite,
	aggregate_noise: FastNoiseLite,
	micro_noise: FastNoiseLite
) -> Color:
	var broad := broad_noise.get_noise_2d(world_x, world_z)
	var medium := medium_noise.get_noise_2d(world_x, world_z)
	var patches := patch_noise.get_noise_2d(world_x, world_z)
	var aggregate := aggregate_noise.get_noise_2d(world_x, world_z)
	var micro := micro_noise.get_noise_2d(world_x, world_z)

	# Layer near-black binder, cool graphite and muted warm charcoal gradients.
	var asphalt_signal := broad * 0.58 + medium * 0.42
	var colour := Color("#07090C").lerp(
		Color("#171C21"),
		_smooth_mask(asphalt_signal, -0.62, 0.62)
	)
	colour = colour.lerp(
		Color("#30383D"),
		_smooth_mask(broad * 0.34 + medium * 0.66, 0.12, 0.86) * 0.34
	)
	colour = colour.lerp(
		Color("#414640"),
		_smooth_mask(medium * 0.68 + patches * 0.32, 0.46, 0.96) * 0.16
	)

	# Dark binder patches, scattered mineral-grey flecks and restrained warm grit.
	var stain_signal := broad * 0.38 + patches * 0.62
	colour = colour.lerp(
		Color("#020405"),
		_smooth_mask(-stain_signal, 0.28, 0.84) * 0.24
	)
	var mineral_signal := aggregate * 0.58 + micro * 0.42
	var mineral_spots := _smooth_mask(mineral_signal, 0.56, 0.94) * 0.26
	var fine_stone := _smooth_mask(micro, 0.82, 0.99) * 0.16
	colour = colour.lerp(Color("#9A9E98"), clampf(mineral_spots + fine_stone, 0.0, 0.34))
	var warm_grit := _smooth_mask(micro * 0.72 + patches * 0.28, 0.68, 0.96) * 0.10
	colour = colour.lerp(Color("#685A45"), warm_grit)
	var cool_grit := _smooth_mask(aggregate * 0.66 - micro * 0.34, 0.70, 0.98) * 0.10
	colour = colour.lerp(Color("#89949A"), cool_grit)

	# Very subtle wandering wear lines keep the surface from reading as a flat fill.
	var dark_line_phase := world_x * 0.014 + world_z * 0.003 + broad * 0.75 + medium * 0.24
	var dark_line_distance := absf(sin(TAU * dark_line_phase))
	var dark_line := (1.0 - _smooth_mask(dark_line_distance, 0.018, 0.085)) * 0.075
	colour = colour.lerp(Color("#010203"), dark_line)
	var pale_line_phase := world_z * 0.011 - world_x * 0.002 + broad * 0.62 - medium * 0.20
	var pale_line_distance := absf(sin(TAU * pale_line_phase))
	var pale_line := (1.0 - _smooth_mask(pale_line_distance, 0.022, 0.092)) * 0.045
	colour = colour.lerp(Color("#929791"), pale_line)
	return colour


func _smooth_mask(value: float, low: float, high: float) -> float:
	var amount := clampf((value - low) / maxf(high - low, 0.0001), 0.0, 1.0)
	return amount * amount * (3.0 - 2.0 * amount)
