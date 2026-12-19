shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 sand_base_color : source_color = vec3(0.48, 0.34, 0.22);
uniform vec3 sand_light_color : source_color = vec3(0.57, 0.42, 0.28);
uniform float terrain_height = 0.72;
uniform float detail_height = 0.12;
uniform float roughness_value : hint_range(0.0, 1.0) = 1.0;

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
    float broad = value_noise(p * 0.010) * 0.62;
    float medium = value_noise(p * 0.038) * 0.27;
    float fine = value_noise(p * 0.15) * 0.11;
    float ridges = 1.0 - abs(value_noise(p * 0.065) * 2.0 - 1.0);
    return ((broad + medium + fine) - 0.5) * terrain_height
        + (ridges - 0.5) * detail_height;
}

void vertex() {
    vec2 ground_position = VERTEX.xz;
    float terrain_elevation = sand_height(ground_position);
    VERTEX.y += terrain_elevation;

    // Store natural sand colour variation in the PlaneMesh vertex colours.
    float broad_colour = value_noise(ground_position * 0.018);
    float medium_colour = value_noise(ground_position * 0.055);
    float vertex_sand_tint = clamp(
        0.30 + broad_colour * 0.48 + medium_colour * 0.16,
        0.0,
        1.0
    );
    COLOR = vec4(vertex_sand_tint, vertex_sand_tint, vertex_sand_tint, 1.0);

    // Rebuild the surface normal from nearby height samples so the
    // displaced PlaneMesh receives real directional lighting and shadows.
    float normal_step = 1.25;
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
    ALBEDO = mix(sand_base_color, sand_light_color, COLOR.r);
    ROUGHNESS = roughness_value;
    METALLIC = 0.0;
}
