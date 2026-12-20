shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 asphalt_vertex_colour;

float hash_2d(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 fraction = fract(point);
	fraction = fraction * fraction * (3.0 - 2.0 * fraction);
	float top = mix(hash_2d(cell), hash_2d(cell + vec2(1.0, 0.0)), fraction.x);
	float bottom = mix(hash_2d(cell + vec2(0.0, 1.0)), hash_2d(cell + vec2(1.0, 1.0)), fraction.x);
	return mix(top, bottom, fraction.y) * 2.0 - 1.0;
}

float smooth_mask(float value, float low, float high) {
	float amount = clamp((value - low) / max(high - low, 0.0001), 0.0, 1.0);
	return amount * amount * (3.0 - 2.0 * amount);
}

vec3 asphalt_colour(vec2 world_position) {
	float broad = value_noise(world_position * 0.0045);
	float medium = value_noise(world_position * 0.018);
	float patches = value_noise(world_position * 0.052);
	float aggregate = value_noise(world_position * 0.14);
	float micro = value_noise(world_position * 0.31);

	vec3 colour = mix(vec3(0.027, 0.035, 0.047), vec3(0.090, 0.110, 0.129),
		smooth_mask(broad * 0.58 + medium * 0.42, -0.62, 0.62));
	colour = mix(colour, vec3(0.188, 0.220, 0.239),
		smooth_mask(broad * 0.34 + medium * 0.66, 0.12, 0.86) * 0.34);
	colour = mix(colour, vec3(0.255, 0.275, 0.251),
		smooth_mask(medium * 0.68 + patches * 0.32, 0.46, 0.96) * 0.16);

	float stain_signal = broad * 0.38 + patches * 0.62;
	colour = mix(colour, vec3(0.008, 0.016, 0.020),
		smooth_mask(-stain_signal, 0.28, 0.84) * 0.24);
	float mineral_signal = aggregate * 0.58 + micro * 0.42;
	float mineral_spots = smooth_mask(mineral_signal, 0.56, 0.94) * 0.26;
	float fine_stone = smooth_mask(micro, 0.82, 0.99) * 0.16;
	colour = mix(colour, vec3(0.604, 0.620, 0.596), clamp(mineral_spots + fine_stone, 0.0, 0.34));
	float warm_grit = smooth_mask(micro * 0.72 + patches * 0.28, 0.68, 0.96) * 0.10;
	colour = mix(colour, vec3(0.408, 0.353, 0.271), warm_grit);
	float cool_grit = smooth_mask(aggregate * 0.66 - micro * 0.34, 0.70, 0.98) * 0.10;
	colour = mix(colour, vec3(0.537, 0.580, 0.604), cool_grit);

	float dark_line_phase = world_position.x * 0.014 + world_position.y * 0.003 + broad * 0.75 + medium * 0.24;
	float dark_line_distance = abs(sin(6.28318530718 * dark_line_phase));
	float dark_line = (1.0 - smooth_mask(dark_line_distance, 0.018, 0.085)) * 0.075;
	colour = mix(colour, vec3(0.004, 0.008, 0.012), dark_line);
	float pale_line_phase = world_position.y * 0.011 - world_position.x * 0.002 + broad * 0.62 - medium * 0.20;
	float pale_line_distance = abs(sin(6.28318530718 * pale_line_phase));
	float pale_line = (1.0 - smooth_mask(pale_line_distance, 0.022, 0.092)) * 0.045;
	colour = mix(colour, vec3(0.573, 0.592, 0.569), pale_line);
	return colour;
}

void vertex() {
	asphalt_vertex_colour = asphalt_colour(VERTEX.xz);
}

void fragment() {
	ALBEDO = asphalt_vertex_colour;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
