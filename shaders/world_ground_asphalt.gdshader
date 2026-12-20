shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo_texture : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D asphalt_normal_texture : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 asphalt_uv_repeat = vec2(263.523, 210.819);

varying vec2 asphalt_uv;

void vertex() {
	// The plane UVs repeat at a consistent 3 m real-world tile size.
	asphalt_uv = UV * asphalt_uv_repeat;
}

void fragment() {
	vec3 surface_colour = texture(asphalt_albedo_texture, asphalt_uv).rgb;
	vec3 surface_normal = texture(asphalt_normal_texture, asphalt_uv).rgb;

	ALBEDO = surface_colour;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	NORMAL_MAP = surface_normal;
	NORMAL_MAP_DEPTH = 0.32;
}
