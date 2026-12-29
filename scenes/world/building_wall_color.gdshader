shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_color_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_texture : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 primary_color : source_color = vec4(0.847, 0.820, 0.769, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.396, 0.494, 0.608, 1.0);
uniform vec3 gradient_origin = vec3(0.0);
uniform vec3 gradient_axis = vec3(1.0, 0.0, 0.0);
uniform float gradient_extent = 6.0;
uniform float texture_scale = 0.5;
uniform float normal_strength = 0.82;
uniform float base_roughness = 0.96;
uniform float ao_strength = 1.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 projection_position = world_position * texture_scale;
	vec3 surface_normal = normalize(world_normal);
	vec3 blend_weights = pow(abs(surface_normal), vec3(4.0));
	blend_weights /= max(blend_weights.x + blend_weights.y + blend_weights.z, 0.0001);

	vec3 base_x = texture(base_color_texture, projection_position.zy).rgb;
	vec3 base_y = texture(base_color_texture, projection_position.xz).rgb;
	vec3 base_z = texture(base_color_texture, projection_position.xy).rgb;
	vec3 triplanar_albedo = base_x * blend_weights.x + base_y * blend_weights.y + base_z * blend_weights.z;

	float rough_x = texture(roughness_texture, projection_position.zy).r;
	float rough_y = texture(roughness_texture, projection_position.xz).r;
	float rough_z = texture(roughness_texture, projection_position.xy).r;
	float triplanar_roughness = rough_x * blend_weights.x + rough_y * blend_weights.y + rough_z * blend_weights.z;

	float ao_x = texture(ao_texture, projection_position.zy).r;
	float ao_y = texture(ao_texture, projection_position.xz).r;
	float ao_z = texture(ao_texture, projection_position.xy).r;
	float triplanar_ao = ao_x * blend_weights.x + ao_y * blend_weights.y + ao_z * blend_weights.z;

	vec3 normal_x = texture(normal_texture, projection_position.zy).rgb * 2.0 - 1.0;
	vec3 normal_y = texture(normal_texture, projection_position.xz).rgb * 2.0 - 1.0;
	vec3 normal_z = texture(normal_texture, projection_position.xy).rgb * 2.0 - 1.0;
	vec3 projected_normal_x = normalize(vec3(normal_x.z * sign(surface_normal.x), normal_x.y, normal_x.x));
	vec3 projected_normal_y = normalize(vec3(normal_y.x, normal_y.z * sign(surface_normal.y), normal_y.y));
	vec3 projected_normal_z = normalize(vec3(normal_z.x, normal_z.y, normal_z.z * sign(surface_normal.z)));
	vec3 triplanar_world_normal = normalize(
		projected_normal_x * blend_weights.x
		+ projected_normal_y * blend_weights.y
		+ projected_normal_z * blend_weights.z
	);
	vec3 triplanar_view_normal = normalize((VIEW_MATRIX * vec4(triplanar_world_normal, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, triplanar_view_normal, clamp(normal_strength, 0.0, 1.0)));

	vec3 horizontal_axis = normalize(gradient_axis);
	float horizontal_position = dot(world_position - gradient_origin, horizontal_axis);
	float gradient_position = clamp(horizontal_position / max(gradient_extent, 0.001) + 0.5, 0.0, 1.0);
	vec3 building_tint = mix(primary_color.rgb, secondary_color.rgb, gradient_position);

	ALBEDO = triplanar_albedo * building_tint;
	ROUGHNESS = clamp(base_roughness * triplanar_roughness, 0.0, 1.0);
	AO = mix(1.0, triplanar_ao, clamp(ao_strength, 0.0, 1.0));
}
