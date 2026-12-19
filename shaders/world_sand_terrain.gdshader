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
    float broad = value_noise(p * 0.010) * 0.48;
    float medium = value_noise(p * 0.032) * 0.32;
    float rough = value_noise(p * 0.060) * 0.20;
    float dark_bump_shape = 1.0 - abs(rough * 2.0 - 1.0);
    return ((broad + medium + rough) - 0.5) * terrain_height
        + (dark_bump_shape - 0.5) * detail_height;
}

void vertex() {
    // Use world coordinates so adjacent chunks share identical heights and colours.
    vec3 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec2 ground_position = world_vertex.xz;
    VERTEX.y += sand_height(ground_position);
    terrain_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

    float broad_colour = value_noise(ground_position * 0.018);
    float bump_colour = value_noise(ground_position * 0.070);
    float dark_bump_mask = smoothstep(0.42, 0.76, bump_colour);
    float vertex_sand_tint = clamp(
        0.10 + broad_colour * 0.32 + bump_colour * 0.14
        - dark_bump_mask * 0.38,
        0.0,
        0.62
    );
    COLOR = vec4(vertex_sand_tint, vertex_sand_tint, vertex_sand_tint, 1.0);

    // Four nearby samples preserve shaped lighting with fewer mesh vertices overall.
    float normal_step = 2.5;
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
    // One jittered cell test replaces the former 3x3 pebble search.
    vec2 pebble_grid = terrain_world_position.xz / 4.8;
    vec2 pebble_cell = floor(pebble_grid);
    vec2 pebble_local = fract(pebble_grid) - 0.5;
    float pebble_seed = hash21(pebble_cell + 5.1);
    vec2 pebble_center = vec2(
        hash21(pebble_cell + 2.7),
        hash21(pebble_cell + 8.3)
    ) * 0.44 - 0.22;
    float pebble_size = mix(0.09, 0.20, hash21(pebble_cell + 9.4));
    float pebble_shape = 1.0 - smoothstep(
        pebble_size * 0.72,
        pebble_size,
        length(pebble_local - pebble_center)
    );
    float pebble_mask = pebble_shape * step(0.68, pebble_seed);

    // Sparse hash particles replace a second multi-octave noise evaluation.
    vec2 particle_cell = floor(terrain_world_position.xz * 2.4);
    float particle_seed = hash21(particle_cell + 17.2);
    float particle_mask = smoothstep(0.94, 0.985, particle_seed);

    vec3 sand_color = mix(sand_base_color, sand_light_color, COLOR.r);
    vec3 pebble_color = mix(stone_dark_color, sand_base_color * 0.72, pebble_seed);
    ALBEDO = mix(sand_color, pebble_color, pebble_mask * 0.94);
    ALBEDO = mix(ALBEDO, sand_light_color * 0.78, particle_mask * (1.0 - pebble_mask) * 0.24);
    ROUGHNESS = roughness_value;
    METALLIC = 0.0;
}
