shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 ground_world_position;

float hash_2d(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 fraction = fract(point);
	fraction = fraction * fraction * (3.0 - 2.0 * fraction);
	float top_left = hash_2d(cell);
	float top_right = hash_2d(cell + vec2(1.0, 0.0));
	float bottom_left = hash_2d(cell + vec2(0.0, 1.0));
	float bottom_right = hash_2d(cell + vec2(1.0, 1.0));
	float top = mix(top_left, top_right, fraction.x);
	float bottom = mix(bottom_left, bottom_right, fraction.x);
	return mix(top, bottom, fraction.y);
}

float soft_mask(float value, float low, float high) {
	float amount = clamp((value - low) / max(high - low, 0.0001), 0.0, 1.0);
	return amount * amount * (3.0 - 2.0 * amount);
}

void vertex() {
	ground_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ground_position = ground_world_position.xz;
	float broad = value_noise(ground_position * 0.44) * 2.0 - 1.0;
	float medium = value_noise(ground_position * 1.78) * 2.0 - 1.0;
	float patches = value_noise(ground_position * 3.56) * 2.0 - 1.0;
	float aggregate = value_noise(ground_position * 7.11) * 2.0 - 1.0;
	float micro = value_noise(ground_position * 14.22) * 2.0 - 1.0;

	vec3 colour = mix(vec3(0.027, 0.067, 0.035), vec3(0.090, 0.224, 0.102),
		soft_mask(broad * 0.58 + medium * 0.42, -0.58, 0.58));
	colour = mix(colour, vec3(0.169, 0.290, 0.161),
		soft_mask(broad * 0.32 + medium * 0.68, 0.12, 0.82) * 0.34);
	colour = mix(colour, vec3(0.255, 0.294, 0.208),
		soft_mask(medium * 0.72 + broad * 0.28, 0.46, 0.94) * 0.16);

	float dirt_mask = soft_mask(broad * 0.42 + patches * 0.58, 0.28, 0.84) * 0.42;
	vec3 dirt_colour = mix(vec3(0.204, 0.169, 0.118), vec3(0.353, 0.318, 0.251),
		soft_mask(aggregate, -0.05, 0.88) * 0.24);
	colour = mix(colour, dirt_colour, dirt_mask);

	float dark_soil = soft_mask(-(patches * 0.72 + medium * 0.28), 0.30, 0.86) * 0.30;
	colour = mix(colour, vec3(0.012, 0.027, 0.020), dark_soil);

	float mineral_signal = aggregate * 0.58 + micro * 0.42;
	float mineral_spots = soft_mask(mineral_signal, 0.68, 0.96) * 0.34;
	float fine_dust = soft_mask(micro, 0.88, 0.995) * 0.25;
	colour = mix(colour, vec3(0.643, 0.663, 0.624), clamp(mineral_spots + fine_dust, 0.0, 0.52));

	float dark_line_phase = ground_position.x * 0.83 + ground_position.y * 0.13 + broad * 1.65 + medium * 0.58;
	float dark_line_distance = abs(sin(6.28318530718 * dark_line_phase));
	float dark_line_breakup = soft_mask(aggregate + medium * 0.16, -0.38, 0.68);
	float dark_line = (1.0 - soft_mask(dark_line_distance, 0.012, 0.058)) * dark_line_breakup * 0.12;
	colour = mix(colour, vec3(0.016, 0.031, 0.020), dark_line);

	float pale_line_phase = ground_position.y * 0.61 - ground_position.x * 0.10 + broad * 1.35 - medium * 0.42;
	float pale_line_distance = abs(sin(6.28318530718 * pale_line_phase));
	float pale_line_breakup = soft_mask(aggregate - medium * 0.12, -0.22, 0.72);
	float pale_line = (1.0 - soft_mask(pale_line_distance, 0.018, 0.064)) * pale_line_breakup * 0.075;
	colour = mix(colour, vec3(0.522, 0.545, 0.502), pale_line);

	float black_flecks = soft_mask(-micro, 0.82, 0.99) * 0.16;
	colour = mix(colour, vec3(0.008, 0.016, 0.012), black_flecks);
	float earth_flecks = soft_mask(micro, 0.72, 0.97) * 0.12;
	colour = mix(colour, vec3(0.396, 0.329, 0.227), earth_flecks);

	ALBEDO = colour;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
