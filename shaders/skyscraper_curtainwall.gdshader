shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// High-performance opaque architectural glazing. The facade itself is planar;
// square panel rhythm is a restrained surface treatment, not raised geometry.
uniform vec4 base_tint : source_color = vec4(0.063, 0.169, 0.286, 1.0);
uniform float grid_pitch_metres = 1.35;
uniform float joint_width_metres = 0.016;
uniform float panel_tint_variation = 0.012;
uniform float surface_roughness = 0.39;
uniform float surface_metallic = 0.06;
uniform float specular_strength = 0.68;
uniform float fresnel_strength = 0.16;
uniform bool module_grid_enabled = true;
uniform vec4 reflected_sky_tint : source_color = vec4(0.40, 0.52, 0.65, 1.0);
// MultiMesh custom data is normalized to [0, 1]. Decode the facade-space
// coordinates from these per-building ranges instead of storing raw metres.
uniform float awning_uv_center_range = 48.0;
uniform float awning_uv_height_range = 180.0;

// MultiMesh awning panes carry their absolute facade UV origin and direction
// as per-instance custom data, so they continue the exact same shader grid.
varying vec4 instance_glass_uv_transform;

void vertex() {
	instance_glass_uv_transform = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 glass_uv = UV;
	if (abs(instance_glass_uv_transform.w) > 0.5) {
		float center_along_wall = instance_glass_uv_transform.x * awning_uv_center_range - awning_uv_center_range * 0.5;
		float top_y = instance_glass_uv_transform.y * awning_uv_height_range;
		float uv_along_sign = mix(-1.0, 1.0, step(0.5, instance_glass_uv_transform.z));
		glass_uv = vec2(
			UV.x * uv_along_sign + center_along_wall,
			UV.y + top_y
		);
	}
	vec3 glass_colour = base_tint.rgb;
	if (module_grid_enabled) {
		vec2 safe_pitch = vec2(max(grid_pitch_metres, 0.1));
		vec2 cell_coordinate = glass_uv / safe_pitch;
		vec2 cell_fraction = fract(cell_coordinate);
		vec2 distance_to_joint = min(cell_fraction, vec2(1.0) - cell_fraction) * safe_pitch;
		float edge_distance = min(distance_to_joint.x, distance_to_joint.y);
		float anti_alias_width = max(fwidth(edge_distance) * 1.4, 0.001);
		float joint_mask = 1.0 - smoothstep(
			joint_width_metres * 0.45,
			joint_width_metres * 0.45 + anti_alias_width,
			edge_distance
		);
		vec2 cell_id = floor(cell_coordinate);
		float cell_hash = fract(sin(dot(cell_id, vec2(127.1, 311.7))) * 43758.5453);
		float subtle_panel_variation = (cell_hash - 0.5) * panel_tint_variation;
		glass_colour *= 1.0 + subtle_panel_variation;
		glass_colour = mix(glass_colour, vec3(0.006, 0.014, 0.026), joint_mask * 0.72);
	}

	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float grazing_reflection = pow(1.0 - facing, 3.2);
	glass_colour = mix(glass_colour, reflected_sky_tint.rgb, grazing_reflection * fresnel_strength);

	ALBEDO = glass_colour;
	METALLIC = surface_metallic;
	ROUGHNESS = surface_roughness;
	SPECULAR = specular_strength;
	CLEARCOAT = 0.14;
}
