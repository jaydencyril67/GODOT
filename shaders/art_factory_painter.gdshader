shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 base_tone : source_color = vec4(0.847, 0.808, 0.745, 1.0);
uniform vec4 accent_tone : source_color = vec4(0.686, 0.627, 0.545, 1.0);
uniform float color_variation : hint_range(0.0, 0.75, 0.01) = 0.36;
uniform float brush_scale : hint_range(1.5, 8.0, 0.1) = 4.2;
uniform float surface_roughness : hint_range(0.15, 1.0, 0.01) = 0.94;

varying vec3 paint_local_position;
varying vec3 paint_local_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 cell = floor(p);
	vec3 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float n000 = hash31(cell + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(cell + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(cell + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(cell + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(cell + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(cell + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(cell + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(cell + vec3(1.0, 1.0, 1.0));
	float low_plane = mix(mix(n000, n100, local.x), mix(n010, n110, local.x), local.y);
	float high_plane = mix(mix(n001, n101, local.x), mix(n011, n111, local.x), local.y);
	return mix(low_plane, high_plane, local.z);
}

void vertex() {
	paint_local_position = VERTEX;
	paint_local_normal = NORMAL;
}

void fragment() {
	vec3 pattern_position = paint_local_position * brush_scale;
	float broad_pigment = noise3(pattern_position * vec3(1.7, 1.15, 1.7));
	float fine_grain = noise3(pattern_position * vec3(7.5, 4.8, 7.5));
	float pigment_mask = smoothstep(0.29, 0.77, broad_pigment);
	float accent_amount = pigment_mask * color_variation;
	vec3 painted_color = mix(base_tone.rgb, accent_tone.rgb, accent_amount);
	float brush_wave = sin((paint_local_position.x + paint_local_position.z * 0.34) * brush_scale * 15.0 + broad_pigment * 4.8);
	float brush_highlight = smoothstep(0.58, 0.96, brush_wave) * color_variation * 0.035;
	painted_color = mix(painted_color, mix(accent_tone.rgb, base_tone.rgb, 0.7), brush_highlight);
	vec3 normal_direction = normalize(paint_local_normal);
	float side_shade = clamp((1.0 - abs(normal_direction.y)) * 0.075, 0.0, 0.075);
	float pigment_noise = (fine_grain - 0.5) * 0.05 + (broad_pigment - 0.5) * 0.035;
	painted_color *= 1.0 - side_shade + pigment_noise;
	ALBEDO = clamp(painted_color, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(surface_roughness + (fine_grain - 0.5) * 0.07, 0.15, 1.0);
	METALLIC = 0.0;
}
