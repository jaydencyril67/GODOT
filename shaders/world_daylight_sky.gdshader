shader_type sky;

// Preserve the uploaded AmbientCG HDR panorama while lifting only its
// darker sky regions. Bright cloud and sun peaks retain their source exposure.
uniform sampler2D panorama : filter_linear, repeat_disable;
uniform float energy_multiplier = 1.5;
uniform float shadow_gamma = 0.68;
uniform float shadow_lift_start = 0.025;
uniform float shadow_lift_end = 0.12;

void sky() {
	vec3 hdr_color = max(texture(panorama, SKY_COORDS).rgb, vec3(0.0)) * energy_multiplier;
	float luminance = dot(hdr_color, vec3(0.2126, 0.7152, 0.0722));
	vec3 lifted_color = pow(hdr_color, vec3(shadow_gamma));
	float shadow_mask = 1.0 - smoothstep(shadow_lift_start, shadow_lift_end, luminance);
	COLOR = mix(hdr_color, lifted_color, shadow_mask);
}
