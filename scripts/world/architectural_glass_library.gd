extends RefCounted
## Single game-wide source for all architectural glazing surfaces.

const GLASS_SHADER: Shader = preload("res://shaders/architectural_glass.gdshader")
const PROFILE_NAME := "transparent_dark_blue_reflective_architectural_glass_shared_game_wide"
const BASE_TINT := Color("#193B52", 0.24)
const REFLECTED_SKY_TINT := Color("#5D7F94")
const SURFACE_ROUGHNESS := 0.22
const SURFACE_METALLIC := 0.16
const SPECULAR_STRENGTH := 0.72
const FRESNEL_STRENGTH := 0.82
const EXTERIOR_VIEW_OPACITY := 0.94
const INTERIOR_VIEW_OPACITY := 0.24

static var _shared_material: ShaderMaterial


static func create_material() -> ShaderMaterial:
	if _shared_material == null:
		var material := ShaderMaterial.new()
		material.resource_name = "DigitalWorldSharedArchitecturalGlass"
		material.shader = GLASS_SHADER
		material.set_shader_parameter("base_tint", BASE_TINT)
		material.set_shader_parameter("exterior_view_opacity", EXTERIOR_VIEW_OPACITY)
		material.set_shader_parameter("interior_view_opacity", INTERIOR_VIEW_OPACITY)
		material.set_shader_parameter("grid_pitch_metres", 1.35)
		material.set_shader_parameter("joint_width_metres", 0.016)
		material.set_shader_parameter("panel_tint_variation", 0.0)
		material.set_shader_parameter("surface_roughness", SURFACE_ROUGHNESS)
		material.set_shader_parameter("surface_metallic", SURFACE_METALLIC)
		material.set_shader_parameter("specular_strength", SPECULAR_STRENGTH)
		material.set_shader_parameter("fresnel_strength", FRESNEL_STRENGTH)
		material.set_shader_parameter("reflected_sky_tint", REFLECTED_SKY_TINT)
		# Mullions/transoms are real integrated meshes, not a duplicate shader grid.
		material.set_shader_parameter("module_grid_enabled", false)
		material.set_meta("architectural_glass_profile", PROFILE_NAME)
		# Retain the legacy metadata key used by Glass-mode door regression tests.
		material.set_meta("door_glass_material_profile", PROFILE_NAME)
		material.set_meta("glazing_is_transparent", true)
		material.set_meta("directional_privacy_enabled", true)
		material.set_meta("exterior_view_opacity", EXTERIOR_VIEW_OPACITY)
		material.set_meta("interior_view_opacity", INTERIOR_VIEW_OPACITY)
		material.set_meta("two_sided_reflection_and_transmission", true)
		_shared_material = material
	return _shared_material


static func get_profile_name() -> String:
	return PROFILE_NAME
