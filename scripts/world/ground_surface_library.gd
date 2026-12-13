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
		"description": "A smooth, durable poured-concrete surface installed progressively across the plot.",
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
	return Vector3.ONE


static func create_ground_image(ground_id: String, image_width: int = 256, image_height: int = 192) -> Image:
	var width := maxi(image_width, 8)
	var height := maxi(image_height, 8)
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var base := Color("#547B3E")
	match ground_id:
		"concrete_ground":
			base = Color("#9A9B98")
		"asphalt_ground":
			base = Color("#34383A")
		"interlock_tiles":
			base = Color("#787D7B")
		_:
			base = Color("#547B3E")

	var interlock_tile_width := maxi(16, roundi(float(width) / float(INTERLOCK_TILE_COLUMNS)))
	var interlock_tile_height := maxi(10, roundi(float(height) / float(INTERLOCK_TILE_ROWS)))
	var joint_colour := Color("#515755")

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
