extends RefCounted

## Shared, mipmapped exterior finishes for every authored campus gate design.
## Meshes, pivots and physics remain authored in their original TSCN scenes.
## Only opaque surface materials are replaced; glass shaders and transparency
## are preserved untouched.

const TEXTURE_SIZE := 128
const MATERIAL_PIPELINE := "shared_128px_multi_profile_mipmapped_surface_materials"
const STANDARD_AUTHORED_PIPELINE := "authored_vertex_colour_finish_preserved"
const PREMIUM_AUTHORED_PIPELINE := "authored_textureless_black_emerald_finish_preserved"
const ELITE_AUTHORED_PIPELINE := "authored_textureless_black_gold_sapphire_finish_preserved"
static var _texture_cache: Dictionary = {}
static var _material_cache: Dictionary = {}


static func apply_to_gate_model(model: Node3D) -> int:
	if not is_instance_valid(model):
		return 0
	# Standard Gate already owns its textureless, seven-stop vertex-colour finish.
	# Do not replace its authored materials with campus texture materials.
	if model.name == "GateModel_standard":
		var vertex_colour_surface_count := _preserve_standard_vertex_colour_finish(model)
		model.set_meta("gate_material_pipeline", STANDARD_AUTHORED_PIPELINE)
		model.set_meta("gate_textured_surface_count", 0)
		model.set_meta("gate_material_profile_count", 0)
		model.set_meta("gate_vertex_colour_surface_count", vertex_colour_surface_count)
		return 0
	# Premium Gate owns its 13-tone black-to-emerald PBR paint palette in the TSCN.
	# Keep every authored colour and finish intact; never inject shared textures.
	if model.name == "GateModel_premium":
		var authored_surface_count := _count_premium_textureless_surfaces(model)
		model.set_meta("gate_material_pipeline", PREMIUM_AUTHORED_PIPELINE)
		model.set_meta("gate_textured_surface_count", 0)
		model.set_meta("gate_material_profile_count", 0)
		model.set_meta("gate_authored_surface_count", authored_surface_count)
		model.set_meta("gate_colour_profile", "painted_black_emerald_multitone")
		model.set_meta("gate_material_tone_count", 13)
		return 0
	# Elite Gate owns its 17-tone obsidian, gold and sapphire PBR paint palette in the TSCN.
	# Preserve the complete authored gradient and keep the shared texture pipeline away.
	if model.name == "GateModel_elite":
		var authored_surface_count := _count_elite_textureless_surfaces(model)
		model.set_meta("gate_material_pipeline", ELITE_AUTHORED_PIPELINE)
		model.set_meta("gate_textured_surface_count", 0)
		model.set_meta("gate_material_profile_count", 0)
		model.set_meta("gate_authored_surface_count", authored_surface_count)
		model.set_meta("gate_colour_profile", "painted_obsidian_gold_sapphire_multitone_gradient")
		model.set_meta("gate_material_tone_count", 17)
		return 0
	var applied_count := 0
	for mesh_value in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			continue
		var source := mesh_instance.get_active_material(0) as StandardMaterial3D
		if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.albedo_color.a < 0.98:
			continue
		var profile := _get_surface_profile(mesh_instance.name, source)
		if profile.is_empty():
			continue
		var material := _get_shared_material(profile, source)
		mesh_instance.material_override = material
		mesh_instance.set_meta("gate_surface_profile", profile)
		mesh_instance.set_meta("gate_shared_surface_material", true)
		applied_count += 1
	model.set_meta("gate_material_pipeline", MATERIAL_PIPELINE)
	model.set_meta("gate_textured_surface_count", applied_count)
	model.set_meta("gate_material_profile_count", 4)
	return applied_count


static func get_texture_resolution() -> Vector2i:
	return Vector2i(TEXTURE_SIZE, TEXTURE_SIZE)


static func get_profile_count() -> int:
	return 4


static func _get_surface_profile(node_name: String, source: StandardMaterial3D) -> String:
	var key := node_name.to_lower()
	var tint := source.albedo_color
	if key.contains("glass") or key.contains("glazing"):
		return ""
	if key.contains("foundation") or key.contains("pillar") or key.contains("concrete") or key.contains("stone"):
		return "plaster_stone"
	if key.contains("bronze") or key.contains("brass") or key.contains("gold") or (source.metallic >= 0.30 and tint.r > tint.b * 1.20):
		return "warm_bronze"
	if key.contains("dark") or key.contains("black") or tint.get_luminance() < 0.22:
		return "dark_composite"
	if source.metallic >= 0.18:
		return "brushed_steel"
	return "plaster_stone"


