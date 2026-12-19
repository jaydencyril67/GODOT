extends MeshInstance3D

# Static flat asphalt made from one vertex-coloured mesh. Colour fields are
# evaluated once during setup; there is no texture, shader animation or per-frame work.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GRID_X := 128
const GRID_Z := 104

const ASPHALT_DARK := Color(0.0824, 0.0980, 0.1137)
const ASPHALT_BASE := Color(0.1490, 0.1725, 0.1961)
const ASPHALT_COOL := Color(0.2157, 0.2510, 0.2863)
const ASPHALT_MINERAL := Color(0.2902, 0.2941, 0.2784)
const ASPHALT_WARM := Color(0.2353, 0.2157, 0.1882)
const ASPHALT_SHADOW := Color(0.0627, 0.0784, 0.0941)

var _broad_noise: FastNoiseLite
var _region_noise: FastNoiseLite
var _aggregate_noise: FastNoiseLite
var _warm_noise: FastNoiseLite
var _cool_noise: FastNoiseLite


func _ready() -> void:
	set_meta("ground_surface_type", "asphalt")
	set_meta("ground_surface_style", "flat_multicolor_multigradient_asphalt")
	set_meta("ground_render_strategy", "flat_vertex_gradient_plane_with_baked_256px_mipmapped_wear_texture")


func ensure_mesh_built() -> void:
	if mesh != null:
		return
	_broad_noise = _make_noise(307, 0.008, 3)
	_region_noise = _make_noise(419, 0.024, 3)
	_aggregate_noise = _make_noise(523, 0.085, 2)
	_warm_noise = _make_noise(631, 0.016, 2)
	_cool_noise = _make_noise(739, 0.041, 2)
	_build_asphalt_mesh()


func _make_noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.frequency = frequency
	return noise


func _colour_at(x: float, z: float) -> Color:
	var broad := (_broad_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var region := (_region_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var aggregate := (_aggregate_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var warm := (_warm_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var cool := (_cool_noise.get_noise_2d(x, z) + 1.0) * 0.5

	# Mix charcoal, cool graphite and muted mineral-brown colour families.
	# Broad colour washes sit beneath smaller variation for rough-looking asphalt,
	# while all geometry vertices stay on the same flat y = 0 plane.
	var colour := ASPHALT_DARK.lerp(ASPHALT_BASE, _smooth_mask(broad, 0.08, 0.92))
	colour = colour.lerp(ASPHALT_COOL, _smooth_mask(region, 0.50, 0.96) * 0.58)
	colour = colour.lerp(ASPHALT_MINERAL, _smooth_mask(aggregate, 0.64, 0.98) * 0.34)
	colour = colour.lerp(ASPHALT_WARM, _smooth_mask(warm, 0.60, 0.97) * 0.25)
	colour = colour.lerp(ASPHALT_SHADOW, _smooth_mask(1.0 - cool, 0.70, 0.98) * 0.22)
	return colour


func _smooth_mask(value: float, low: float, high: float) -> float:
	var t := clampf((value - low) / (high - low), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_asphalt_mesh() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step_x := WORLD_WIDTH / float(GRID_X)
	var step_z := WORLD_DEPTH / float(GRID_Z)
	var row_width := GRID_X + 1

	# Keep this asphalt plane flat and vertex-coloured with one shared grid.
	for z_index in range(GRID_Z + 1):
		var z := -WORLD_DEPTH * 0.5 + float(z_index) * step_z
		for x_index in range(GRID_X + 1):
			var x := -WORLD_WIDTH * 0.5 + float(x_index) * step_x
			surface.set_smooth_group(0)
			surface.set_color(_colour_at(x, z))
			surface.add_vertex(Vector3(x, 0.0, z))

	for z_index in range(GRID_Z):
		for x_index in range(GRID_X):
			var a := z_index * row_width + x_index
			var b := (z_index + 1) * row_width + x_index
			var c := a + 1
			var d := b + 1
			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(c)
			surface.add_index(c)
			surface.add_index(b)
			surface.add_index(d)

	surface.generate_normals()
	var asphalt_mesh := surface.commit()
	var asphalt_material := StandardMaterial3D.new()
	asphalt_material.vertex_color_use_as_albedo = true
	asphalt_material.roughness = 1.0
	asphalt_material.metallic = 0.0
	asphalt_material.metallic_specular = 0.0
	asphalt_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	asphalt_material.set_meta("ground_surface_detail", "periodic_dirt_spots_mineral_flecks_cracks_and_wear_lines")	
	asphalt_material.set_meta("ground_render_strategy", "single_flat_mesh_vertex_gradients_plus_256px_mipmapped_texture")
	asphalt_mesh.surface_set_material(0, asphalt_material)
	mesh = asphalt_mesh
