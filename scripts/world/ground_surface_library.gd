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
	if ground_id == "interlock_tiles":
		return Vector3(INTERLOCK_REPEAT_X, INTERLOCK_REPEAT_Y, 1.0)
	if ground_id == "concrete_ground":
		# Repeat a seamless fine-grain cement texture at roughly 5.9 m x 5.75 m.
		return Vector3(CONCRETE_REPEAT_X, CONCRETE_REPEAT_Y, 1.0)
	return Vector3.ONE


static func create_ground_image(ground_id: String, image_width: int = 256, image_height: int = 192) -> Image:
	var width := maxi(image_width, 8)
	var height := maxi(image_height, 8)
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var base := Color("#547B3E")
	match ground_id:
		"concrete_ground":
			base = Color("#777B79")
		"asphalt_ground":
			base = Color("#34383A")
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
	material.albedo_texture = ImageTexture.create_from_image(create_ground_image(ground_id))
	material.uv1_scale = get_uv1_scale(ground_id)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_BACK
	match ground_id:
		"natural_grass":
			material.roughness = 0.98
		"concrete_ground":
			material.roughness = 0.98
			material.specular = 0.16
			material.set_meta("ground_surface_style", CONCRETE_SURFACE_STYLE)
			material.set_meta("ground_texture_repeat", Vector2(CONCRETE_REPEAT_X, CONCRETE_REPEAT_Y))
			material.set_meta("ground_render_strategy", CONCRETE_RENDER_STRATEGY)
		"interlock_tiles":
			material.roughness = 0.96
			material.specular = 0.22
			material.set_meta("ground_surface_style", "staggered_beveled_concrete_pavers")
			material.set_meta("ground_texture_repeat", Vector2(INTERLOCK_REPEAT_X, INTERLOCK_REPEAT_Y))
			material.set_meta("ground_render_strategy", "single_plane_repeated_mipmapped_texture")
		_:
			material.roughness = 0.90
	material.set_meta("ground_type", ground_id)
	_material_cache[ground_id] = material
	return material
