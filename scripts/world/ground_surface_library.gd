extends RefCounted
## Compact, deterministic plot-ground materials shared by Utilities previews and live plots.

const DESIGNS := [
	{
		"id": "natural_grass",
		"name": "Natural Grass",
		"descriptor": "NATURAL LAWN",
		"description": "The existing maintained grass finish. Restore it instantly without a construction crew.",
		"price": 0,
		"duration_days": 0
	},
	{
		"id": "concrete_ground",
		"name": "Concrete Ground",
		"descriptor": "FINISHED CONCRETE",
		"description": "A medium-grey matte poured-concrete finish with subtle cement mottling and fine aggregate texture.",
		"price": 10000000,
		"duration_days": 60
	},
	{
		"id": "asphalt_ground",
		"name": "Asphalt Ground",
		"descriptor": "DENSE ASPHALT",
		"description": "A dark, compact paved surface laid in passes by the ground-construction machines.",
		"price": 14500000,
		"duration_days": 65
	},
	{
		"id": "interlock_tiles",
		"name": "Interlock Tiles",
		"descriptor": "PATTERNED PAVING",
		"description": "Interlocking concrete pavers arranged in a repeating offset pattern with visible joints.",
		"price": 20000000,
		"duration_days": 70
	}
]

const INTERLOCK_TILE_COLUMNS := 8
const INTERLOCK_TILE_ROWS := 8
const INTERLOCK_REPEAT_X := 26.0
const INTERLOCK_REPEAT_Y := 29.0
const CONCRETE_REPEAT_X := 32.0
const CONCRETE_REPEAT_Y := 24.0
const ASPHALT_REPEAT_METRES := 3.0
const ASPHALT_TEXTURE_SIZE := 256
const ASPHALT_SURFACE_STYLE := "tileable_bitumen_with_fine_mineral_aggregate"
const CONCRETE_SURFACE_STYLE := "matte_cast_concrete_fine_aggregate"
const CONCRETE_RENDER_STRATEGY := "single_plane_shared_mipmapped_texture"

# One low-resolution material/texture per finish is shared by all campus plots.
static var _material_cache: Dictionary = {}

static func get_designs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for design in DESIGNS:
		result.append(design.duplicate(true))
	return result


static func get_design(design_id: String) -> Dictionary:
	for design in DESIGNS:
		if str(design.get("id", "")) == design_id:
			return design.duplicate(true)
	return {}


static func is_valid_ground(ground_id: String) -> bool:
	return not get_design(ground_id).is_empty()


static func get_uv1_scale(ground_id: String) -> Vector3:
	if ground_id == "asphalt_ground":
		# Repeat the shared fine-aggregate asphalt tile at a consistent real-world scale.
		return Vector3(88.0 / ASPHALT_REPEAT_METRES, 138.0 / ASPHALT_REPEAT_METRES, 1.0)
	if ground_id == "interlock_tiles":
		return Vector3(INTERLOCK_REPEAT_X, INTERLOCK_REPEAT_Y, 1.0)
	if ground_id == "concrete_ground":
		# Repeat a seamless fine-grain cement texture at roughly 5.9 m x 5.75 m.
		return Vector3(CONCRETE_REPEAT_X, CONCRETE_REPEAT_Y, 1.0)
	return Vector3.ONE


