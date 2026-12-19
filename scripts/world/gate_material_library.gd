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
const FACTORY_SURFACE_PIPELINE := "shared_128px_mobile_factory_surface_finish"
const ROUGHNESS_DETAIL_PIPELINE := "shared_128px_micro_brushed_scratch_roughness"
static var _texture_cache: Dictionary = {}
static var _material_cache: Dictionary = {}
static var _factory_material_cache: Dictionary = {}
static var _roughness_texture: Texture2D
static var _roughness_material_cache: Dictionary = {}


static func apply_to_gate_model(model: Node3D) -> int:
	if not is_instance_valid(model):
		return 0
	# Standard Gate already owns its textureless, seven-stop vertex-colour finish.
	# Do not replace its authored materials with campus texture materials.
	if model.name == "GateModel_standard":
		var vertex_colour_surface_count := _preserve_standard_vertex_colour_finish(model)
		apply_shared_roughness_detail(model)
		model.set_meta("gate_material_pipeline", STANDARD_AUTHORED_PIPELINE)
		model.set_meta("gate_textured_surface_count", 0)
		model.set_meta("gate_material_profile_count", 0)
		model.set_meta("gate_vertex_colour_surface_count", vertex_colour_surface_count)
		return 0
	# Premium Gate owns its 13-tone black-to-emerald PBR paint palette in the TSCN.
	# Keep every authored colour and finish intact; never inject shared textures.
	if model.name == "GateModel_premium":
		var authored_surface_count := _count_premium_textureless_surfaces(model)
		apply_shared_roughness_detail(model)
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
		apply_shared_roughness_detail(model)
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
	apply_shared_roughness_detail(model)
	model.set_meta("gate_material_pipeline", MATERIAL_PIPELINE)
	model.set_meta("gate_textured_surface_count", applied_count)
	model.set_meta("gate_material_profile_count", 4)
	return applied_count


