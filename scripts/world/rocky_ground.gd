extends MeshInstance3D

# The World green ground is one perfectly flat plane. Its natural colour,
# soil, mineral marks and worn lines live in one prebuilt mipmapped texture.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GROUND_TEXTURE_SIZE := 256
const GROUND_TEXTURE_REPEAT_METRES := 18.0


func _ready() -> void:
	_build_flat_ground()


func _build_flat_ground() -> void:
	var ground_image := _create_ground_image()
	var ground_texture := ImageTexture.create_from_image(ground_image)

	var ground_plane := PlaneMesh.new()
	ground_plane.size = Vector2(WORLD_WIDTH, WORLD_DEPTH)
	ground_plane.subdivide_width = 1
	ground_plane.subdivide_depth = 1
	mesh = ground_plane

	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color.WHITE
	ground_material.albedo_texture = ground_texture
	ground_material.uv1_scale = Vector3(
		WORLD_WIDTH / GROUND_TEXTURE_REPEAT_METRES,
		WORLD_DEPTH / GROUND_TEXTURE_REPEAT_METRES,
		1.0
	)
	ground_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground_material.roughness = 1.0
	ground_material.metallic = 0.0
	ground_material.metallic_specular = 0.0
	ground_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = ground_material

	set_meta("ground_surface_style", "flat_multicolour_green_soil_mineral_spots_and_wear_marks")
	set_meta("ground_render_strategy", "single_flat_plane_shared_256px_mipmapped_texture")
	set_meta("ground_texture_repeat_metres", GROUND_TEXTURE_REPEAT_METRES)


func _create_ground_image() -> Image:
	var image := Image.create(
		GROUND_TEXTURE_SIZE,
		GROUND_TEXTURE_SIZE,
		false,
		Image.FORMAT_RGBA8
	)
	# Periodic fields make the texture repeat cleanly without visible tile seams.
	var broad_grid := _make_periodic_noise_grid(8, 1907)
	var medium_grid := _make_periodic_noise_grid(32, 2917)
	var patch_grid := _make_periodic_noise_grid(64, 3929)
	var aggregate_grid := _make_periodic_noise_grid(128, 4931)
	var micro_grid := _make_periodic_noise_grid(256, 5939)

	for y in range(GROUND_TEXTURE_SIZE):
		var v := float(y) / float(GROUND_TEXTURE_SIZE)
		for x in range(GROUND_TEXTURE_SIZE):
			var u := float(x) / float(GROUND_TEXTURE_SIZE)
			var broad := _sample_periodic_noise_grid(broad_grid, 8, x, y)
			var medium := _sample_periodic_noise_grid(medium_grid, 32, x, y)
			var patches := _sample_periodic_noise_grid(patch_grid, 64, x, y)
			var aggregate := _sample_periodic_noise_grid(aggregate_grid, 128, x, y)
			var micro := _sample_periodic_noise_grid(micro_grid, 256, x, y)

			# Several green families blend across broad and medium natural variation.
			var grass_signal := broad * 0.58 + medium * 0.42
			var colour := Color("#071109").lerp(
				Color("#17391A"),
				_soft_mask(grass_signal, -0.58, 0.58)
			)
			colour = colour.lerp(
				Color("#2B4A29"),
				_soft_mask(broad * 0.32 + medium * 0.68, 0.12, 0.82) * 0.34
			)
			colour = colour.lerp(
				Color("#414B35"),
				_soft_mask(medium * 0.72 + broad * 0.28, 0.46, 0.94) * 0.16
			)

			# Irregular dark earth and brown dirt patches are colour-only details.
			var dirt_signal := broad * 0.42 + patches * 0.58
			var dirt_mask := _soft_mask(dirt_signal, 0.28, 0.84) * 0.42
			var dirt_colour := Color("#342B1E").lerp(
				Color("#5A5140"),
				_soft_mask(aggregate, -0.05, 0.88) * 0.24
			)
			colour = colour.lerp(dirt_colour, dirt_mask)

			var dark_soil := _soft_mask(-(patches * 0.72 + medium * 0.28), 0.30, 0.86) * 0.30
			colour = colour.lerp(Color("#030705"), dark_soil)

			# Whitish mineral dust, pale stone flecks and tiny worn spots.
			var mineral_signal := aggregate * 0.58 + micro * 0.42
			var mineral_spots := _soft_mask(mineral_signal, 0.68, 0.96) * 0.34
			var fine_dust := _soft_mask(micro, 0.88, 0.995) * 0.25
			colour = colour.lerp(
				Color("#A4A99F"),
				clampf(mineral_spots + fine_dust, 0.0, 0.52)
			)

			# Broken, slightly wandering lines resemble worn tracks and fine ground marks.
			var dark_line_phase := u * 15.0 + v * 2.3 + broad * 1.65 + medium * 0.58
			var dark_line_distance := absf(sin(TAU * dark_line_phase))
			var dark_line_breakup := _soft_mask(aggregate + medium * 0.16, -0.38, 0.68)
			var dark_line := (1.0 - _soft_mask(dark_line_distance, 0.012, 0.058)) * dark_line_breakup * 0.12
			colour = colour.lerp(Color("#040805"), dark_line)

			var pale_line_phase := v * 11.0 - u * 1.75 + broad * 1.35 - medium * 0.42
			var pale_line_distance := absf(sin(TAU * pale_line_phase))
			var pale_line_breakup := _soft_mask(aggregate - medium * 0.12, -0.22, 0.72)
			var pale_line := (1.0 - _soft_mask(pale_line_distance, 0.018, 0.064)) * pale_line_breakup * 0.075
			colour = colour.lerp(Color("#858B80"), pale_line)

			# Small dark and earthy flecks keep the surface from looking like a flat colour fill.
			var black_flecks := _soft_mask(-micro, 0.82, 0.99) * 0.16
			colour = colour.lerp(Color("#020403"), black_flecks)
			var earth_flecks := _soft_mask(micro, 0.72, 0.97) * 0.12
			colour = colour.lerp(Color("#65543A"), earth_flecks)

			image.set_pixel(x, y, colour)

	image.generate_mipmaps()
	return image


