shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 sand_base_color : source_color = vec3(0.25, 0.17, 0.10);
uniform vec3 sand_light_color : source_color = vec3(0.36, 0.25, 0.15);
uniform vec3 stone_dark_color : source_color = vec3(0.12, 0.095, 0.065);
uniform float terrain_height = 2.1;
uniform float detail_height = 0.55;
uniform float roughness_value : hint_range(0.0, 1.0) = 1.0;

varying vec3 terrain_world_position;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float sand_height(vec2 p) {
    float broad = value_noise(p * 0.010) * 0.42;
    float medium = value_noise(p * 0.038) * 0.28;
    float rough = value_noise(p * 0.085) * 0.30;
    float dark_bump_shape = 1.0 - abs(value_noise(p * 0.115) * 2.0 - 1.0);
    return ((broad + medium + rough) - 0.5) * terrain_height
        + (dark_bump_shape - 0.5) * detail_height;
}

void vertex() {
    vec2 ground_position = VERTEX.xz;
    VERTEX.y += sand_height(ground_position);
    terrain_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

    float broad_colour = value_noise(ground_position * 0.018);
    float medium_colour = value_noise(ground_position * 0.075);
    float bump_colour = value_noise(ground_position * 0.13);
    float dark_bump_mask = smoothstep(0.38, 0.72, bump_colour);
    float vertex_sand_tint = clamp(
        0.12 + broad_colour * 0.30 + medium_colour * 0.18
        + bump_colour * 0.12 - dark_bump_mask * 0.42,
        0.0,
        0.72
    );
    COLOR = vec4(vertex_sand_tint, vertex_sand_tint, vertex_sand_tint, 1.0);

    float normal_step = 1.5;
    float height_left = sand_height(ground_position - vec2(normal_step, 0.0));
    float height_right = sand_height(ground_position + vec2(normal_step, 0.0));
    float height_back = sand_height(ground_position - vec2(0.0, normal_step));
    float height_front = sand_height(ground_position + vec2(0.0, normal_step));
    NORMAL = normalize(vec3(
        height_left - height_right,
        normal_step * 2.0,
        height_back - height_front
    ));
}

void fragment() {
    // Irregular pebble shapes are distributed in world space so the pattern
    // stays fixed to the terrain rather than swimming with the camera.
    vec2 pebble_grid = terrain_world_position.xz / 3.8;
    vec2 pebble_cell = floor(pebble_grid);
    vec2 pebble_local = fract(pebble_grid) - 0.5;
    float pebble_mask = 0.0;
    float pebble_random = 0.0;

    for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
            vec2 cell = pebble_cell + vec2(float(x), float(y));
            vec2 center = vec2(hash21(cell + 2.7), hash21(cell + 8.3)) * 0.72 - 0.36;
            vec2 delta = pebble_local - vec2(float(x), float(y)) - center;
            float size = mix(0.08, 0.27, hash21(cell + 5.1));
            float pebble = 1.0 - smoothstep(size * 0.72, size, length(delta));
            if (pebble > pebble_mask) {
                pebble_mask = pebble;
                pebble_random = hash21(cell + 9.4);
            }
        }
    }

    float particle_noise = value_noise(terrain_world_position.xz * 5.5);
    float particle_mask = smoothstep(0.76, 0.94, particle_noise);
    vec3 sand_color = mix(sand_base_color, sand_light_color, COLOR.r);
    vec3 pebble_color = mix(stone_dark_color, sand_base_color * 0.72, pebble_random);
    ALBEDO = mix(sand_color, pebble_color, pebble_mask * 0.94);
    ALBEDO = mix(ALBEDO, sand_light_color * 0.78, particle_mask * (1.0 - pebble_mask) * 0.32);
    ROUGHNESS = roughness_value;
    METALLIC = 0.0;
}