## Project Factory finish pass. Kept separate from the owned-plot catalogue.
## Four tileable 128 px textures and cached material variants are shared.
static func apply_project_factory_finish(model: Node3D) -> int:
	if not is_instance_valid(model):
		return 0

	var applied_count := 0
	var profile_counts: Dictionary = {}
	for node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for value in model.find_children("*", node_type, true, false):
			var instance := value as GeometryInstance3D
			if instance == null:
				continue

			var source: StandardMaterial3D = null
			if node_type == "MeshInstance3D":
				var mesh_instance := value as MeshInstance3D
				if mesh_instance == null or mesh_instance.mesh == null:
					continue
				source = mesh_instance.get_active_material(0) as StandardMaterial3D
			else:
				var multi_instance := value as MultiMeshInstance3D
				if multi_instance == null or multi_instance.multimesh == null or multi_instance.multimesh.mesh == null:
					continue
				source = multi_instance.material_override as StandardMaterial3D
				if source == null and multi_instance.multimesh.mesh.get_surface_count() > 0:
					source = multi_instance.multimesh.mesh.surface_get_material(0) as StandardMaterial3D

			if source == null or not _is_factory_surface_eligible(instance.name, source):
				continue

			var profile := _get_factory_surface_profile(instance.name, source)
			var material := _get_factory_shared_material(profile, instance.name, source)
			if material == null:
				continue
			instance.material_override = material
			instance.set_meta("gate_factory_surface_profile", profile)
			instance.set_meta("gate_factory_surface_material", true)
			applied_count += 1
			profile_counts[profile] = int(profile_counts.get(profile, 0)) + 1

	model.set_meta("gate_material_pipeline", FACTORY_SURFACE_PIPELINE)
	model.set_meta("gate_factory_surface_finish_applied", applied_count > 0)
	model.set_meta("gate_factory_textured_surface_count", applied_count)
	model.set_meta("gate_factory_surface_profile_count", profile_counts.size())
	model.set_meta("gate_factory_surface_profiles", profile_counts)
	model.set_meta("gate_factory_surface_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
	model.set_meta("gate_factory_surface_mobile_sampling", "one_shared_albedo_texture_plus_one_shared_roughness_texture_no_normal_map_no_runtime_shader")
	apply_shared_roughness_detail(model)
	return applied_count


## A single 128 px mipmapped roughness map adds subtle directional brushing and
## fine hairline surface wear across every gate tier. No normal map, procedural
## fragment shader, gate light or shadow-map workload is introduced.
static func apply_shared_roughness_detail(model: Node3D) -> int:
	if not is_instance_valid(model):
		return 0
	if bool(model.get_meta("gate_roughness_detail_applied", false)):
		return int(model.get_meta("gate_roughness_detail_surface_count", 0))

	var shared_texture := _get_shared_roughness_texture()
	var patched_materials: Dictionary = {}
	var surface_count := 0

	for node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for value in model.find_children("*", node_type, true, false):
			if node_type == "MeshInstance3D":
				var mesh_instance := value as MeshInstance3D
				if mesh_instance.material_override != null:
					var source_override := mesh_instance.material_override as StandardMaterial3D
					var target_override := _get_roughness_material(source_override, shared_texture)
					if target_override != null:
						mesh_instance.material_override = target_override
						patched_materials[str(target_override.get_instance_id())] = true
						surface_count += 1
				elif mesh_instance.mesh != null:
					for surface_index in range(mesh_instance.mesh.get_surface_count()):
						var source_surface := mesh_instance.get_active_material(surface_index) as StandardMaterial3D
						var target_surface := _get_roughness_material(source_surface, shared_texture)
						if target_surface == null:
							continue
						mesh_instance.set_surface_override_material(surface_index, target_surface)
						patched_materials[str(target_surface.get_instance_id())] = true
						surface_count += 1
			else:
				var multi_mesh := value as MultiMeshInstance3D
				var source_multi := multi_mesh.material_override as StandardMaterial3D
				if source_multi == null and multi_mesh.multimesh != null and multi_mesh.multimesh.mesh != null and multi_mesh.multimesh.mesh.get_surface_count() == 1:
					source_multi = multi_mesh.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
				var target_multi := _get_roughness_material(source_multi, shared_texture)
				if target_multi == null:
					continue
				multi_mesh.material_override = target_multi
				patched_materials[str(target_multi.get_instance_id())] = true
				surface_count += 1

	model.set_meta("gate_roughness_detail_applied", true)
	model.set_meta("gate_roughness_detail_enabled", not patched_materials.is_empty())
	model.set_meta("gate_roughness_detail_surface_count", surface_count)
	model.set_meta("gate_roughness_detail_material_count", patched_materials.size())
	model.set_meta("gate_roughness_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
	model.set_meta("gate_roughness_texture_mipmaps", true)
	model.set_meta("gate_roughness_texture_shared", true)
	model.set_meta("gate_surface_detail_pipeline", ROUGHNESS_DETAIL_PIPELINE)

	var gate_root := model.get_parent()
	if is_instance_valid(gate_root):
		gate_root.set_meta("gate_roughness_detail_enabled", not patched_materials.is_empty())
		gate_root.set_meta("gate_roughness_detail_surface_count", surface_count)
		gate_root.set_meta("gate_roughness_detail_material_count", patched_materials.size())
		gate_root.set_meta("gate_roughness_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
		gate_root.set_meta("gate_roughness_texture_mipmaps", true)
		gate_root.set_meta("gate_roughness_texture_shared", true)
		gate_root.set_meta("gate_surface_detail_pipeline", ROUGHNESS_DETAIL_PIPELINE)
	return surface_count


static func _get_roughness_material(source: StandardMaterial3D, shared_texture: Texture2D) -> StandardMaterial3D:
	if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.albedo_color.a < 0.98:
		return null
	if source.roughness_texture == shared_texture:
		_configure_shared_roughness_material(source, shared_texture)
		return source
	# Preserve any separately authored roughness map.
	if source.roughness_texture != null:
		return null

	var cache_key := str(source.get_instance_id())
	var cached := _roughness_material_cache.get(cache_key) as StandardMaterial3D
	if is_instance_valid(cached):
		return cached

	var material := source.duplicate() as StandardMaterial3D
	if material == null or not _configure_shared_roughness_material(material, shared_texture):
		return null
	_roughness_material_cache[cache_key] = material
	return material


static func _configure_shared_roughness_material(material: StandardMaterial3D, shared_texture: Texture2D) -> bool:
	if material == null:
		return false
	if material.roughness_texture != null and material.roughness_texture != shared_texture:
		return false
	material.roughness_texture = shared_texture
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.set_meta("gate_roughness_detail", true)
	material.set_meta("gate_roughness_texture_shared", true)
	material.set_meta("gate_roughness_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
	return true


static func _get_shared_roughness_texture() -> Texture2D:
	if is_instance_valid(_roughness_texture):
		return _roughness_texture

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
			var brushed_grain := sin(y_phase * 13.0 + sin(x_phase * 3.0) * 0.65)
			var hairline_a := pow(maxf(0.0, sin(x_phase * 29.0 + sin(y_phase * 3.0) * 0.38)), 28.0)
			var hairline_b := pow(maxf(0.0, sin((x_phase + y_phase) * 17.0)), 32.0)
			var value := 0.965 + brushed_grain * 0.014 + fine_noise * 0.006 + hairline_a * 0.025 + hairline_b * 0.018
			value = clampf(value, 0.90, 1.0)
			image.set_pixel(x, y, Color(value, value, value, 1.0))

	image.generate_mipmaps()
	_roughness_texture = ImageTexture.create_from_image(image)
	_roughness_texture.resource_name = "CampusGateSharedMicroBrushedRoughness"
	return _roughness_texture


static func _is_factory_surface_eligible(node_name: String, source: StandardMaterial3D) -> bool:
	var key := (node_name + " " + source.resource_name).to_lower()
	if key.contains("glass") or key.contains("glazing"):
		return false
	return source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and source.albedo_color.a >= 0.98


static func _get_factory_surface_profile(node_name: String, source: StandardMaterial3D) -> String:
	var key := (node_name + " " + source.resource_name).to_lower()
	var tint := source.albedo_color
	if source.metallic < 0.18 and (
		key.contains("foundation") or key.contains("concrete") or key.contains("stone")
		or key.contains("plaster") or key.contains("masonry")
	):
		return "plaster_stone"
	if key.contains("bronze") or key.contains("brass") or key.contains("gold") or (
		source.metallic >= 0.30 and tint.r > tint.b * 1.20
	):
		return "warm_bronze"
	if key.contains("black") or key.contains("obsidian") or key.contains("graphite") or tint.get_luminance() < 0.22:
		return "dark_composite"
	if source.metallic >= 0.18:
		return "brushed_steel"
	return "plaster_stone"


static func _get_factory_surface_roughness(node_name: String, source: StandardMaterial3D) -> float:
	var key := (node_name + " " + source.resource_name).to_lower()
	if key.contains("gold") or key.contains("brass") or key.contains("bronze"):
		return clampf(source.roughness * 0.30 + 0.12, 0.20, 0.35)
	if key.contains("polished") or key.contains("highlight") or key.contains("glint") or key.contains("chrome"):
		return clampf(source.roughness * 0.36 + 0.13, 0.18, 0.28)
	if (
		key.contains("weather") or key.contains("lower") or key.contains("bottom")
		or key.contains("base") or key.contains("foot") or key.contains("plinth")
		or key.contains("track") or key.contains("ground") or key.contains("foundation")
	):
		return clampf(source.roughness * 0.28 + 0.66, 0.70, 0.88)
	if (
		key.contains("rod") or key.contains("bar") or key.contains("fin")
		or key.contains("picket") or key.contains("blade") or key.contains("stile")
	):
		return clampf(source.roughness * 0.30 + 0.34, 0.40, 0.60)
	return clampf(source.roughness * 0.32 + 0.34, 0.38, 0.56)


static func _get_factory_surface_metallic(profile: String, source: StandardMaterial3D) -> float:
	match profile:
		"plaster_stone":
			return clampf(source.metallic, 0.0, 0.10)
		"warm_bronze":
			return clampf(source.metallic, 0.78, 0.95)
		"dark_composite":
			return clampf(source.metallic * 0.90, 0.62, 0.86)
		_:
			return clampf(source.metallic, 0.62, 0.92)


static func _get_factory_shared_material(
	profile: String,
	node_name: String,
	source: StandardMaterial3D
) -> StandardMaterial3D:
	var tint := source.albedo_color
	var roughness := _get_factory_surface_roughness(node_name, source)
	var metallic := _get_factory_surface_metallic(profile, source)
	var key := "%s:%s:%d:%d:%d:%d:%d:%d" % [
		profile,
		source.resource_name,
		roundi(tint.r * 255.0),
		roundi(tint.g * 255.0),
		roundi(tint.b * 255.0),
		roundi(roughness * 100.0),
		roundi(metallic * 100.0),
		roundi(source.metallic_specular * 100.0)
	]
	if _factory_material_cache.has(key):
		return _factory_material_cache[key] as StandardMaterial3D

	var material := source.duplicate() as StandardMaterial3D
	if material == null:
		return null
	material.resource_name = (source.resource_name if not source.resource_name.is_empty() else "Gate") + "_FactorySurface"
	material.albedo_color = tint
	material.albedo_texture = _get_shared_texture(profile)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.uv1_triplanar = false
	material.uv1_scale = Vector3(1.8, 1.8, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.metallic = metallic
	material.roughness = roughness
	_configure_shared_roughness_material(material, _get_shared_roughness_texture())
	material.set_meta("gate_factory_surface_material", true)
	material.set_meta("gate_factory_surface_profile", profile)
	material.set_meta("gate_factory_surface_roughness", roughness)
	material.set_meta("gate_factory_surface_texture_resolution", Vector2i(TEXTURE_SIZE, TEXTURE_SIZE))
	material.set_meta("gate_factory_surface_mobile_sampling", "one_shared_albedo_texture_plus_one_shared_roughness_texture_no_normal_map_no_runtime_shader")
	_factory_material_cache[key] = material
	return material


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
	_configure_shared_roughness_material(material, _get_shared_roughness_texture())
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
			# Soft tileable directional grain: one albedo sample, no normal map.
			var directional_scratch := sin(y_phase * 41.0 + sin(x_phase * 5.0) * 0.65)
			var value := 0.92
			match profile:
				"plaster_stone":
					var trowel_mottle := sin(x_phase * 3.0 + y_phase * 2.0) * 0.35 + cos(x_phase * 5.0 - y_phase * 3.0) * 0.25
					value = 0.966 + fine_noise * 0.014 + trowel_mottle * 0.008
				"warm_bronze":
					var satin := sin(y_phase * 8.0 + sin(x_phase * 3.0) * 0.6)
					value = 0.922 + satin * 0.020 + fine_noise * 0.009 + directional_scratch * 0.003
				"dark_composite":
					var stipple := sin(x_phase * 29.0) * cos(y_phase * 31.0)
					value = 0.918 + stipple * 0.016 + fine_noise * 0.012 + directional_scratch * 0.002
				_:
					var brush := sin(y_phase * 11.0 + sin(x_phase * 3.0) * 0.65)
					var micro_brush := sin(y_phase * 27.0 + x_phase * 5.0)
					value = 0.926 + brush * 0.020 + micro_brush * 0.006 + fine_noise * 0.010 + directional_scratch * 0.002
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
