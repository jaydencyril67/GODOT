shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec3 sand_base_color : source_color = vec3(0.25, 0.17, 0.10);
uniform vec3 sand_light_color : source_color = vec3(0.36, 0.25, 0.15);
uniform vec3 sand_ochre_color : source_color = vec3(0.31, 0.22, 0.12);
uniform vec3 sand_muted_color : source_color = vec3(0.29, 0.20, 0.14);
uniform vec3 sand_warm_color : source_color = vec3(0.39, 0.27, 0.16);
uniform vec3 sand_deep_color : source_color = vec3(0.19, 0.13, 0.085);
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

// Evaluate value noise and its analytic gradient from the same four corner hashes.
vec3 value_noise_gradient(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 smooth_f = f * f * (3.0 - 2.0 * f);
    vec2 smooth_gradient = 6.0 * f * (1.0 - f);

    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));

    float lower = mix(a, b, smooth_f.x);
    float upper = mix(c, d, smooth_f.x);
    float value = mix(lower, upper, smooth_f.y);
    float gradient_x = mix(b - a, d - c, smooth_f.y) * smooth_gradient.x;
    float gradient_y = (upper - lower) * smooth_gradient.y;
    return vec3(value, gradient_x, gradient_y);
}

// Scalar value noise remains available for colour and fragment details.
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

// Height and slope are derived together, avoiding four extra terrain samples
// for the normal calculation at every displaced vertex.
vec3 sand_height_gradient(vec2 p) {
    vec3 broad_noise = value_noise_gradient(p * 0.010);
    vec3 medium_noise = value_noise_gradient(p * 0.032);
    vec3 rough_noise = value_noise_gradient(p * 0.060);

    float broad = broad_noise.x * 0.48;
    float medium = medium_noise.x * 0.32;
    float rough = rough_noise.x * 0.20;
    float dark_bump_shape = 1.0 - abs(rough * 2.0 - 1.0);

    float height = ((broad + medium + rough) - 0.5) * terrain_height
        + (dark_bump_shape - 0.5) * detail_height;

    float bump_slope = (rough >= 0.5) ? -2.0 : 2.0;
    vec2 height_gradient = (
        broad_noise.yz * (0.48 * 0.010)
        + medium_noise.yz * (0.32 * 0.032)
        + rough_noise.yz * (0.20 * 0.060)
    ) * terrain_height;
    height_gradient += rough_noise.yz * (0.20 * 0.060 * bump_slope * detail_height);

    return vec3(height, height_gradient);
}

void vertex() {
    // Shared world coordinates keep displacement and colour continuous across chunks.
    vec3 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec2 ground_position = world_vertex.xz;
    vec3 terrain_sample = sand_height_gradient(ground_position);
    VERTEX.y += terrain_sample.x;
    terrain_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

    // Vertex colour noise only contributes to the close-up sand appearance.
    // Skip both noise evaluations for vertices outside the near-detail range.
    if (distance(terrain_world_position, CAMERA_POSITION_WORLD) < 70.0) {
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
    } else {
        COLOR = vec4(0.10, 0.10, 0.10, 1.0);
    }

    NORMAL = normalize(vec3(
        -terrain_sample.y,
        1.0,
        -terrain_sample.z
    ));
}

