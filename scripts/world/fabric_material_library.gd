extends RefCounted
## Small runtime fabric-material library. Textures are generated in memory to
## avoid adding imported image files or increasing the shipped APK asset set.

const TEXTURE_SIZE := 256
const THREAD_SPACING := 4
const UV_TILE_SCALE := 8.0


static func create_cotton_material() -> StandardMaterial3D:
	var height_field := _build_weave_height_field()
	var albedo_image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var normal_image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var roughness_image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)

	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var index := y * TEXTURE_SIZE + x
			var weave_height := height_field[index]
			var soft_variation := _soft_fiber_variation(x, y)
			var albedo_value := clampf(
				0.958 + (weave_height - 0.5) * 0.030 + soft_variation * 0.009,
				0.925,
				0.985
			)
			albedo_image.set_pixel(x, y, Color(albedo_value, albedo_value, albedo_value, 1.0))

			var left := height_field[y * TEXTURE_SIZE + posmod(x - 1, TEXTURE_SIZE)]
			var right := height_field[y * TEXTURE_SIZE + posmod(x + 1, TEXTURE_SIZE)]
			var up := height_field[posmod(y - 1, TEXTURE_SIZE) * TEXTURE_SIZE + x]
			var down := height_field[posmod(y + 1, TEXTURE_SIZE) * TEXTURE_SIZE + x]
			var slope_x := (right - left) * 2.4
			var slope_y := (down - up) * 2.4
			var normal := Vector3(-slope_x, -slope_y, 1.0).normalized()
			normal_image.set_pixel(
				x,
				y,
				Color(
					normal.x * 0.5 + 0.5,
					normal.y * 0.5 + 0.5,
					normal.z * 0.5 + 0.5,
					1.0
				)
			)

			var roughness_value := clampf(
				0.91 + absf(weave_height - 0.5) * 0.07 + soft_variation * 0.012,
				0.88,
				0.97
			)
			roughness_image.set_pixel(
				x,
				y,
				Color(roughness_value, roughness_value, roughness_value, 1.0)
			)

	albedo_image.generate_mipmaps()
	normal_image.generate_mipmaps(true)
	roughness_image.generate_mipmaps()

	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.albedo_texture = ImageTexture.create_from_image(albedo_image)
	material.normal_enabled = true
	material.normal_texture = ImageTexture.create_from_image(normal_image)
	material.normal_scale = 0.42
	material.roughness = 0.92
	material.roughness_texture = ImageTexture.create_from_image(roughness_image)
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.uv1_scale = Vector3(UV_TILE_SCALE, UV_TILE_SCALE, 1.0)
	return material


static func _build_weave_height_field() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(TEXTURE_SIZE * TEXTURE_SIZE)
	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var warp_phase := TAU * float(x) / float(THREAD_SPACING)
			var weft_phase := TAU * float(y) / float(THREAD_SPACING)
			var warp_thread := pow(0.5 + 0.5 * cos(warp_phase), 2.4)
			var weft_thread := pow(0.5 + 0.5 * cos(weft_phase), 2.4)
			var crossing_parity := (
				floori(float(x) / float(THREAD_SPACING))
				+ floori(float(y) / float(THREAD_SPACING))
			) % 2
			var raised_thread := warp_thread if crossing_parity == 0 else weft_thread
			var crossing_thread := weft_thread if crossing_parity == 0 else warp_thread
			var woven_height := 0.5 + (raised_thread * 0.72 + crossing_thread * 0.28 - 0.5) * 0.12
			values[y * TEXTURE_SIZE + x] = woven_height
	return values


static func _soft_fiber_variation(x: int, y: int) -> float:
	var long_fiber := sin(TAU * float(x) / 32.0 + sin(TAU * float(y) / 64.0) * 0.35)
	var cross_fiber := sin(TAU * float(y) / 16.0 + sin(TAU * float(x) / 128.0) * 0.22)
	var fine_fiber := sin(TAU * float(x + y) / 2.0) * 0.18
	return (long_fiber * 0.45 + cross_fiber * 0.38 + fine_fiber * 0.17) / 1.0
