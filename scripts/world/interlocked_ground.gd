extends MeshInstance3D

# Large-format interlocking pavers keep the 50-hectare surface to one MultiMesh
# draw submission instead of creating a Node3D for every individual paver.
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532
const TILE_WIDTH := 2.4
const TILE_DEPTH := 1.2
const TILE_GAP := 0.035
const TILE_HEIGHT := 0.20
const TOP_BEVEL := 0.055
const CORNER_CUT := 0.055

var _built := false


func ensure_mesh_built() -> void:
	if _built:
		return
	_built = true
	var tile_mesh := _build_bevelled_tile_mesh()
	var columns := ceili(WORLD_WIDTH / TILE_WIDTH)
	var rows := ceili(WORLD_DEPTH / TILE_DEPTH)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = tile_mesh
	multimesh.instance_count = columns * rows
	var index := 0
	for row in range(rows):
		var z := (float(row) + 0.5) * TILE_DEPTH - WORLD_DEPTH * 0.5
		var stagger := TILE_WIDTH * 0.5 if row % 2 == 1 else 0.0
		for column in range(columns):
			var x := (float(column) + 0.5) * TILE_WIDTH - WORLD_WIDTH * 0.5 + stagger
			var transform := Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z))
			multimesh.set_instance_transform(index, transform)
			multimesh.set_instance_color(index, _tile_colour(index))
			index += 1
	var instance := MultiMeshInstance3D.new()
	instance.name = "InterlockingPaverInstances"
	instance.multimesh = multimesh
	instance.material_override = _build_paver_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(
		Vector3(-WORLD_WIDTH * 0.5, 0.0, -WORLD_DEPTH * 0.5),
		Vector3(WORLD_WIDTH, TILE_HEIGHT, WORLD_DEPTH)
	)
	add_child(instance)
	mesh = null
	set_meta("ground_render_strategy", "single_bevelled_paver_mesh_multimesh_vertex_colours")
	set_meta("ground_surface", "flat_interlocking_bevelled_pavers")
	set_meta("ground_uses_texture", false)
	set_meta("ground_paver_instance_count", index)


func _build_bevelled_tile_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_width := (TILE_WIDTH - TILE_GAP) * 0.5
	var half_depth := (TILE_DEPTH - TILE_GAP) * 0.5
	var bottom := _octagon_ring(half_width, half_depth, CORNER_CUT, 0.015)
	var shoulder := _octagon_ring(half_width, half_depth, CORNER_CUT, TILE_HEIGHT - TOP_BEVEL)
	var top := _octagon_ring(half_width - TOP_BEVEL, half_depth - TOP_BEVEL, CORNER_CUT * 0.45, TILE_HEIGHT)
	for point in range(8):
		var next := (point + 1) % 8
		_add_quad(surface, bottom[point], bottom[next], shoulder[next], shoulder[point], Color(0.48, 0.49, 0.50))
		_add_quad(surface, shoulder[point], shoulder[next], top[next], top[point], Color(0.82, 0.84, 0.86))
	for point in range(1, 7):
		_add_gradient_triangle(
			surface,
			top[0], Color(0.94, 0.96, 0.98),
			top[point], Color(1.07, 1.04, 1.0),
			top[point + 1], Color(0.98, 1.0, 1.05)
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


func _add_gradient_triangle(surface: SurfaceTool, a: Vector3, colour_a: Color, b: Vector3, colour_b: Color, c: Vector3, colour_c: Color) -> void:
	surface.set_color(colour_a)
	surface.add_vertex(a)
	surface.set_color(colour_b)
	surface.add_vertex(b)
	surface.set_color(colour_c)
	surface.add_vertex(c)


func _tile_colour(index: int) -> Color:
	var noise_a := _fractional_sine(float(index) * 12.9898)
	var noise_b := _fractional_sine(float(index) * 78.233 + 19.19)
	var palette := [
		Color(0.66, 0.68, 0.70),
		Color(0.76, 0.72, 0.65),
		Color(0.58, 0.62, 0.65),
		Color(0.82, 0.80, 0.74),
		Color(0.52, 0.56, 0.59),
		Color(0.72, 0.66, 0.58)
	]
	var base: Color = palette[int(noise_a * palette.size()) % palette.size()]
	var tint := Color(0.92 + noise_b * 0.12, 0.92 + noise_b * 0.12, 0.92 + noise_b * 0.12)
	return base * tint


func _fractional_sine(value: float) -> float:
	var sample := sin(value) * 43758.5453
	return sample - floor(sample)


func _build_paver_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.88
	material.metallic = 0.0
	return material