void fragment() {
    vec2 colour_position = terrain_world_position.xz;
    float camera_distance = distance(terrain_world_position, CAMERA_POSITION_WORLD);

    // Foveated detail: preserve the sharpest sand work at screen centre and
    // progressively reduce costly detail towards peripheral screen regions.
    float screen_aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
    vec2 centred_screen_uv = (SCREEN_UV - vec2(0.5)) * vec2(screen_aspect, 1.0);
    float peripheral_factor = smoothstep(0.20, 0.70, length(centred_screen_uv));

    // Keep the full sand detail close to the player. Farther away, and towards
    // the screen edges, skip detail that is less visible or cannot be resolved.
    float broad_tone = value_noise(colour_position * 0.012);
    vec3 painted_sand;

    if (camera_distance < 70.0) {
        vec2 particle_grid = colour_position * 1.65;
        // Derivatives estimate how much world-space detail one screen pixel covers.
        // A particle's maximum diameter is 0.21 particle-grid units, so skip
        // the entire particle pattern when even its largest mark is sub-pixel.
        float particle_pixel_footprint = max(
            fwidth(particle_grid.x),
            fwidth(particle_grid.y)
        );
        float particle_mask = 0.0;
        if (particle_pixel_footprint < 0.21 && peripheral_factor < 0.55) {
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
            particle_mask = particle_shape * step(0.76, particle_seed)
                * (1.0 - smoothstep(0.30, 0.55, peripheral_factor));
        }

        // Grain marks occupy a 5.2-cells-per-metre grid. Skip their hash
        // and mask work once a screen pixel covers a full grain cell.
        vec2 grain_grid = colour_position * 5.2;
        float grain_pixel_footprint = max(
            fwidth(grain_grid.x),
            fwidth(grain_grid.y)
        );
        float grain_mask = 0.0;
        if (grain_pixel_footprint < 1.0 && peripheral_factor < 0.30) {
            vec2 grain_cell = floor(grain_grid);
            float grain_seed = hash21(grain_cell + 61.3);
            grain_mask = smoothstep(0.965, 0.995, grain_seed)
                * (1.0 - smoothstep(0.12, 0.30, peripheral_factor));
        }

        float patch_tone = value_noise(colour_position * 0.045 + vec2(19.3, 7.1));
        float fine_tone = patch_tone;
        if (peripheral_factor < 0.55) {
            fine_tone = value_noise(colour_position * 0.16 + vec2(4.7, 31.8));
        }
        float fine_detail_weight = 0.20 * (1.0 - peripheral_factor);
        float tone_mix = clamp(
            broad_tone * (0.54 - fine_detail_weight)
            + patch_tone * 0.46
            + fine_tone * fine_detail_weight,
            0.0,
            1.0
        );

        vec3 warm_range = mix(sand_base_color, sand_ochre_color, smoothstep(0.12, 0.82, patch_tone));
        vec3 varied_range = mix(sand_muted_color, sand_warm_color, smoothstep(0.18, 0.84, fine_tone));
        painted_sand = mix(warm_range, varied_range, smoothstep(0.28, 0.76, broad_tone));
        painted_sand = mix(painted_sand, sand_light_color, smoothstep(0.62, 0.94, tone_mix) * 0.42);
        painted_sand = mix(painted_sand, sand_deep_color, smoothstep(0.08, 0.34, tone_mix) * (1.0 - smoothstep(0.34, 0.58, tone_mix)) * 0.48);
        painted_sand = mix(painted_sand, sand_light_color, COLOR.r * 0.22);
        painted_sand = mix(painted_sand, stone_dark_color, particle_mask * 0.92);
        painted_sand = mix(painted_sand, stone_dark_color * 0.72, grain_mask * (1.0 - particle_mask) * 0.72);
    } else if (camera_distance < 160.0) {
        float patch_tone = value_noise(colour_position * 0.045 + vec2(19.3, 7.1));
        float tone_mix = broad_tone * 0.42 + patch_tone * 0.58;
        vec3 warm_range = mix(sand_base_color, sand_ochre_color, smoothstep(0.12, 0.82, patch_tone));
        painted_sand = mix(warm_range, sand_muted_color, smoothstep(0.28, 0.76, broad_tone) * 0.45);
        painted_sand = mix(painted_sand, sand_light_color, smoothstep(0.62, 0.94, tone_mix) * 0.32);
        painted_sand = mix(painted_sand, sand_deep_color, smoothstep(0.08, 0.34, tone_mix) * (1.0 - smoothstep(0.34, 0.58, tone_mix)) * 0.38);
    } else {
        painted_sand = mix(sand_base_color, sand_ochre_color, smoothstep(0.25, 0.75, broad_tone));
        painted_sand = mix(painted_sand, sand_muted_color, smoothstep(0.28, 0.76, broad_tone) * 0.35);
    }

    ALBEDO = painted_sand;
    ROUGHNESS = roughness_value;
    METALLIC = 0.0;
}