static func _make_periodic_noise_grid(grid_cells: int, seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(grid_cells * grid_cells)
	for y in range(grid_cells):
		for x in range(grid_cells):
			# Integer hashing is deterministic and wraps exactly at the tile edge.
			var hash_value := posmod(
				x * 374761393 + y * 668265263 + seed_value * 1442695041,
				2147483647
			)
			hash_value = posmod(hash_value * 48271 + 1, 2147483647)
			# Quadratic mixing breaks directional patterns in the coordinate hash.
			# The products remain within signed 64-bit range before modulo reduction.
			hash_value = posmod(hash_value * hash_value + hash_value * 31 + 19, 2147483647)
			values[y * grid_cells + x] = float(hash_value) / 1073741823.5 - 1.0
	return values


static func _sample_periodic_noise_grid(
	noise_grid: PackedFloat32Array,
	grid_cells: int,
	pixel_x: int,
	pixel_y: int,
	image_width: int,
	image_height: int
) -> float:
	var scaled_x := float(pixel_x) / float(image_width) * float(grid_cells)
	var scaled_y := float(pixel_y) / float(image_height) * float(grid_cells)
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


static func _smooth_noise_threshold(value: float, lower: float, upper: float) -> float:
	var amount := clampf((value - lower) / maxf(upper - lower, 0.0001), 0.0, 1.0)
	return amount * amount * (3.0 - 2.0 * amount)


static func create_ground_image(ground_id: String, image_width: int = 256, image_height: int = 192) -> Image:
	var width := maxi(image_width, 8)
	var height := maxi(image_height, 8)
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var base := Color("#547B3E")
	match ground_id:
		"concrete_ground":
			base = Color("#777B79")
		"asphalt_ground":
			base = Color("#101214")
		"interlock_tiles":
			base = Color("#787D7B")
		_:
			base = Color("#547B3E")

	var interlock_tile_width := maxi(16, roundi(float(width) / float(INTERLOCK_TILE_COLUMNS)))
	var interlock_tile_height := maxi(10, roundi(float(height) / float(INTERLOCK_TILE_ROWS)))
	var joint_colour := Color("#515755")

	# Precompute periodic concrete detail once per texture. Integer wave counts make
	# opposite edges meet cleanly when the single shared texture repeats on a plot.
	var concrete_x_mottle_a := PackedFloat32Array()
	var concrete_x_mottle_b := PackedFloat32Array()
	var concrete_x_aggregate_a := PackedFloat32Array()
	var concrete_x_aggregate_b := PackedFloat32Array()
	var concrete_x_grain := PackedFloat32Array()
	var concrete_x_micro := PackedFloat32Array()
	var concrete_y_mottle_a := PackedFloat32Array()
	var concrete_y_mottle_b := PackedFloat32Array()
	var concrete_y_aggregate_a := PackedFloat32Array()
	var concrete_y_aggregate_b := PackedFloat32Array()
	var concrete_y_grain := PackedFloat32Array()
	var concrete_y_micro := PackedFloat32Array()
	var asphalt_broad_grid := PackedFloat32Array()
	var asphalt_aggregate_grid := PackedFloat32Array()
	var asphalt_micro_grid := PackedFloat32Array()
	if ground_id == "asphalt_ground":
		asphalt_broad_grid = _make_periodic_noise_grid(12, 31987)
		asphalt_aggregate_grid = _make_periodic_noise_grid(128, 84721)
		asphalt_micro_grid = _make_periodic_noise_grid(256, 20261213)
	if ground_id == "concrete_ground":
		for x in range(width):
			var u := float(x) / float(width)
			concrete_x_mottle_a.append(sin(TAU * (3.0 * u + 0.11)))
			concrete_x_mottle_b.append(cos(TAU * (5.0 * u + 0.37)))
			concrete_x_aggregate_a.append(sin(TAU * (17.0 * u + 0.23)))
			concrete_x_aggregate_b.append(cos(TAU * (29.0 * u + 0.61)))
			concrete_x_grain.append(sin(TAU * (61.0 * u + 0.43)))
			concrete_x_micro.append(cos(TAU * (103.0 * u + 0.19)))
		for y in range(height):
			var v := float(y) / float(height)
			concrete_y_mottle_a.append(cos(TAU * (2.0 * v + 0.29)))
			concrete_y_mottle_b.append(sin(TAU * (4.0 * v + 0.53)))
			concrete_y_aggregate_a.append(cos(TAU * (13.0 * v + 0.17)))
			concrete_y_aggregate_b.append(sin(TAU * (23.0 * v + 0.71)))
			concrete_y_grain.append(cos(TAU * (47.0 * v + 0.31)))
			concrete_y_micro.append(sin(TAU * (89.0 * v + 0.47)))

	for y in range(height):
		for x in range(width):
			var colour: Color
			if ground_id == "interlock_tiles":
				# A seamless 8 x 8 running-bond tile sheet. The material repeats
				# it at real paver scale across one flat plot surface.
				var row := floori(float(y) / float(interlock_tile_height))
				var row_offset := floori(float(interlock_tile_width) * 0.5) if posmod(row, 2) == 1 else 0
				var local_x := posmod(x + row_offset, interlock_tile_width)
				var local_y := posmod(y, interlock_tile_height)
				var tile_column := posmod(floori(float(x + row_offset) / float(interlock_tile_width)), INTERLOCK_TILE_COLUMNS)
				var tile_row := posmod(row, INTERLOCK_TILE_ROWS)
				var tile_index := tile_column + tile_row * INTERLOCK_TILE_COLUMNS
				var tile_variation := float(posmod(tile_index * 17 + 3, 13) - 6) / 255.0
				var grain_variation := float(posmod(local_x * 19 + local_y * 11 + tile_index * 7, 9) - 4) / 255.0 * 0.55
				var face_colour := Color(
					clampf(base.r + tile_variation + grain_variation, 0.0, 1.0),
					clampf(base.g + tile_variation + grain_variation, 0.0, 1.0),
					clampf(base.b + tile_variation + grain_variation, 0.0, 1.0),
					1.0
				)
				# Narrow joints and a slight edge bevel add relief without meshes
				# or per-paver collision objects.
				if local_x == 0 or local_y == 0:
					colour = joint_colour
				elif local_x == 1 or local_y == 1:
					colour = face_colour.lightened(0.10)
				elif local_x == interlock_tile_width - 1 or local_y == interlock_tile_height - 1:
					colour = face_colour.darkened(0.10)
				else:
					colour = face_colour
			elif ground_id == "asphalt_ground":
				# A seamless, multi-scale bitumen and mineral-stone field. The 256 px
				# tile repeats every 3 m (about 1.2 cm per texel); mipmaps reduce
				# distant sampling cost. No added geometry or per-frame shader work.
				var broad_mottle := _sample_periodic_noise_grid(
					asphalt_broad_grid, 12, x, y, width, height
				)
				var aggregate_noise := _sample_periodic_noise_grid(
					asphalt_aggregate_grid, 128, x, y, width, height
				)
				var micro_noise := _sample_periodic_noise_grid(
					asphalt_micro_grid, 256, x, y, width, height
				)
				var aggregate_signal := aggregate_noise * 0.55 + micro_noise * 0.45
				var mineral_fleck := _smooth_noise_threshold(aggregate_signal, 0.12, 0.78) * 0.040
				var dark_binder := _smooth_noise_threshold(-aggregate_signal, 0.18, 0.82) * 0.018
				var warm_stone := _smooth_noise_threshold(micro_noise, 0.60, 0.96) * 0.014
				var cool_gradient := _smooth_noise_threshold(broad_mottle, -0.20, 0.85) * 0.010
				var warm_gradient := _smooth_noise_threshold(-broad_mottle, 0.05, 0.90) * 0.008
				var bitumen_variation := broad_mottle * 0.010 + aggregate_noise * 0.004
				# Layer cool charcoal, warm carbon and mineral flecks over a near-black
				# binder. Colour stays in the texture; the world floor remains planar.
				colour = Color(
					clampf(base.r + bitumen_variation * 0.55 + mineral_fleck * 0.48 + warm_stone * 0.18 + warm_gradient * 0.58 - dark_binder * 0.50, 0.0, 1.0),
					clampf(base.g + bitumen_variation * 0.72 + mineral_fleck * 0.63 + warm_stone * 0.06 + warm_gradient * 0.22 + cool_gradient * 0.08 - dark_binder * 0.42, 0.0, 1.0),
					clampf(base.b + bitumen_variation * 0.95 + mineral_fleck * 0.82 + cool_gradient * 0.48 - warm_stone * 0.02 - warm_gradient * 0.10 - dark_binder * 0.32, 0.0, 1.0),
					1.0
				)
			elif ground_id == "concrete_ground":
				# Low-contrast cement mottling plus progressively finer aggregate grain.
				# This stays in one mipmapped image; no paver meshes, decals or runtime work.
				var broad_mottle := (
					concrete_x_mottle_a[x] * concrete_y_mottle_a[y] * 0.58
					+ concrete_x_mottle_b[x] * concrete_y_mottle_b[y] * 0.42
				)
				var aggregate := (
					concrete_x_aggregate_a[x] * concrete_y_aggregate_a[y] * 0.55
					+ concrete_x_aggregate_b[x] * concrete_y_aggregate_b[y] * 0.45
				)
				var grain := concrete_x_grain[x] * concrete_y_grain[y]
				var micro_grain := concrete_x_micro[x] * concrete_y_micro[y]
				var variation := broad_mottle * 0.024 + aggregate * 0.012 + grain * 0.005 + micro_grain * 0.003
				colour = Color(
					clampf(base.r + variation * 0.99, 0.0, 1.0),
					clampf(base.g + variation, 0.0, 1.0),
					clampf(base.b + variation * 1.01, 0.0, 1.0),
					1.0
				)
			else:
				var variation := float(posmod(x * 37 + y * 19 + x * y * 3, 17) - 8) / 255.0
				colour = Color(
					clampf(base.r + variation, 0.0, 1.0),
					clampf(base.g + variation, 0.0, 1.0),
					clampf(base.b + variation, 0.0, 1.0),
					1.0
				)
				if ground_id == "natural_grass":
					var blade_noise := float(posmod(x * 13 + y * 31 + x * y, 23) - 11) / 180.0
					colour.g = clampf(colour.g + blade_noise, 0.0, 1.0)
			image.set_pixel(x, y, colour)

	image.generate_mipmaps()
	return image


static func create_material(ground_id: String) -> StandardMaterial3D:
	if _material_cache.has(ground_id):
		return _material_cache[ground_id] as StandardMaterial3D

	var material := StandardMaterial3D.new()
	var ground_image := create_ground_image(ground_id, ASPHALT_TEXTURE_SIZE, ASPHALT_TEXTURE_SIZE) if ground_id == "asphalt_ground" else create_ground_image(ground_id)
	material.albedo_texture = ImageTexture.create_from_image(ground_image)
	material.uv1_scale = get_uv1_scale(ground_id)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_BACK
	match ground_id:
		"natural_grass":
			material.roughness = 0.98
		"asphalt_ground":
			material.roughness = 0.99
			material.metallic_specular = 0.10
			material.set_meta("ground_surface_style", ASPHALT_SURFACE_STYLE)
			material.set_meta("ground_texture_repeat", Vector2(88.0 / ASPHALT_REPEAT_METRES, 138.0 / ASPHALT_REPEAT_METRES))
			material.set_meta("ground_render_strategy", "single_plane_tileable_256px_mipmapped_texture")
		"concrete_ground":
			material.roughness = 0.98
			material.metallic_specular = 0.16
			material.set_meta("ground_surface_style", CONCRETE_SURFACE_STYLE)
			material.set_meta("ground_texture_repeat", Vector2(CONCRETE_REPEAT_X, CONCRETE_REPEAT_Y))
			material.set_meta("ground_render_strategy", CONCRETE_RENDER_STRATEGY)
		"interlock_tiles":
			material.roughness = 0.96
			material.metallic_specular = 0.22
			material.set_meta("ground_surface_style", "staggered_beveled_concrete_pavers")
			material.set_meta("ground_texture_repeat", Vector2(INTERLOCK_REPEAT_X, INTERLOCK_REPEAT_Y))
			material.set_meta("ground_render_strategy", "single_plane_repeated_mipmapped_texture")
		_:
			material.roughness = 0.90
	material.set_meta("ground_type", ground_id)
	_material_cache[ground_id] = material
	return material
