extends MeshInstance3D

# Flat, colour-defined interlocking pavers. Each brick is a two-triangle
# quad; dark grout remains visible through the narrow gaps between instances.
# Sixty-four smaller spatial chunks tighten frustum culling across the world.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const TILE_WIDTH := 2.4
const TILE_DEPTH := 1.2
const TILE_GAP := 0.035
const TILE_SURFACE_Y := 0.018
const BEDDING_HEIGHT := 0.008
const CHUNKS_X := 8
const CHUNKS_Z := 8
const PAVER_VISIBILITY_RANGE_END := 320.0
const PAVER_VISIBILITY_RANGE_END_MARGIN := 20.0
const PAVER_PALETTE := [
	Color(0.58, 0.61, 0.63),
	Color(0.63, 0.62, 0.58),
	Color(0.51, 0.54, 0.56),
	Color(0.67, 0.66, 0.62),
	Color(0.55, 0.58, 0.59),
	Color(0.61, 0.57, 0.52),
	Color(0.47, 0.50, 0.52)
]

var _built := false


func ensure_mesh_built() -> void:
	if _built:
		return

	_build_grout_bedding()

	var tile_mesh := _build_flat_tile_mesh()
	var columns := ceili(WORLD_WIDTH / TILE_WIDTH)
	var rows := ceili(WORLD_DEPTH / TILE_DEPTH)
	var chunk_width := WORLD_WIDTH / float(CHUNKS_X)
	var chunk_depth := WORLD_DEPTH / float(CHUNKS_Z)
	var shared_material := _build_paver_material()
	var container := Node3D.new()
	container.name = "InterlockingPaverInstances"
	add_child(container)

	var total_instances := 0
	for chunk_z in range(CHUNKS_Z):
		var row_start := floori(float(chunk_z * rows) / float(CHUNKS_Z))
		var row_end := floori(float((chunk_z + 1) * rows) / float(CHUNKS_Z))
		for chunk_x in range(CHUNKS_X):
			var column_start := floori(float(chunk_x * columns) / float(CHUNKS_X))
			var column_end := floori(float((chunk_x + 1) * columns) / float(CHUNKS_X))
			var chunk_columns := column_end - column_start
			var chunk_rows := row_end - row_start
			var chunk_centre_x := -WORLD_WIDTH * 0.5 + (float(chunk_x) + 0.5) * chunk_width
			var chunk_centre_z := -WORLD_DEPTH * 0.5 + (float(chunk_z) + 0.5) * chunk_depth

			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_colors = true
			multimesh.mesh = tile_mesh
			multimesh.instance_count = chunk_columns * chunk_rows

			var index := 0
			for row in range(row_start, row_end):
				var world_z := (float(row) + 0.5) * TILE_DEPTH - WORLD_DEPTH * 0.5
				var stagger := TILE_WIDTH * 0.5 if row % 2 == 1 else 0.0
				for column in range(column_start, column_end):
					var world_x := (float(column) + 0.5) * TILE_WIDTH - WORLD_WIDTH * 0.5 + stagger
					var local_position := Vector3(world_x - chunk_centre_x, 0.0, world_z - chunk_centre_z)
					var tile_index := row * columns + column
					multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, local_position))
					multimesh.set_instance_color(index, _tile_colour(tile_index))
					index += 1

			var instance := MultiMeshInstance3D.new()
			instance.name = "PaverChunk_%02d_%02d" % [chunk_z, chunk_x]
			instance.position = Vector3(chunk_centre_x, 0.0, chunk_centre_z)
			instance.multimesh = multimesh
			instance.material_override = shared_material
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.visibility_range_end = PAVER_VISIBILITY_RANGE_END
			instance.visibility_range_end_margin = PAVER_VISIBILITY_RANGE_END_MARGIN
			instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			instance.custom_aabb = AABB(
				Vector3(-chunk_width * 0.5 - TILE_WIDTH, 0.0, -chunk_depth * 0.5 - TILE_DEPTH),
				Vector3(chunk_width + TILE_WIDTH * 2.0, TILE_SURFACE_Y + 0.01, chunk_depth + TILE_DEPTH * 2.0)
			)
			container.add_child(instance)
			total_instances += index

	mesh = null
	container.set_meta("ground_chunk_count", CHUNKS_X * CHUNKS_Z)
	container.set_meta("ground_paver_instance_count", total_instances)
	set_meta("ground_render_strategy", "spatially_chunked_flat_paver_multimesh_vertex_colours")
	set_meta("ground_surface", "flat_weathered_mid_grey_interlocking_pavers")
	set_meta("ground_surface_finish", "per_brick_colour_variation_and_dark_colour_grout")
	set_meta("ground_uses_texture", false)
	set_meta("ground_casts_shadows", false)
	set_meta("ground_paver_instance_count", total_instances)
	set_meta("ground_paver_chunk_count", CHUNKS_X * CHUNKS_Z)
	set_meta("ground_paver_visibility_range_end", PAVER_VISIBILITY_RANGE_END)
	set_meta("ground_paver_visibility_range_end_margin", PAVER_VISIBILITY_RANGE_END_MARGIN)
	set_meta("ground_paver_triangles_per_instance", 2)
	_built = true


func _build_grout_bedding() -> void:
	var bedding := MeshInstance3D.new()
	bedding.name = "InterlockingGroutBedding"
	var plane := PlaneMesh.new()
	plane.size = Vector2(WORLD_WIDTH, WORLD_DEPTH)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	bedding.mesh = plane
	bedding.position.y = BEDDING_HEIGHT
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.17, 0.18)
	material.roughness = 1.0
	material.metallic = 0.0
	material.metallic_specular = 0.0
	bedding.material_override = material
	bedding.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bedding)


func _build_flat_tile_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_width := (TILE_WIDTH - TILE_GAP) * 0.5
	var half_depth := (TILE_DEPTH - TILE_GAP) * 0.5
	var top_left := Vector3(-half_width, TILE_SURFACE_Y, -half_depth)
	var top_right := Vector3(half_width, TILE_SURFACE_Y, -half_depth)
	var bottom_right := Vector3(half_width, TILE_SURFACE_Y, half_depth)
	var bottom_left := Vector3(-half_width, TILE_SURFACE_Y, half_depth)

	# Two coplanar triangles only: no bevels, side walls, raised wear marks,
	# or per-brick geometry. Per-instance colour separates neighbouring bricks.
	_add_flat_triangle(surface, top_left, top_right, bottom_right)
	_add_flat_triangle(surface, top_left, bottom_right, bottom_left)
	surface.generate_normals()
	return surface.commit()


func _add_flat_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_color(Color.WHITE)
	surface.add_vertex(a)
	surface.set_color(Color.WHITE)
	surface.add_vertex(b)
	surface.set_color(Color.WHITE)
	surface.add_vertex(c)


func _tile_colour(index: int) -> Color:
	var variation_a := _fractional_sine(float(index) * 12.9898)
	var variation_b := _fractional_sine(float(index) * 78.233 + 19.19)
	var base: Color = PAVER_PALETTE[int(variation_a * PAVER_PALETTE.size()) % PAVER_PALETTE.size()]
	var dusty_wear := maxf(variation_b - 0.73, 0.0) * 0.20
	base = base.lerp(Color(0.76, 0.73, 0.67), dusty_wear)
	var brightness := 0.92 + variation_b * 0.12
	return Color(base.r * brightness, base.g * brightness, base.b * brightness)


func _fractional_sine(value: float) -> float:
	var sample := sin(value) * 43758.5453
	return sample - floor(sample)


func _build_paver_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic = 0.0
	material.metallic_specular = 0.0
	return material
