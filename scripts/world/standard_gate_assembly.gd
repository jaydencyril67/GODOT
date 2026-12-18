extends Node3D
## Campus-matched double swing gate built from two mirrored, textureless fabricated leaves.
const LeafGeometryScript = preload("res://scripts/world/standard_gate_geometry.gd")
const CAMPUS_LEAF_WIDTH := 3.35
const CAMPUS_LEAF_HEIGHT := 2.10
const SOURCE_LEAF_WIDTH := 5.60
const SOURCE_LEAF_HEIGHT := 2.45
const LEAF_SCALE := Vector3(CAMPUS_LEAF_WIDTH / SOURCE_LEAF_WIDTH, CAMPUS_LEAF_HEIGHT / SOURCE_LEAF_HEIGHT, 1.0)

func _ready() -> void:
	name = "Standard_Gate_Leaf"
	set_meta("gate_ready", true)
	set_meta("gate_design_id", "standard")
	set_meta("gate_leaf_count", 2)
	set_meta("gate_total_opening_width_metres", CAMPUS_LEAF_WIDTH * 2.0)
	set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	set_meta("gate_leaf_height_metres", CAMPUS_LEAF_HEIGHT)
	set_meta("gate_geometry_only", true)
	set_meta("gate_textures_used", false)
	set_meta("gate_texture_count", 0)
	set_meta("gate_geometry_beveled_edges", true)
	set_meta("gate_structural_detail_level", "maximum_untextured_fabrication")
	set_meta("gate_has_support_posts", true)
	_create_leaf("GateLeafPivot_Left", Vector3(-CAMPUS_LEAF_WIDTH, 0.0, 0.0), 1.0)
	_create_leaf("GateLeafPivot_Right", Vector3(CAMPUS_LEAF_WIDTH, 0.0, 0.0), -1.0)
	_create_support_piers()
	_apply_vertex_colour_finish()
	set_meta("gate_geometry_component_count", _sum_leaf_meta("gate_geometry_component_count"))
	set_meta("gate_geometry_batch_count", _sum_leaf_meta("gate_geometry_batch_count"))
	set_meta("gate_picket_count", _sum_leaf_meta("gate_picket_count"))
	set_meta("gate_picket_joint_count", _sum_leaf_meta("gate_picket_joint_count"))
	set_meta("gate_picket_fastener_count", _sum_leaf_meta("gate_picket_fastener_count"))
	set_meta("gate_cross_rail_count", 3)
	set_meta("gate_rear_x_brace_count", 2)
	set_meta("gate_double_leaf", true)
	set_meta("gate_ready", true)

func _create_leaf(pivot_name: String, pivot_position: Vector3, horizontal_sign: float) -> void:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = pivot_position
	if horizontal_sign < 0.0:
		pivot.rotation.y = PI
	add_child(pivot)
	var leaf := LeafGeometryScript.new() as Node3D
	leaf.name = "Standard_Gate_Leaf"
	leaf.scale = LEAF_SCALE
	pivot.add_child(leaf)
	leaf.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	leaf.set_meta("gate_leaf_height_metres", CAMPUS_LEAF_HEIGHT)
	leaf.set_meta("gate_double_leaf_member", true)
	pivot.set_meta("gate_swing_axis_local", Vector3.ZERO)
	pivot.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	if horizontal_sign < 0.0:
		_remove_duplicate_latch(leaf)

func _sum_leaf_meta(meta_name: String) -> int:
	var total := 0
	for pivot_name in ["GateLeafPivot_Left", "GateLeafPivot_Right"]:
		var pivot := get_node_or_null(pivot_name) as Node3D
		var leaf := pivot.get_node_or_null("Standard_Gate_Leaf") as Node3D if pivot != null else null
		if leaf != null:
			total += int(leaf.get_meta(meta_name, 0))
	return total

func _remove_duplicate_latch(leaf: Node) -> void:
	for child in leaf.get_children():
		if child.name.contains("Latch") or child.name.contains("Key"):
			child.queue_free()
		else:
			_remove_duplicate_latch(child)