static func _get_shared_material(profile: String, source: StandardMaterial3D) -> StandardMaterial3D:
	var tint := source.albedo_color
	var key := "%s:%d:%d:%d:%d:%d" % [
		profile,
		roundi(tint.r * 255.0),
		roundi(tint.g * 255.0),
		roundi(tint.b * 255.0),
		roundi(source.roughness * 100.0),
		roundi(source.metallic * 100.0)
	]
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D

	var material := StandardMaterial3D.new()
	material.resource_name = "CampusGate_%s_%s" % [profile, key.get_slice(":", 1)]
	material.albedo_texture = _get_shared_texture(profile)
	material.albedo_color = tint
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.uv1_triplanar = false
	material.uv1_scale = Vector3(1.8, 1.8, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.cull_mode = BaseMaterial3D.CULL_BACK
	match profile:
		"plaster_stone":
			material.metallic = 0.0
			material.roughness = maxf(source.roughness, 0.90)
			material.metallic_specular = 0.12
		"warm_bronze":
			material.metallic = clampf(source.metallic, 0.55, 0.82)
			material.roughness = clampf(source.roughness + 0.06, 0.30, 0.46)
			material.metallic_specular = 0.38
		"dark_composite":
			material.metallic = clampf(source.metallic, 0.0, 0.24)
			material.roughness = clampf(source.roughness + 0.06, 0.42, 0.72)
		_:
			material.metallic = clampf(source.metallic, 0.55, 0.82)
			material.roughness = clampf(source.roughness + 0.08, 0.34, 0.58)
			material.metallic_specular = 0.32
	material.set_meta("gate_shared_material", true)
	material.set_meta("gate_surface_profile", profile)
	material.set_meta("gate_texture_mipmaps", true)
	material.set_meta("gate_material_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
	material.set_meta("gate_material_mobile_sampling", "one_shared_albedo_texture_no_normal_map_no_runtime_shader")
	_material_cache[key] = material
	return material


static func _get_shared_texture(profile: String) -> Texture2D:
	if _texture_cache.has(profile):
		return _texture_cache[profile] as Texture2D
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(TEXTURE_SIZE):
		var y_phase := TAU * float(y) / float(TEXTURE_SIZE)
		for x in range(TEXTURE_SIZE):
			var x_phase := TAU * float(x) / float(TEXTURE_SIZE)
			var fine_noise := (
				sin(x_phase * 17.0) * cos(y_phase * 13.0) * 0.34
				+ sin((x_phase + y_phase) * 23.0) * 0.33
				+ cos(x_phase * 7.0 - y_phase * 19.0) * 0.33
			)
			var value := 0.92
			match profile:
				"plaster_stone":
					var trowel_mottle := sin(x_phase * 3.0 + y_phase * 2.0) * 0.35 + cos(x_phase * 5.0 - y_phase * 3.0) * 0.25
					value = 0.966 + fine_noise * 0.014 + trowel_mottle * 0.008
				"warm_bronze":
					var satin := sin(y_phase * 8.0 + sin(x_phase * 3.0) * 0.6)
					value = 0.925 + satin * 0.020 + fine_noise * 0.010
				"dark_composite":
					var stipple := sin(x_phase * 29.0) * cos(y_phase * 31.0)
					value = 0.915 + stipple * 0.018 + fine_noise * 0.015
				_:
					var brush := sin(y_phase * 11.0 + sin(x_phase * 3.0) * 0.65)
					var micro_brush := sin(y_phase * 27.0 + x_phase * 5.0)
					value = 0.928 + brush * 0.022 + micro_brush * 0.006 + fine_noise * 0.010
			value = clampf(value, 0.86, 0.995)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "CampusGateTexture_" + profile
	_texture_cache[profile] = texture
	return texture


static func _count_premium_textureless_surfaces(model: Node3D) -> int:
	var authored_surface_count := 0
	for node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for value in model.find_children("*", node_type, true, false):
			var material: StandardMaterial3D
			if node_type == "MeshInstance3D":
				material = (value as MeshInstance3D).material_override as StandardMaterial3D
			else:
				material = (value as MultiMeshInstance3D).material_override as StandardMaterial3D
			if material == null:
				continue
			if material.albedo_texture != null:
				push_error("[PremiumGate] Authored premium paint surfaces must remain textureless.")
				return -1
			authored_surface_count += 1
	return authored_surface_count


static func _count_elite_textureless_surfaces(model: Node3D) -> int:
	var authored_surface_count := 0
	for node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for value in model.find_children("*", node_type, true, false):
			var material: StandardMaterial3D
			if node_type == "MeshInstance3D":
				material = (value as MeshInstance3D).material_override as StandardMaterial3D
			else:
				material = (value as MultiMeshInstance3D).material_override as StandardMaterial3D
			if material == null:
				continue
			if material.albedo_texture != null:
				push_error("[EliteGate] Authored elite paint surfaces must remain textureless.")
				return -1
			authored_surface_count += 1
	return authored_surface_count


static func _preserve_standard_vertex_colour_finish(model: Node3D) -> int:
	var verified_surface_count := 0
	for node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for value in model.find_children("*", node_type, true, false):
			var mesh: Mesh
			if node_type == "MeshInstance3D":
				mesh = (value as MeshInstance3D).mesh
			else:
				var multi := value as MultiMeshInstance3D
				mesh = multi.multimesh.mesh if multi.multimesh != null else null
			if mesh == null:
				continue
			for surface_index in range(mesh.get_surface_count()):
				var material := mesh.surface_get_material(surface_index) as StandardMaterial3D
				if material == null:
					continue
				# Duplicate only when correction is required, avoiding mutation of
				# materials shared by other scenes or gate designs.
				if not material.vertex_color_use_as_albedo:
					material = material.duplicate() as StandardMaterial3D
					material.vertex_color_use_as_albedo = true
					mesh.surface_set_material(surface_index, material)
				verified_surface_count += 1
	return verified_surface_count
