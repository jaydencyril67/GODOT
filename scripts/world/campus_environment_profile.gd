extends RefCounted
## Shared clear-midday lighting profile for the Campus and Project Factory.
## Keeps one shadowless directional sun and sky-based environment lighting so
## the same bright outdoor exposure works on mobile without real-time shadow maps.

const DAYLIGHT_SKY_TOP := Color("#3789D0")
const DAYLIGHT_SKY_HORIZON := Color("#D4E9F8")
const DAYLIGHT_GROUND_BOTTOM := Color("#435943")
const DAYLIGHT_GROUND_HORIZON := Color("#B4C7B4")
const DAYLIGHT_SUN_COLOUR := Color("#FFF8EA")
const DAYLIGHT_SUN_ROTATION := Vector3(-58.0, -32.0, 0.0)
const DAYLIGHT_SUN_ENERGY := 1.28
const DAYLIGHT_INDIRECT_ENERGY := 0.78
const DAYLIGHT_AMBIENT_ENERGY := 0.92
const DAYLIGHT_SKY_ENERGY := 1.12
const DAYLIGHT_EXPOSURE := 1.08


static func add_to_scene(
	parent: Node,
	world_environment_name: String,
	directional_light_name: String,
	enable_distant_haze: bool = true,
	haze_begin_metres: float = 245.0,
	haze_end_metres: float = 300.0
) -> void:
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = DAYLIGHT_SKY_TOP
	sky_material.sky_horizon_color = DAYLIGHT_SKY_HORIZON
	sky_material.ground_bottom_color = DAYLIGHT_GROUND_BOTTOM
	sky_material.ground_horizon_color = DAYLIGHT_GROUND_HORIZON
	sky_material.sky_curve = 0.18
	sky_material.sky_energy_multiplier = DAYLIGHT_SKY_ENERGY

	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = DAYLIGHT_AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = DAYLIGHT_EXPOSURE

	# The large campus keeps only a very distant, low-strength haze to soften
	# the world edge. The smaller Project Factory disables fog completely.
	environment.fog_enabled = enable_distant_haze
	if enable_distant_haze:
		environment.fog_light_color = DAYLIGHT_SKY_HORIZON
		environment.fog_light_energy = 0.68
		environment.fog_sun_scatter = 0.0
		environment.fog_depth_begin = haze_begin_metres
		environment.fog_depth_end = maxf(haze_end_metres, haze_begin_metres + 1.0)
		environment.fog_depth_curve = 1.15

	var world_environment := WorldEnvironment.new()
	world_environment.name = world_environment_name
	world_environment.environment = environment
	world_environment.set_meta("lighting_profile", "clear_midday_mobile")
	world_environment.set_meta("distant_haze_enabled", enable_distant_haze)
	parent.add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = directional_light_name
	sun.rotation_degrees = DAYLIGHT_SUN_ROTATION
	sun.light_color = DAYLIGHT_SUN_COLOUR
	sun.light_energy = DAYLIGHT_SUN_ENERGY
	sun.light_indirect_energy = DAYLIGHT_INDIRECT_ENERGY
	# Keep the strong midday directional light, but avoid shadow-map passes.
	sun.shadow_enabled = false
	sun.set_meta("mobile_shadow_maps_disabled", true)
	parent.add_child(sun)

	parent.set_meta("environment_lighting_profile", "clear_midday_mobile")
	parent.set_meta("environment_realtime_shadow_maps", false)
