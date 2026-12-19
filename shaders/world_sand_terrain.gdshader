shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 sand_base_color : source_color = vec3(0.25, 0.17, 0.10);
uniform vec3 sand_light_color : source_color = vec3(0.36, 0.25, 0.15);
uniform vec3 stone_dark_color : source_color = vec3(0.035, 0.028, 0.022);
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
    // Shared world coordinates keep displacement and colour continuous across chunks.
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
    // Tiny dark stones and grains are painted into the sand colour.
    // They are not separate meshes or geometric objects.
    vec2 particle_grid = terrain_world_position.xz * 1.65;
    vec2 particle_cell = floor(particle_grid);
    vec2 particle_local = fract(particle_grid);
    float particle_seed = hash21(particle_cell + 17.2);
    vec2 particle_center = vec2(
        hash21(particle_cell + 21.7),
        hash21(particle_cell + 31.4)
    ) * 0.72 + 0.14;
    float particle_radius = mix(0.035, 0.105, hash21(particle_cell + 43.8));
    float particle_shape = 1.0 - smoothstep(
        particle_radius * 0.58,
        particle_radius,
        length(particle_local - particle_center)
    );
    float particle_mask = particle_shape * step(0.72, particle_seed);

    // A second, finer sparse layer creates tiny dark sand grains.
    vec2 grain_cell = floor(terrain_world_position.xz * 5.2);
    float grain_seed = hash21(grain_cell + 61.3);
    float grain_mask = smoothstep(0.965, 0.995, grain_seed);

    vec3 painted_sand = mix(sand_base_color, sand_light_color, COLOR.r);
    painted_sand = mix(painted_sand, stone_dark_color, particle_mask * 0.92);
    painted_sand = mix(painted_sand, stone_dark_color * 0.72, grain_mask * (1.0 - particle_mask) * 0.72);
    ALBEDO = painted_sand;
    ROUGHNESS = roughness_value;
    METALLIC = 0.0;
}
