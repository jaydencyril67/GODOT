extends Node3D

const GRASS_SCENE: PackedScene = preload("res://scenes/grass_clump.tscn")
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const GRID_X := 128
const GRID_Z := 104
const CHUNK_SIZE := 50.0
const TOTAL_CLUMPS := 4096
const SPAWN_CLEAR_RADIUS_SQUARED := 25.0
const RANDOM_SEED := 6042026

var _shape_noise: FastNoiseLite
var _ridge_noise: FastNoiseLite
var _detail_noise: FastNoiseLite


func _ready() -> void:
	_setup_ground_noise()
	var clump_mesh := _build_combined_clump_mesh()
	if clump_mesh == null:
		push_error("Grass field could not build its combined clump mesh.")
		return
	_build_multimesh_chunks(clump_mesh)


func _setup_ground_noise() -> void:
	_shape_noise = _make_noise(17, 0.018, 3)
	_ridge_noise = _make_noise(41, 0.052, 2)
	_detail_noise = _make_noise(73, 0.115, 2)


func _make_noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.frequency = frequency
	return noise


func _ground_height(x: float, z: float) -> float:
	var broad := _shape_noise.get_noise_2d(x, z)
	var ridge := _ridge_noise.get_noise_2d(x, z)
	var detail := _detail_noise.get_noise_2d(x, z)
	return broad * 0.24 + ridge * 0.17 + (absf(detail) - 0.5) * 0.20


func _build_combined_clump_mesh() -> ArrayMesh:
	var source := GRASS_SCENE.instantiate()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_count := 0
	var grass_material: Material

	for child in source.get_children():
		if not child is MeshInstance3D:
			continue
		var blade := child as MeshInstance3D
		if blade.mesh == null or blade.mesh.get_surface_count() == 0:
			continue
		surface.append_from(blade.mesh, 0, blade.transform)
		if grass_material == null:
			grass_material = blade.material_override
		blade_count += 1

	source.free()
	if blade_count != 24 or grass_material == null:
		push_error("Authored grass clump must contain 24 materialled blades.")
		return null

	var combined := surface.commit()
	if combined == null:
		return null
	combined.surface_set_material(0, grass_material)
	return combined


func _build_multimesh_chunks(clump_mesh: ArrayMesh) -> void:
	var columns := int(ceil(WORLD_WIDTH / CHUNK_SIZE))
	var rows := int(ceil(WORLD_DEPTH / CHUNK_SIZE))
	var buckets: Dictionary = {}
	for chunk_z in range(rows):
		for chunk_x in range(columns):
			buckets[Vector2i(chunk_x, chunk_z)] = []

	var rng := RandomNumberGenerator.new()
	rng.seed = RANDOM_SEED
	var placed := 0
	var attempts := 0
	while placed < TOTAL_CLUMPS and attempts < TOTAL_CLUMPS * 8:
		attempts += 1
		var x := rng.randf_range(-WORLD_WIDTH * 0.5 + 2.0, WORLD_WIDTH * 0.5 - 2.0)
		var z := rng.randf_range(-WORLD_DEPTH * 0.5 + 2.0, WORLD_DEPTH * 0.5 - 2.0)
		if x * x + z * z < SPAWN_CLEAR_RADIUS_SQUARED:
			continue

		var chunk_x := clampi(int((x + WORLD_WIDTH * 0.5) / CHUNK_SIZE), 0, columns - 1)
		var chunk_z := clampi(int((z + WORLD_DEPTH * 0.5) / CHUNK_SIZE), 0, rows - 1)
		var ground_y := _ground_height(x, z) - 0.14
		var yaw := rng.randf_range(0.0, TAU)
		var size := rng.randf_range(0.82, 1.18)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(size, size, size))
		var transform := Transform3D(basis, Vector3(x, ground_y, z))
		buckets[Vector2i(chunk_x, chunk_z)].append(transform)
		placed += 1

	for chunk_key in buckets:
		var transforms: Array = buckets[chunk_key]
		if transforms.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = clump_mesh
		multimesh.instance_count = transforms.size()
		for index in range(transforms.size()):
			multimesh.set_instance_transform(index, transforms[index])

		var chunk := MultiMeshInstance3D.new()
		chunk.name = "GrassChunk_%02d_%02d" % [chunk_key.x, chunk_key.y]
		chunk.multimesh = multimesh
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		chunk.visibility_range_end = 220.0
		chunk.visibility_range_end_margin = 20.0
		add_child(chunk)

	set_meta("grass_clump_count", placed)
	set_meta("grass_chunk_count", get_child_count())
	set_meta("grass_rendering", "chunked_multimesh_no_grass_shadows")
	print("WORLD_GRASS_FIELD: %d clumps across %d chunks" % [placed, get_child_count()])
