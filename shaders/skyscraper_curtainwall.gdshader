shader_type spatial;
render_mode world_vertex_coords, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// High-performance opaque architectural glazing. The facade itself is planar;
// square panel rhythm is a restrained surface treatment, not raised geometry.
uniform vec4 base_tint : source_color = vec4(0.039216, 0.105882, 0.168627, 1.0);
uniform float grid_pitch_metres = 1.35;
uniform float joint_width_metres = 0.016;
uniform float panel_tint_variation = 0.012;
uniform float surface_roughness = 0.54;
uniform float surface_metallic = 0.24;
uniform float specular_strength = 0.5;
uniform float fresnel_strength = 0.0;
uniform bool module_grid_enabled = true;
uniform vec4 reflected_sky_tint : source_color = vec4(0.039216, 0.105882, 0.168627, 1.0);
// Each moving pane carries module-local UVs. MODEL_MATRIX contains its
// individual MultiMesh transform, so the facade-local module origin and horizontal
// direction are recovered at full transform precision on the Compatibility renderer.
varying vec2 awning_facade_uv;
varying vec3 awning_world_normal;
varying float is_awning_pane;

void vertex() {
	vec3 pane_origin_in_building = MODEL_MATRIX[3].xyz - NODE_POSITION_WORLD;
	float facade_u_direction = sign(MODEL_MATRIX[0].x);
	awning_facade_uv = vec2(
		pane_origin_in_building.x + UV.x * facade_u_direction,
		pane_origin_in_building.y + UV.y
	);
	// MODEL_MATRIX includes the MultiMesh instance transform on the
	// Compatibility renderer, unlike INSTANCE_MODEL_MATRIX.
	awning_world_normal = normalize(MODEL_MATRIX[2].xyz);
	is_awning_pane = step(0.5, UV2.x);
}

void fragment() {
	vec2 glass_uv = UV;
	if (is_awning_pane > 0.5) {
		glass_uv = awning_facade_uv;
	}
	vec3 glass_colour = base_tint.rgb;
	if (module_grid_enabled) {
		vec2 safe_pitch = vec2(max(grid_pitch_metres, 0.1));
		vec2 cell_coordinate = glass_uv / safe_pitch;
		vec2 cell_fraction = fract(cell_coordinate);
		vec2 distance_to_joint = min(cell_fraction, vec2(1.0) - cell_fraction) * safe_pitch;
		float edge_distance = min(distance_to_joint.x, distance_to_joint.y);
		float anti_alias_width = max(fwidth(edge_distance) * 1.4, 0.001);
		float joint_mask = 1.0 - smoothstep(
			joint_width_metres * 0.45,
			joint_width_metres * 0.45 + anti_alias_width,
			edge_distance
		);
		vec2 cell_id = floor(cell_coordinate);
		float cell_hash = fract(sin(dot(cell_id, vec2(127.1, 311.7))) * 43758.5453);
		float subtle_panel_variation = (cell_hash - 0.5) * panel_tint_variation;
		glass_colour *= 1.0 + subtle_panel_variation;
		glass_colour = mix(glass_colour, vec3(0.006, 0.014, 0.026), joint_mask * 0.72);
	}

	vec3 reflection_normal = normalize(NORMAL);
	if (is_awning_pane > 0.5) {
		// MODEL_MATRIX carries the individual MultiMesh pane transform on the
		// Compatibility renderer. Convert its outward world normal to view space.
		reflection_normal = normalize(mat3(VIEW_MATRIX) * awning_world_normal);
	}
	// The exterior face is the only reflective coating. cull_disabled keeps
	// the pane visible from inside, but the back face must not receive the
	// exterior metallic/Fresnel response as a second mirror surface.
	bool exterior_face = FRONT_FACING;
	float facing = clamp(abs(dot(reflection_normal, normalize(VIEW))), 0.0, 1.0);
	float grazing_reflection = exterior_face ? pow(1.0 - facing, 3.2) : 0.0;
	glass_colour = mix(glass_colour, reflected_sky_tint.rgb, grazing_reflection * fresnel_strength);

	ALBEDO = glass_colour;
	METALLIC = exterior_face ? surface_metallic : 0.0;
	ROUGHNESS = exterior_face ? surface_roughness : 0.92;
	SPECULAR = exterior_face ? specular_strength : 0.0;
	CLEARCOAT = 0.0;
}