func _make_periodic_noise_grid(grid_cells: int, seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(grid_cells * grid_cells)
	for y in range(grid_cells):
		for x in range(grid_cells):
			# Deterministic integer hashing with wrapped coordinates for seamless tiling.
			var hash_value := posmod(
				x * 374761393 + y * 668265263 + seed_value * 1442695041,
				2147483647
			)
			hash_value = posmod(hash_value * 48271 + 1, 2147483647)
			hash_value = posmod(hash_value * hash_value + hash_value * 31 + 19, 2147483647)
			values[y * grid_cells + x] = float(hash_value) / 1073741823.5 - 1.0
	return values


func _sample_periodic_noise_grid(
	noise_grid: PackedFloat32Array,
	grid_cells: int,
	pixel_x: int,
	pixel_y: int
) -> float:
	var scaled_x := float(pixel_x) / float(GROUND_TEXTURE_SIZE) * float(grid_cells)
	var scaled_y := float(pixel_y) / float(GROUND_TEXTURE_SIZE) * float(grid_cells)
	var grid_x := floori(scaled_x)
	var grid_y := floori(scaled_y)
	var fraction_x := scaled_x - float(grid_x)
	var fraction_y := scaled_y - float(grid_y)
	var blend_x := fraction_x * fraction_x * (3.0 - 2.0 * fraction_x)
	var blend_y := fraction_y * fraction_y * (3.0 - 2.0 * fraction_y)
	var x0 := posmod(grid_x, grid_cells)
	var x1 := posmod(grid_x + 1, grid_cells)
	var y0 := posmod(grid_y, grid_cells)
	var y1 := posmod(grid_y + 1, grid_cells)
	var top_left := noise_grid[y0 * grid_cells + x0]
	var top_right := noise_grid[y0 * grid_cells + x1]
	var bottom_left := noise_grid[y1 * grid_cells + x0]
	var bottom_right := noise_grid[y1 * grid_cells + x1]
	var top := lerpf(top_left, top_right, blend_x)
	var bottom := lerpf(bottom_left, bottom_right, blend_x)
	return lerpf(top, bottom, blend_y)


func _soft_mask(value: float, low: float, high: float) -> float:
	var amount := clampf((value - low) / maxf(high - low, 0.0001), 0.0, 1.0)
	return amount * amount * (3.0 - 2.0 * amount)
