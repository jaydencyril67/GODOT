extends MeshInstance3D

# The full 50-hectare surface uses one shared bevelled tile mesh across
# sixteen cullable MultiMeshes. No per-paver nodes or texture maps are created.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const TILE_WIDTH := 2.4
const TILE_DEPTH := 1.2
const TILE_GAP := 0.035
const TILE_HEIGHT := 0.20
const TOP_BEVEL := 0.055
const CORNER_CUT := 0.055
const BEDDING_HEIGHT := 0.008
const CHUNKS_X := 4
const CHUNKS_Z := 4

var _built := false


func ensure_mesh_built() -> void:
	if _built:
		return

	_build_grout_bedding()

	var tile_mesh := _build_bevelled_tile_mesh()
	var columns := ceili(WORLD_WIDTH / TILE_WIDTH)
	var rows := ceili(WORLD_DEPTH / TILE_DEPTH)
	var chunk_width := WORLD_WIDTH / float(CHUNKS_X)
	var chunk_depth := WORLD_DEPTH / float(CHUNKS_Z)
	var shared_material := _build_paver_material()
	var container := Node3D.new()
	container.name = "InterlockingPaverInstances"
	add_child(container)

	# Separate MultiMeshes allow Godot to frustum-cull distant world regions
	# independently instead of submitting every paver in the 50-hectare map.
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
					# A half-turn keeps the rectangular brick bond intact while
					# distributing the shared surface wear in two orientations.
					var tile_rotation := PI if posmod(tile_index, 2) == 1 else 0.0
					multimesh.set_instance_transform(index, Transform3D(Basis(Vector3.UP, tile_rotation), local_position))
					multimesh.set_instance_color(index, _tile_colour(tile_index))
					index += 1

			var instance := MultiMeshInstance3D.new()
			instance.name = "PaverChunk_%02d_%02d" % [chunk_z, chunk_x]
			instance.position = Vector3(chunk_centre_x, 0.0, chunk_centre_z)
			instance.multimesh = multimesh
			instance.material_override = shared_material
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			instance.custom_aabb = AABB(
				Vector3(-chunk_width * 0.5 - TILE_WIDTH, 0.0, -chunk_depth * 0.5 - TILE_DEPTH),
				Vector3(chunk_width + TILE_WIDTH * 2.0, TILE_HEIGHT, chunk_depth + TILE_DEPTH * 2.0)
			)
			container.add_child(instance)
			total_instances += index

	mesh = null
	container.set_meta("ground_chunk_count", CHUNKS_X * CHUNKS_Z)
	container.set_meta("ground_paver_instance_count", total_instances)
	set_meta("ground_render_strategy", "spatially_chunked_bevelled_paver_multimesh_vertex_colours")
	set_meta("ground_surface", "weathered_mid_grey_interlocking_pavers")
	set_meta("ground_surface_finish", "vertex_colour_dirt_spots_mineral_grit_and_wear")
	set_meta("ground_uses_texture", false)
	set_meta("ground_casts_shadows", true)
	set_meta("ground_paver_instance_count", total_instances)
	set_meta("ground_paver_chunk_count", CHUNKS_X * CHUNKS_Z)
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


