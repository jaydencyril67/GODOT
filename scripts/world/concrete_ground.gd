extends MeshInstance3D

# Flat concrete: all vertices stay at y = 0. Surface roughness is visual,
# produced by layered vertex-colour variation and a fully rough material.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GRID_X := 128
const GRID_Z := 104

var _broad_noise: FastNoiseLite
var _patch_noise: FastNoiseLite
var _grain_noise: FastNoiseLite


func ensure_mesh_built() -> void:
	if mesh != null:
		return
	_broad_noise = _make_noise(307, 0.012, 3)
	_patch_noise = _make_noise(419, 0.047, 2)
	_grain_noise = _make_noise(523, 0.19, 2)
	_build_concrete_mesh()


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
	var patches := (_patch_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var grain := (_grain_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var colour := Color("#777873").lerp(Color("#92938D"), _smooth_mask(broad, 0.12, 0.88))
	colour = colour.lerp(Color("#A9A9A2"), _smooth_mask(patches, 0.58, 0.96) * 0.48)
	colour = colour.lerp(Color("#C2C1B9"), _smooth_mask(grain, 0.70, 0.99) * 0.20)
	colour = colour.lerp(Color("#656762"), _smooth_mask(1.0 - patches, 0.72, 0.98) * 0.22)
	return colour


func _smooth_mask(value: float, low: float, high: float) -> float:
	var t := clampf((value - low) / (high - low), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_concrete_mesh() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step_x := WORLD_WIDTH / float(GRID_X)
	var step_z := WORLD_DEPTH / float(GRID_Z)
	var row_width := GRID_X + 1

	# Keep the concrete perfectly flat while sharing each grid vertex.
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
	var concrete_mesh := surface.commit()
	var concrete_material := StandardMaterial3D.new()
	concrete_material.vertex_color_use_as_albedo = true
	concrete_material.roughness = 1.0
	concrete_material.metallic = 0.0
	concrete_material.metallic_specular = 0.0
	concrete_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	concrete_mesh.surface_set_material(0, concrete_material)
	mesh = concrete_mesh
