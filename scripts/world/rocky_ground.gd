extends MeshInstance3D

# One static, vertex-coloured rocky mesh. Noise is evaluated once during setup;
# there is no per-frame terrain generation or shader effect.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GRID_X := 128
const GRID_Z := 104

var _shape_noise: FastNoiseLite
var _ridge_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _tone_noise: FastNoiseLite
var _mineral_noise: FastNoiseLite
var _earth_noise: FastNoiseLite
var _cool_noise: FastNoiseLite


func _ready() -> void:
	_shape_noise = _make_noise(17, 0.018, 3)
	_ridge_noise = _make_noise(41, 0.052, 2)
	_detail_noise = _make_noise(73, 0.115, 2)
	_tone_noise = _make_noise(101, 0.009, 3)
	_mineral_noise = _make_noise(137, 0.027, 2)
	_earth_noise = _make_noise(173, 0.016, 2)
	_cool_noise = _make_noise(211, 0.038, 2)
	_build_rock_mesh()


func _make_noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.frequency = frequency
	return noise


func _height_at(x: float, z: float) -> float:
	var broad := _shape_noise.get_noise_2d(x, z)
	var ridge := _ridge_noise.get_noise_2d(x, z)
	var detail := _detail_noise.get_noise_2d(x, z)
	# Keep the ground plane mostly smooth. Only the irregular ridge lines
	# receive a very shallow relief so the surface never becomes lumpy.
	var line_relief := (1.0 - _soft_mask(absf(ridge), 0.025, 0.19))
	return broad * 0.026 + ridge * 0.004 + (absf(detail) - 0.5) * 0.003 + line_relief * 0.009


func _colour_at(x: float, z: float) -> Color:
	var tone := (_tone_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var mineral := (_mineral_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var earth := (_earth_noise.get_noise_2d(x, z) + 1.0) * 0.5
	var cool := (_cool_noise.get_noise_2d(x, z) + 1.0) * 0.5

	# Several very dark green families blend together to keep the ground
	# richly varied without becoming bright or competing with the grass.
	var colour := Color("#031509").lerp(Color("#06210D"), _soft_mask(tone, 0.08, 0.92))
	colour = colour.lerp(Color("#092A12"), _soft_mask(mineral, 0.48, 0.96) * 0.62)
	colour = colour.lerp(Color("#0D3217"), _soft_mask(earth, 0.58, 0.97) * 0.38)
	colour = colour.lerp(Color("#12391C"), _soft_mask(cool, 0.56, 0.95) * 0.28)

	# Fine, winding rough lines sit on top of the smooth colour field.
	# Their restrained contrast keeps the dark-green palette intact.
	var ridge_value := absf(_ridge_noise.get_noise_2d(x, z))
	var rough_line := 1.0 - _soft_mask(ridge_value, 0.018, 0.16)
	colour = colour.lerp(Color("#183A20"), rough_line * 0.22)
	return colour


func _soft_mask(value: float, low: float, high: float) -> float:
	var t := clampf((value - low) / (high - low), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_rock_mesh() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)

	var step_x := WORLD_WIDTH / float(GRID_X)
	var step_z := WORLD_DEPTH / float(GRID_Z)
	for z_index in range(GRID_Z):
		for x_index in range(GRID_X):
			var x0 := -WORLD_WIDTH * 0.5 + float(x_index) * step_x
			var x1 := x0 + step_x
			var z0 := -WORLD_DEPTH * 0.5 + float(z_index) * step_z
			var z1 := z0 + step_z

			var a := Vector3(x0, _height_at(x0, z0), z0)
			var b := Vector3(x0, _height_at(x0, z1), z1)
			var c := Vector3(x1, _height_at(x1, z0), z0)
			var d := Vector3(x1, _height_at(x1, z1), z1)

			_add_rock_triangle(surface, a, b, c)
			_add_rock_triangle(surface, c, b, d)

	surface.generate_normals()
	var rock_mesh := surface.commit()
	var rock_material := StandardMaterial3D.new()
	rock_material.vertex_color_use_as_albedo = true
	rock_material.roughness = 1.0
	rock_material.metallic = 0.0
	rock_material.metallic_specular = 0.0
	rock_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	rock_mesh.surface_set_material(0, rock_material)
	mesh = rock_mesh


func _add_rock_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for vertex in [a, b, c]:
		surface.set_color(_colour_at(vertex.x, vertex.z))
		surface.add_vertex(vertex)
