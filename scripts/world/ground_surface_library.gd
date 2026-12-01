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
			base = Color("#A5A29A")
		_:
			base = Color("#547B3E")

	for y in range(height):
		for x in range(width):
			var variation := float(posmod(x * 37 + y * 19 + x * y * 3, 17) - 8) / 255.0
			var colour := Color(
				clampf(base.r + variation, 0.0, 1.0),
				clampf(base.g + variation, 0.0, 1.0),
				clampf(base.b + variation, 0.0, 1.0),
				1.0
			)
			if ground_id == "interlock_tiles":
				var tile_w: int = maxi(16, roundi(float(width) / 8.0))
				var tile_h: int = maxi(10, roundi(float(height) / 8.0))
				var row := floori(float(y) / float(tile_h))
				var row_offset: int = floori(float(tile_w) / 2.0) if row % 2 == 1 else 0
				var local_x := posmod(x + row_offset, tile_w)
				var local_y := posmod(y, tile_h)
				if local_x <= 1 or local_y <= 1:
					colour = Color("#45484A")
				else:
					var tile_index := floori(float(x + row_offset) / float(tile_w)) + row * 3
					var tile_variation := float(posmod(tile_index * 7, 13) - 6) / 100.0
					colour = Color(
						clampf(base.r + tile_variation + variation * 0.5, 0.0, 1.0),
						clampf(base.g + tile_variation + variation * 0.5, 0.0, 1.0),
						clampf(base.b + tile_variation + variation * 0.5, 0.0, 1.0),
						1.0
					)
			elif ground_id == "natural_grass":
				var blade_noise := float(posmod(x * 13 + y * 31 + x * y, 23) - 11) / 180.0
				colour.g = clampf(colour.g + blade_noise, 0.0, 1.0)
			image.set_pixel(x, y, colour)
	return image


static func create_material(ground_id: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(create_ground_image(ground_id))
	material.roughness = 0.98 if ground_id == "natural_grass" else 0.90
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.set_meta("ground_type", ground_id)
	return material