func _build_bevelled_tile_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_width := (TILE_WIDTH - TILE_GAP) * 0.5
	var half_depth := (TILE_DEPTH - TILE_GAP) * 0.5
	var bottom := _octagon_ring(half_width, half_depth, CORNER_CUT, 0.015)
	var shoulder := _octagon_ring(half_width, half_depth, CORNER_CUT, TILE_HEIGHT - TOP_BEVEL)
	var top := _octagon_ring(
		half_width - TOP_BEVEL,
		half_depth - TOP_BEVEL,
		CORNER_CUT * 0.45,
		TILE_HEIGHT
	)

	# Dark vertical sides and a lighter chamfer make every paver read as a
	# separate solid block while keeping all upper faces on the same plane.
	for point in range(8):
		var next := (point + 1) % 8
		_add_quad(surface, bottom[point], bottom[next], shoulder[next], shoulder[point], Color(0.32, 0.34, 0.35))
		_add_quad(surface, shoulder[point], shoulder[next], top[next], top[point], Color(0.70, 0.71, 0.70))

	# Six broad top facets carry restrained grey, dusty and mineral colour
	# variation. The per-instance tint randomises this finish from brick to brick.
	for point in range(1, 7):
		var weathering := _fractional_sine(float(point) * 19.19 + 41.0)
		var mineral_grit := _fractional_sine(float(point) * 57.31 + 13.0)
		var face_tone := Color(0.94, 0.95, 0.95).lerp(
			Color(0.73, 0.72, 0.68),
			0.08 + weathering * 0.13
		)
		var inner_tone := face_tone.lerp(Color(0.68, 0.69, 0.68), mineral_grit * 0.045)
		var outer_tone := face_tone.lerp(Color(0.98, 0.97, 0.92), mineral_grit * 0.04)
		# Reverse the fan winding so the broad top surfaces receive upward-facing light.
		_add_gradient_triangle(
			surface,
			top[0], face_tone,
			top[point + 1], outer_tone,
			top[point], inner_tone
		)

	# Sparse colour-only wear marks sit just proud of the otherwise flat face.
	# They add a few low-cost triangles to the shared tile mesh, not per-tile nodes.
	var spot_y := TILE_HEIGHT + 0.001
	_add_quad(
		surface,
		Vector3(-0.70, spot_y, -0.25),
		Vector3(-0.35, spot_y, -0.30),
		Vector3(-0.27, spot_y, -0.12),
		Vector3(-0.61, spot_y, -0.07),
		Color(0.60, 0.56, 0.49)
	)
	_add_triangle(
		surface,
		Vector3(0.44, spot_y, 0.18),
		Vector3(0.59, spot_y, 0.15),
		Vector3(0.51, spot_y, 0.30),
		Color(0.62, 0.54, 0.43)
	)
	_add_triangle(
		surface,
		Vector3(-0.10, spot_y, 0.31),
		Vector3(0.02, spot_y, 0.27),
		Vector3(-0.03, spot_y, 0.38),
		Color(0.98, 0.97, 0.91)
	)

	surface.generate_normals()
	return surface.commit()


func _octagon_ring(half_width: float, half_depth: float, cut: float, height: float) -> Array[Vector3]:
	return [
		Vector3(-half_width + cut, height, -half_depth),
		Vector3(half_width - cut, height, -half_depth),
		Vector3(half_width, height, -half_depth + cut),
		Vector3(half_width, height, half_depth - cut),
		Vector3(half_width - cut, height, half_depth),
		Vector3(-half_width + cut, height, half_depth),
		Vector3(-half_width, height, half_depth - cut),
		Vector3(-half_width, height, -half_depth + cut)
	]


func _add_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: Color) -> void:
	_add_triangle(surface, a, c, b, shade)
	_add_triangle(surface, a, d, c, shade)


func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, shade: Color) -> void:
	_add_gradient_triangle(surface, a, shade, b, shade, c, shade)


func _add_gradient_triangle(
	surface: SurfaceTool,
	a: Vector3,
	colour_a: Color,
	b: Vector3,
	colour_b: Color,
	c: Vector3,
	colour_c: Color
) -> void:
	surface.set_color(colour_a)
	surface.add_vertex(a)
	surface.set_color(colour_b)
	surface.add_vertex(b)
	surface.set_color(colour_c)
	surface.add_vertex(c)


func _tile_colour(index: int) -> Color:
	var variation_a := _fractional_sine(float(index) * 12.9898)
	var variation_b := _fractional_sine(float(index) * 78.233 + 19.19)
	var palette := [
		Color(0.58, 0.61, 0.63),
		Color(0.63, 0.62, 0.58),
		Color(0.51, 0.54, 0.56),
		Color(0.67, 0.66, 0.62),
		Color(0.55, 0.58, 0.59),
		Color(0.61, 0.57, 0.52),
		Color(0.47, 0.50, 0.52)
	]
	var base: Color = palette[int(variation_a * palette.size()) % palette.size()]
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
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
