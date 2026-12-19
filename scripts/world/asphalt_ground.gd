extends MeshInstance3D

# Asphalt uses the same construction as the World green ground:
# one perfectly flat PlaneMesh and one compact, layered mipmapped texture.
# The texture is generated once on first selection and then reused.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GROUND_TEXTURE_SIZE := 256
const GROUND_TEXTURE_REPEAT_METRES := 18.0

var _ground_built := false


func _ready() -> void:
	set_meta("ground_surface_type", "asphalt")
	set_meta("ground_surface_style", "flat_multicolour_charcoal_asphalt_soil_mineral_spots_and_wear_marks")
	set_meta("ground_render_strategy", "single_flat_plane_shared_256px_mipmapped_texture")


func ensure_mesh_built() -> void:
	if _ground_built:
		return
	_build_flat_ground()
	_ground_built = true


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

	set_meta("ground_texture_repeat_metres", GROUND_TEXTURE_REPEAT_METRES)
	set_meta("ground_texture_size", GROUND_TEXTURE_SIZE)


func _create_ground_image() -> Image:
	var image := Image.create(
		GROUND_TEXTURE_SIZE,
		GROUND_TEXTURE_SIZE,
		false,
		Image.FORMAT_RGBA8
	)
	# Match the green ground's seamless, deterministic multi-scale texture
	# structure: broad fields, medium stains, patches, aggregate and micrograin.
	var broad_grid := _make_periodic_noise_grid(8, 7103)
	var medium_grid := _make_periodic_noise_grid(24, 8101)
	var patch_grid := _make_periodic_noise_grid(64, 9109)
	var aggregate_grid := _make_periodic_noise_grid(128, 10111)
	var micro_grid := _make_periodic_noise_grid(256, 11117)

	for y in range(GROUND_TEXTURE_SIZE):
		var v := float(y) / float(GROUND_TEXTURE_SIZE)
		for x in range(GROUND_TEXTURE_SIZE):
			var u := float(x) / float(GROUND_TEXTURE_SIZE)
			var broad := _sample_periodic_noise_grid(broad_grid, 8, x, y)
			var medium := _sample_periodic_noise_grid(medium_grid, 24, x, y)
			var patches := _sample_periodic_noise_grid(patch_grid, 64, x, y)
			var aggregate := _sample_periodic_noise_grid(aggregate_grid, 128, x, y)
			var micro := _sample_periodic_noise_grid(micro_grid, 256, x, y)

			# Layer near-black bitumen, cool graphite and muted mineral-grey tones.
			var asphalt_signal := broad * 0.58 + medium * 0.42
			var colour := Color("#080B0E").lerp(
				Color("#171C20"),
				_soft_mask(asphalt_signal, -0.62, 0.62)
			)
			colour = colour.lerp(
				Color("#30383E"),
				_soft_mask(broad * 0.34 + medium * 0.66, 0.12, 0.86) * 0.34
			)
			colour = colour.lerp(
				Color("#454943"),
				_soft_mask(medium * 0.68 + broad * 0.32, 0.48, 0.96) * 0.17
			)

			# Irregular oil-darkened and dusty patches, not a uniform grey overlay.
			var stain_signal := broad * 0.38 + patches * 0.62
			var dirty_mask := _soft_mask(stain_signal, 0.20, 0.82) * 0.34
			var dusty_mask := _soft_mask(-(medium * 0.52 + patches * 0.48), 0.26, 0.84) * 0.15
			colour = colour.lerp(Color("#30291F"), dirty_mask * 0.48)
			colour = colour.lerp(Color("#77786F"), dusty_mask * 0.36)
			colour = colour.lerp(Color("#030506"), _soft_mask(-patches, 0.42, 0.90) * 0.26)

			# Pale aggregate chips and scattered whitish mineral flecks.
			var mineral_signal := aggregate * 0.58 + micro * 0.42
			var mineral_spots := _soft_mask(mineral_signal, 0.66, 0.97) * 0.34
			var fine_stone := _soft_mask(micro, 0.88, 0.995) * 0.24
			colour = colour.lerp(Color("#A2A49E"), clampf(mineral_spots + fine_stone, 0.0, 0.48))

			# Broken, wandering dark cracks and pale abrasion/wheel-wear lines.
			var dark_line_phase := u * 17.0 + v * 2.1 + broad * 1.55 + medium * 0.62
			var dark_line_distance := absf(sin(TAU * dark_line_phase))
			var dark_line_breakup := _soft_mask(aggregate + medium * 0.18, -0.34, 0.72)
			var dark_line := (1.0 - _soft_mask(dark_line_distance, 0.012, 0.060)) * dark_line_breakup * 0.15
			colour = colour.lerp(Color("#020304"), dark_line)

			var pale_line_phase := v * 12.0 - u * 1.85 + broad * 1.22 - medium * 0.48
			var pale_line_distance := absf(sin(TAU * pale_line_phase))
			var pale_line_breakup := _soft_mask(aggregate - medium * 0.14, -0.24, 0.74)
			var pale_line := (1.0 - _soft_mask(pale_line_distance, 0.018, 0.066)) * pale_line_breakup * 0.085
			colour = colour.lerp(Color("#969A94"), pale_line)

			# Fine scattered black binder, brown grit and cool mineral speckling.
			var black_flecks := _soft_mask(-micro, 0.82, 0.99) * 0.18
			colour = colour.lerp(Color("#010203"), black_flecks)
			var warm_grit := _soft_mask(micro * 0.72 + patches * 0.28, 0.70, 0.97) * 0.13
			colour = colour.lerp(Color("#695A43"), warm_grit)
			var cool_grit := _soft_mask(aggregate * 0.66 - micro * 0.34, 0.72, 0.98) * 0.10
			colour = colour.lerp(Color("#89949A"), cool_grit)

			image.set_pixel(x, y, colour)

	image.generate_mipmaps()
	return image


func _make_periodic_noise_grid(grid_cells: int, seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(grid_cells * grid_cells)
	for y in range(grid_cells):
		for x in range(grid_cells):
			# Same wrapped integer hash as the green ground, for seamless tiling.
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