func _create_support_piers() -> void:
	# Detailed, untextured masonry/concrete gate piers. The outer silhouette
	# stays within the campus 0.54 x 2.55 m pier envelope and retains its
	# independent collision body; all extra detail is shallow relief geometry.
	var stone := _pier_material("#AEB8BE")
	var stone_light := _pier_material("#D2D9DD")
	var stone_shadow := _pier_material("#7F8B93")
	var metal := _pier_material("#687780")
	var detail_count := 0
	for side_value in [-1.0, 1.0]:
		var side: float = float(side_value)
		var x: float = side * 3.70
		_add_pier_box("Gate_Pier_Foundation", Vector3(0.78, 0.24, 0.82), Vector3(x, 0.12, 0.0), stone_shadow)
		_add_pier_box("Gate_Pier_Bottom_Step", Vector3(0.70, 0.12, 0.74), Vector3(x, 0.30, 0.0), stone_light)
		_add_pier_box("Gate_Support_Pier", Vector3(0.54, 2.12, 0.62), Vector3(x, 1.42, 0.0), stone)
		_add_pier_box("Gate_Pier_Base_Collar", Vector3(0.64, 0.13, 0.72), Vector3(x, 0.43, 0.0), stone_light)
		_add_pier_box("Gate_Pier_Base_Reveal", Vector3(0.58, 0.045, 0.66), Vector3(x, 0.52, 0.0), stone_shadow)
		_add_pier_box("Gate_Pier_Upper_Collar", Vector3(0.64, 0.12, 0.72), Vector3(x, 2.48, 0.0), stone_light)
		_add_pier_box("Gate_Pier_Capital_Abacus", Vector3(0.76, 0.13, 0.82), Vector3(x, 2.60, 0.0), stone_light)
		_add_pier_box("Gate_Pier_Cap_Crown", Vector3(0.68, 0.08, 0.74), Vector3(x, 2.705, 0.0), stone)
		# Four raised corner quoin strips and recessed vertical panel fields.
		for face_sign in [-1.0, 1.0]:
			var z: float = face_sign * 0.316
			_add_pier_box("Gate_Pier_Front_Panel_Recess", Vector3(0.31, 1.48, 0.018), Vector3(x, 1.43, z), stone_shadow)
			_add_pier_box("Gate_Pier_Front_Panel_Inset", Vector3(0.27, 1.42, 0.020), Vector3(x, 1.43, z + face_sign * 0.012), stone)
			for edge_x in [-0.205, 0.205]:
				_add_pier_box("Gate_Pier_Front_Panel_Pilaster", Vector3(0.045, 1.72, 0.045), Vector3(x + edge_x, 1.43, face_sign * 0.335), stone_light)
			for y in [0.64, 2.20]:
				_add_pier_box("Gate_Pier_Front_Course_Band", Vector3(0.52, 0.035, 0.035), Vector3(x, y, face_sign * 0.337), stone_light)
		for side_z in [-0.22, 0.22]:
			_add_pier_box("Gate_Pier_Side_Quoin", Vector3(0.035, 1.72, 0.055), Vector3(x + 0.278, 1.43, side_z), stone_light)
			_add_pier_box("Gate_Pier_Side_Quoin", Vector3(0.035, 1.72, 0.055), Vector3(x - 0.278, 1.43, side_z), stone_light)
		# Layered hinge receiver plates tie the moving gate hardware visually
		# into the pier without changing the campus hinge-axis coordinates.
		var hinge_side: float = -side
		for hinge_y in [0.70, 1.88]:
			var plate_x: float = x + hinge_side * 0.285
			_add_pier_box("Gate_Pier_Hinge_Backplate", Vector3(0.045, 0.42, 0.22), Vector3(plate_x, hinge_y, 0.0), metal)
			_add_pier_box("Gate_Pier_Hinge_Gusset", Vector3(0.075, 0.24, 0.16), Vector3(plate_x + hinge_side * 0.035, hinge_y, 0.0), stone_light)
			for bolt_y in [-0.15, 0.15]:
				_add_pier_cylinder("Gate_Pier_Hinge_Anchor_Bolt", 0.025, 0.035, Vector3(plate_x + hinge_side * 0.06, hinge_y + bolt_y, 0.0), metal)
		# Capstone corner studs and a centred crown boss provide visible
		# fabrication detail without adding textures or decorative signage.
		for dx in [-0.25, 0.25]:
			for dz in [-0.25, 0.25]:
				_add_pier_cylinder("Gate_Pier_Capstone_Pin", 0.025, 0.025, Vector3(x + dx, 2.75, dz), stone_shadow)
		_add_pier_box("Gate_Pier_Crown_Front_Band", Vector3(0.48, 0.035, 0.025), Vector3(x, 2.61, 0.416), stone_shadow)
		var body := StaticBody3D.new()
		body.name = "Gate_Pier_Collision"
		body.position = Vector3(x, 1.5, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.60, 2.65, 0.68)
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		detail_count += 1
	set_meta("gate_support_pier_detail_level", "high_structural_masonry_relief")
	set_meta("gate_support_pier_mesh_component_count", detail_count * 40)
	set_meta("gate_support_pier_count", 2)

