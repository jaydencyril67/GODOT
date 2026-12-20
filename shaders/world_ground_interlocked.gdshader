shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float tile_width = 2.4;
uniform float tile_depth = 1.2;
uniform float tile_gap = 0.035;
uniform vec2 world_half_extent = vec2(395.2847075, 316.227766);
varying vec3 ground_world_position;

float hash_2d(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 paver_palette(float palette_index) {
	if (palette_index < 1.0) {
		return vec3(0.58, 0.61, 0.63);
	} else if (palette_index < 2.0) {
		return vec3(0.63, 0.62, 0.58);
	} else if (palette_index < 3.0) {
		return vec3(0.51, 0.54, 0.56);
	} else if (palette_index < 4.0) {
		return vec3(0.67, 0.66, 0.62);
	} else if (palette_index < 5.0) {
		return vec3(0.55, 0.58, 0.59);
	} else if (palette_index < 6.0) {
		return vec3(0.61, 0.57, 0.52);
	}
	return vec3(0.47, 0.50, 0.52);
}

void vertex() {
	ground_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ground_grid = ground_world_position.xz + world_half_extent;
	float row = floor(ground_grid.y / tile_depth);
	float stagger = mod(row, 2.0) * 0.5;
	vec2 tile_coordinate = vec2(ground_grid.x / tile_width - stagger, ground_grid.y / tile_depth);
	vec2 tile_cell = floor(tile_coordinate);
	vec2 cell_fraction = fract(tile_coordinate);
	vec2 edge_distance = min(cell_fraction, vec2(1.0) - cell_fraction) * vec2(tile_width, tile_depth);
	float distance_to_grout = min(edge_distance.x, edge_distance.y);
	float antialias_width = max(fwidth(distance_to_grout) * 1.4, 0.001);
	float grout_mask = 1.0 - smoothstep(tile_gap * 0.42, tile_gap * 0.55 + antialias_width, distance_to_grout);

	float tile_hash = hash_2d(tile_cell);
	float palette_index = floor(tile_hash * 7.0);
	vec3 tile_colour = paver_palette(palette_index);
	float brightness = 0.92 + hash_2d(tile_cell + vec2(19.19, 7.71)) * 0.12;
	tile_colour *= brightness;
	float dusty_wear = max(hash_2d(tile_cell + vec2(5.31, 11.73)) - 0.73, 0.0) * 0.20;
	tile_colour = mix(tile_colour, vec3(0.76, 0.73, 0.67), dusty_wear);
	vec3 grout_colour = vec3(0.16, 0.17, 0.18);

	ALBEDO = mix(tile_colour, grout_colour, grout_mask);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
