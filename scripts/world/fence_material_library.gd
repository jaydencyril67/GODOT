extends RefCounted
## Shared, mobile-friendly material profiles for all four campus fence tiers.
## Four compact tileable textures are generated once and reused by every fence,
## gate, construction preview and restored campus snapshot.

const TEXTURE_SIZE := 128
static var _texture_cache: Dictionary = {}


static func create_material(level: int, component: String, use_instance_colors: bool = true) -> StandardMaterial3D:
	var safe_level := clampi(level, 1, 4)
	var safe_component := component.strip_edges().to_lower()
	var profile := _texture_profile(safe_level)
	var material := StandardMaterial3D.new()
	material.resource_name = "CampusFence_%02d_%s" % [safe_level, safe_component]
	material.albedo_texture = _get_shared_texture(profile)
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = use_instance_colors
	material.uv1_triplanar = false
	material.uv1_scale = _texture_scale(safe_level)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.roughness = _roughness(safe_level, safe_component)
	material.metallic = _metallic(safe_level, safe_component)
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.set_meta("fence_material_profile", profile)
	material.set_meta("fence_material_level", safe_level)
	material.set_meta("fence_material_component", safe_component)
	material.set_meta("fence_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
	material.set_meta("fence_texture_mipmaps", true)
	material.set_meta("fence_texture_shared", true)
	material.set_meta("fence_material_mobile_profile", "single_uv_texture_sample_no_triplanar_no_normal_map_no_extra_lights")
	material.set_meta("fence_uv_mapping", "authored_box_uv_with_physical_repeat_scale")
	return material


static func get_instance_tint(level: int, component: String, world_position: Vector3) -> Color:
	var palette := _get_palette(clampi(level, 1, 4), component.strip_edges().to_lower())
	if palette.is_empty():
		return Color.WHITE
	var qx := roundi(world_position.x * 10.0)
	var qy := roundi(world_position.y * 10.0)
	var qz := roundi(world_position.z * 10.0)
	var seed_value := absi(qx * 31 + qy * 13 + qz * 17 + level * 97)
	return palette[seed_value % palette.size()]


static func get_texture_resolution() -> Vector2i:
	return Vector2i(TEXTURE_SIZE, TEXTURE_SIZE)


static func _texture_profile(level: int) -> String:
	match level:
		1:
			return "treated_timber_grain"
		2:
			return "subtle_concrete_masonry"
		3:
			return "powder_coated_brushed_steel"
		_:
			return "architectural_satin_metal"


static func _texture_scale(level: int) -> Vector3:
	match level:
		1:
			return Vector3(1.15, 1.15, 1.15)
		2:
			return Vector3(1.7, 1.7, 1.7)
		3:
			return Vector3(2.2, 2.2, 2.2)
		_:
			return Vector3(1.8, 1.8, 1.8)


static func _roughness(level: int, component: String) -> float:
	match level:
		1:
			return 0.91
		2:
			return 0.88 if component != "details" else 0.78
		3:
			return 0.43 if component != "details" else 0.36
		_:
			return 0.38 if component != "details" else 0.31


static func _metallic(level: int, component: String) -> float:
	match level:
		1, 2:
			return 0.0
		3:
			return 0.68 if component != "details" else 0.76
		_:
			return 0.55 if component != "details" else 0.72


static func _get_palette(level: int, component: String) -> Array[Color]:
	match level:
		1:
			if component == "posts":
				return [
					Color("#60432F"), Color("#765039"), Color("#89603F"),
					Color("#6D4B34"), Color("#986D49")
				]
			return [
				Color("#97683F"), Color("#AC794B"), Color("#BA8956"),
				Color("#87603F"), Color("#C09261"), Color("#A87549")
			]
		2:
			if component == "posts":
				return [
					Color("#747A77"), Color("#8C918B"), Color("#A2A49A"),
					Color("#7D8580"), Color("#96988F")
				]
			if component == "details":
				return [
					Color("#686F6C"), Color("#858981"), Color("#A4A69D"),
					Color("#777E79")
				]
			return [
				Color("#B6B6AE"), Color("#C3C2B8"), Color("#A8ADA7"),
				Color("#D0CABD"), Color("#A9AAA1"), Color("#BDBCB2")
			]
		3:
			if component == "posts":
				return [
					Color("#202B30"), Color("#2B3940"), Color("#384A50"),
					Color("#46565C"), Color("#26343A")
				]
			if component == "details":
				return [
					Color("#829194"), Color("#A2AFB0"), Color("#C4B79E"),
					Color("#68787D")
				]
			return [
				Color("#26363D"), Color("#35474F"), Color("#43565D"),
				Color("#2D4148"), Color("#4C5D62")
			]
		_:
			if component == "posts":
				return [
					Color("#A7A99F"), Color("#BDBBAE"), Color("#D0C6B1"),
					Color("#8E999A"), Color("#C0B49F")
				]
			return [
				Color("#293235"), Color("#495559"), Color("#BA9864"),
				Color("#9C8159"), Color("#3A4548"), Color("#C4AE83")
			]


static func _get_shared_texture(profile: String) -> Texture2D:
	if _texture_cache.has(profile):
		return _texture_cache[profile] as Texture2D
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var value := _sample_texture(profile, x, y)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "CampusFenceTexture_" + profile
	_texture_cache[profile] = texture
	return texture


static func _sample_texture(profile: String, x: int, y: int) -> float:
	# Every noise and surface wave uses integer cycles over the texture extent,
	# so the 128 px tile joins cleanly on all four edges.
	var x_phase := TAU * float(x) / float(TEXTURE_SIZE)
	var y_phase := TAU * float(y) / float(TEXTURE_SIZE)
	var fine_noise := (
		sin(x_phase * 17.0) * cos(y_phase * 13.0) * 0.34
		+ sin((x_phase + y_phase) * 23.0) * 0.33
		+ cos((x_phase * 7.0 - y_phase * 19.0)) * 0.33
	)
	match profile:
		"treated_timber_grain":
			var warped_x := float(x) + sin(y_phase * 2.0) * 2.0 + sin(y_phase * 5.0) * 0.65
			var grain_phase := TAU * warped_x * 9.0 / float(TEXTURE_SIZE)
			var long_grain := sin(grain_phase)
			var fine_grain := sin(grain_phase * 4.0 + y_phase * 2.0)
			return clampf(0.88 + long_grain * 0.038 + fine_grain * 0.009 + fine_noise * 0.018, 0.78, 0.98)
		"subtle_concrete_masonry":
			var row := floori(float(y) / 32.0)
			var stagger := 16 if row % 2 == 1 else 0
			var vertical_offset := posmod(x + stagger, 32)
			var horizontal_offset := posmod(y, 32)
			var vertical_joint := vertical_offset <= 1 or vertical_offset >= 31
			var horizontal_joint := horizontal_offset <= 1 or horizontal_offset >= 31
			if vertical_joint or horizontal_joint:
				return 0.61 + fine_noise * 0.018
			var mottling := sin(x_phase * 11.0 + y_phase * 7.0) * 0.5
			return clampf(0.87 + mottling * 0.025 + fine_noise * 0.035, 0.78, 0.96)
		"powder_coated_brushed_steel":
			var brush := sin(y_phase * 9.0 + sin(x_phase * 3.0) * 0.7)
			var micro := sin(y_phase * 27.0 + x_phase * 5.0)
			return clampf(0.92 + brush * 0.018 + micro * 0.004 + fine_noise * 0.009, 0.86, 0.99)
		_:
			var satin := sin(x_phase * 5.0 + sin(y_phase * 3.0) * 0.4)
			return clampf(0.91 + satin * 0.012 + fine_noise * 0.008, 0.87, 0.97)