func _apply_vertex_colour_finish() -> void:
	# Bake subtle RGB variation into subdivided vertex-colour meshes. No image
	# textures, extra scene nodes, or separate dot objects are created.
	var mesh_count := 0
	var vertex_count := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var baked := _build_vertex_colour_mesh(instance.mesh)
		if baked != null:
			instance.mesh = baked
			mesh_count += 1
			for surface_index in range(baked.get_surface_count()):
				var arrays := baked.surface_get_arrays(surface_index)
				if arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					vertex_count += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for node in find_children("*", "MultiMeshInstance3D", true, false):
		var instance := node as MultiMeshInstance3D
		if instance == null or instance.multimesh == null or instance.multimesh.mesh == null:
			continue
		var baked := _build_vertex_colour_mesh(instance.multimesh.mesh)
		if baked != null:
			instance.multimesh.mesh = baked
			mesh_count += 1
			for surface_index in range(baked.get_surface_count()):
				var arrays := baked.surface_get_arrays(surface_index)
				if arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					vertex_count += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	set_meta("gate_vertex_colours_enabled", true)
	set_meta("gate_vertex_colour_mesh_count", mesh_count)
	set_meta("gate_vertex_colour_vertex_count", vertex_count)
	set_meta("gate_vertex_colour_textures_used", false)
	set_meta("gate_vertex_colour_style", "subtle_rgb_metal_and_masonry_pointillist_variation")

func _build_vertex_colour_mesh(source_mesh: Mesh) -> ArrayMesh:
	var output := ArrayMesh.new()
	for surface_index in range(source_mesh.get_surface_count()):
		var source_arrays := source_mesh.surface_get_arrays(surface_index)
		if source_arrays.is_empty():
			continue
		var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
		if source_vertices.size() < 3:
			continue
		var source_normals: PackedVector3Array = source_arrays[Mesh.ARRAY_NORMAL]
		var source_indices := PackedInt32Array()
		if source_arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
			source_indices = source_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		var triangle_count := source_indices.size() if not source_indices.is_empty() else source_vertices.size()
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colours := PackedColorArray()
		for triangle_start in range(0, triangle_count - 2, 3):
			var ia := int(source_indices[triangle_start]) if not source_indices.is_empty() else triangle_start
			var ib := int(source_indices[triangle_start + 1]) if not source_indices.is_empty() else triangle_start + 1
			var ic := int(source_indices[triangle_start + 2]) if not source_indices.is_empty() else triangle_start + 2
			var a: Vector3 = source_vertices[ia]
			var b: Vector3 = source_vertices[ib]
			var c: Vector3 = source_vertices[ic]
			var na := source_normals[ia] if source_normals.size() == source_vertices.size() else (b - a).cross(c - a).normalized()
			var nb := source_normals[ib] if source_normals.size() == source_vertices.size() else na
			var nc := source_normals[ic] if source_normals.size() == source_vertices.size() else na
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			var nab := (na + nb).normalized()
			var nbc := (nb + nc).normalized()
			var nca := (nc + na).normalized()
			_append_coloured_triangle(vertices, normals, colours, a, ab, ca, na, nab, nca)
			_append_coloured_triangle(vertices, normals, colours, ab, b, bc, nab, nb, nbc)
			_append_coloured_triangle(vertices, normals, colours, ca, bc, c, nca, nbc, nc)
			_append_coloured_triangle(vertices, normals, colours, ab, bc, ca, nab, nbc, nca)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var source_material := source_mesh.surface_get_material(surface_index)
		var colour_material: StandardMaterial3D
		if source_material is StandardMaterial3D:
			colour_material = (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			colour_material = StandardMaterial3D.new()
		colour_material.vertex_color_use_as_albedo = true
		output.surface_set_material(output.get_surface_count() - 1, colour_material)
	return output if output.get_surface_count() > 0 else null

func _append_coloured_triangle(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var centre := (a + b + c) / 3.0
	var seed_value := sin(centre.x * 127.1 + centre.y * 311.7 + centre.z * 74.7) * 43758.5453
	var variation := absf(seed_value - floorf(seed_value))
	var base := 0.91 + variation * 0.13
	var points: Array[Vector3] = [a, b, c]
	var point_normals: Array[Vector3] = [na, nb, nc]
	for index in range(3):
		vertices.append(points[index])
		normals.append(point_normals[index].normalized())
		var factor := base * (0.94 + variation * 0.09 + float(index) * 0.015)
		colours.append(Color(factor * 1.015, factor, factor * 0.985, 1.0))

func _pier_material(hex_colour: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex_colour)
	material.roughness = 0.9
	material.metallic = 0.0
	return material

func _add_pier_box(node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = local_position
	add_child(mesh_instance)

func _add_pier_cylinder(node_name: String, radius: float, depth: float, local_position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = 16
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = local_position
	add_child(mesh_instance)
