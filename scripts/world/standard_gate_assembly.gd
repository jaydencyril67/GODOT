extends Node3D
## Campus-matched double swing gate built from two mirrored, textureless fabricated leaves.
const LeafGeometryScript = preload("res://scripts/world/standard_gate_geometry.gd")
const CAMPUS_LEAF_WIDTH := 3.35
const CAMPUS_LEAF_HEIGHT := 2.10
const SOURCE_LEAF_WIDTH := 5.60
const SOURCE_LEAF_HEIGHT := 2.45
const LEAF_SCALE := Vector3(CAMPUS_LEAF_WIDTH / SOURCE_LEAF_WIDTH, CAMPUS_LEAF_HEIGHT / SOURCE_LEAF_HEIGHT, 1.0)

# Share identical pier mesh resources and batch repeated relief pieces into
# MultiMeshes. The large structural masonry blocks remain separate shadow casters.
var _pier_box_mesh_cache: Dictionary = {}
var _pier_cylinder_mesh_cache: Dictionary = {}
var _pier_detail_batches: Dictionary = {}
var _pier_detail_component_count := 0
var _pier_structural_component_count := 0
var _pier_collision_count := 0

signal build_completed

func _ready() -> void:
	name = "Standard_Gate_Leaf"
	set_meta("gate_ready", false)
	set_meta("gate_build_mode", "frame_budgeted_geometry_batches")
	set_meta("gate_build_stage", "left_leaf")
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
	var left_leaf: Variant = _create_leaf("GateLeafPivot_Left", Vector3(-CAMPUS_LEAF_WIDTH, 0.0, 0.0), 1.0)
	await left_leaf.geometry_ready
	_remove_duplicate_latch(left_leaf)
	set_meta("gate_build_stage", "right_leaf")
	var right_leaf: Variant = _create_leaf("GateLeafPivot_Right", Vector3(CAMPUS_LEAF_WIDTH, 0.0, 0.0), -1.0)
	await right_leaf.geometry_ready
	_remove_duplicate_latch(right_leaf)
	set_meta("gate_build_stage", "support_piers")
	await _create_support_piers()
	set_meta("gate_build_stage", "vertex_colour_baking")
	await _apply_vertex_colour_finish()
	set_meta("gate_build_stage", "shadow_optimization")
	_optimize_gate_shadow_casters()
	set_meta("gate_geometry_component_count", _sum_leaf_meta("gate_geometry_component_count"))
	set_meta("gate_geometry_batch_count", _sum_leaf_meta("gate_geometry_batch_count"))
	set_meta("gate_picket_count", _sum_leaf_meta("gate_picket_count"))
	set_meta("gate_picket_joint_count", _sum_leaf_meta("gate_picket_joint_count"))
	set_meta("gate_picket_fastener_count", _sum_leaf_meta("gate_picket_fastener_count"))
	set_meta("gate_ornamental_diamond_count", _sum_leaf_meta("gate_ornamental_diamond_count"))
	set_meta("gate_ornamental_lattice_edge_count", _sum_leaf_meta("gate_ornamental_lattice_edge_count"))
	set_meta("gate_ornamental_lattice_batch_count", 2)
	set_meta("gate_cross_rail_count", 3)
	set_meta("gate_rear_x_brace_count", 2)
	set_meta("gate_double_leaf", true)
	set_meta("gate_build_stage", "complete")
	set_meta("gate_build_batches_completed", 5)
	set_meta("gate_ready", true)
	build_completed.emit()

func _create_leaf(pivot_name: String, pivot_position: Vector3, horizontal_sign: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = pivot_position
	# Mirror the right leaf across its local hinge-to-latch axis without
	# rotating its front/rear faces. A 180-degree Y rotation flips the rear
	# X-bracing toward the camera on only one leaf, making the pair look
	# like two differently assembled gates.
	add_child(pivot)
	var leaf := LeafGeometryScript.new() as Node3D
	leaf.name = "Standard_Gate_Leaf"
	leaf.scale = Vector3(-LEAF_SCALE.x, LEAF_SCALE.y, LEAF_SCALE.z) if horizontal_sign < 0.0 else LEAF_SCALE
	leaf.set_meta("gate_leaf_horizontal_mirrored", horizontal_sign < 0.0)
	leaf.set_meta("gate_front_face_orientation_consistent", true)
	leaf.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	leaf.set_meta("gate_leaf_height_metres", CAMPUS_LEAF_HEIGHT)
	leaf.set_meta("gate_double_leaf_member", true)
	pivot.add_child(leaf)
	pivot.set_meta("gate_swing_axis_local", Vector3.ZERO)
	pivot.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	return leaf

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
	var stone := _pier_material("#242321")
	var stone_light := _pier_material("#B58A3C")
	var stone_shadow := _pier_material("#101113")
	var metal := _pier_material("#D1A447")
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
		body.name = "Gate_Pier_Collision_Left" if side < 0.0 else "Gate_Pier_Collision_Right"
		body.position = Vector3(x, 1.5, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.60, 2.65, 0.68)
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		_pier_collision_count += 1
		print("[Standard Gate Assembly] Pier side=%s x=%.3f mesh_added=%d collision_path=%s collision_size=%s" % [
			"left" if side < 0.0 else "right", x, _pier_structural_component_count,
			str(get_path_to(body)), str(box.size)
		])
		set_meta("gate_build_stage", "support_pier_%s" % ("left" if side < 0.0 else "right"))
		await get_tree().process_frame
	_flush_pier_detail_batches()
	set_meta("gate_support_pier_detail_level", "high_structural_masonry_relief")
	set_meta("gate_support_pier_mesh_component_count", _pier_detail_component_count + _pier_structural_component_count)
	set_meta("gate_support_pier_detail_instance_count", _pier_detail_component_count)
	set_meta("gate_support_pier_detail_batch_count", _pier_detail_batches.size())
	set_meta("gate_support_pier_structural_mesh_count", _pier_structural_component_count)
	set_meta("gate_support_pier_count", 2)
	set_meta("gate_support_pier_collision_count", _pier_collision_count)
	print("[Standard Gate Assembly] Pier build complete: structural_meshes=%d detail_instances=%d detail_batches=%d collision_bodies=%d" % [
		_pier_structural_component_count, _pier_detail_component_count,
		_pier_detail_batches.size(), _pier_collision_count
	])

func _apply_vertex_colour_finish() -> void:
	# Add subtle per-vertex colour data while retaining each source mesh's
	# original vertices, indices, surfaces and triangle topology.
	var mesh_count := 0
	var vertex_count := 0
	var triangle_count_before := 0
	var triangle_count_after := 0
	var baked_mesh_cache: Dictionary = {}
	var processed_meshes := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var source_mesh := instance.mesh
		triangle_count_before += _count_mesh_triangles(source_mesh)
		var cache_key := source_mesh.get_instance_id()
		var baked := baked_mesh_cache.get(cache_key) as ArrayMesh
		if baked == null:
			baked = _build_vertex_colour_mesh(source_mesh)
			if baked != null:
				baked_mesh_cache[cache_key] = baked
		if baked != null:
			instance.mesh = baked
			mesh_count += 1
			vertex_count += _count_mesh_vertices(baked)
			triangle_count_after += _count_mesh_triangles(baked)
		processed_meshes += 1
		if processed_meshes % 8 == 0:
			set_meta("gate_vertex_colour_meshes_processed", processed_meshes)
			await get_tree().process_frame
	for node in find_children("*", "MultiMeshInstance3D", true, false):
		var instance := node as MultiMeshInstance3D
		if instance == null or instance.multimesh == null or instance.multimesh.mesh == null:
			continue
		var source_mesh := instance.multimesh.mesh
		triangle_count_before += _count_mesh_triangles(source_mesh)
		var cache_key := source_mesh.get_instance_id()
		var baked := baked_mesh_cache.get(cache_key) as ArrayMesh
		if baked == null:
			baked = _build_vertex_colour_mesh(source_mesh)
			if baked != null:
				baked_mesh_cache[cache_key] = baked
		if baked != null:
			# Keep the existing MultiMesh and all instance transforms intact.
			instance.multimesh.mesh = baked
			mesh_count += 1
			vertex_count += _count_mesh_vertices(baked)
			triangle_count_after += _count_mesh_triangles(baked)
		processed_meshes += 1
		if processed_meshes % 8 == 0:
			set_meta("gate_vertex_colour_meshes_processed", processed_meshes)
			await get_tree().process_frame
	set_meta("gate_vertex_colour_meshes_processed", processed_meshes)
	set_meta("gate_vertex_colours_enabled", true)
	set_meta("gate_vertex_colour_mesh_count", mesh_count)
	set_meta("gate_vertex_colour_vertex_count", vertex_count)
	set_meta("gate_vertex_colour_triangle_count_before", triangle_count_before)
	set_meta("gate_vertex_colour_triangle_count_after", triangle_count_after)
	set_meta("gate_vertex_colour_triangle_counts_preserved", triangle_count_before == triangle_count_after)
	set_meta("gate_vertex_colour_multimesh_batches_preserved", true)
	set_meta("gate_vertex_colour_textures_used", false)
	set_meta("gate_vertex_colour_style", "smooth_multi_stop_same_hue_material_gradients")
	set_meta("gate_vertex_colour_gradient_stop_count", 7)
	set_meta("gate_vertex_colour_gradient_factor_min", 0.64)
	set_meta("gate_vertex_colour_gradient_factor_max", 1.18)
	set_meta("gate_vertex_colour_gradient_axis_mode", "longest_surface_axis_with_face_orientation_response")

func _build_vertex_colour_mesh(source_mesh: Mesh) -> ArrayMesh:
	var output := ArrayMesh.new()
	for surface_index in range(source_mesh.get_surface_count()):
		var source_arrays := source_mesh.surface_get_arrays(surface_index)
		if source_arrays.is_empty():
			continue
		var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
		if source_vertices.size() < 3:
			continue
		var source_material := source_mesh.surface_get_material(surface_index)
		var base_colour := Color.WHITE
		if source_material is StandardMaterial3D:
			base_colour = (source_material as StandardMaterial3D).albedo_color

		# Derive one smooth gradient direction from this existing mesh surface.
		# The original vertex/index topology is untouched; no subdivision or
		# extra geometry is introduced to create the tonal transitions.
		var minimum_point: Vector3 = source_vertices[0]
		var maximum_point: Vector3 = source_vertices[0]
		for point_value in source_vertices:
			var point: Vector3 = point_value
			minimum_point = minimum_point.min(point)
			maximum_point = maximum_point.max(point)
		var extent := maximum_point - minimum_point
		var gradient_axis := 0
		if extent.y > extent.x and extent.y >= extent.z:
			gradient_axis = 1
		elif extent.z > extent.x and extent.z > extent.y:
			gradient_axis = 2
		var gradient_minimum := minimum_point[gradient_axis]
		var gradient_extent := extent[gradient_axis]
		var source_normals: PackedVector3Array = source_arrays[Mesh.ARRAY_NORMAL] if source_arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()

		var colours := PackedColorArray()
		colours.resize(source_vertices.size())
		for vertex_index in range(source_vertices.size()):
			var point: Vector3 = source_vertices[vertex_index]
			var gradient_position := 0.5
			if gradient_extent > 0.00001:
				gradient_position = clampf((point[gradient_axis] - gradient_minimum) / gradient_extent, 0.0, 1.0)
			var gradient_factor := _sample_multi_stop_gate_gradient(gradient_position)
			var normal := source_normals[vertex_index] if source_normals.size() == source_vertices.size() else Vector3.UP
			# Small orientation response supports the broad colour gradient:
			# upward faces lift slightly, undersides and reverse faces stay deeper.
			var face_response := (
				1.0
				+ maxf(normal.y, 0.0) * 0.060
				- maxf(-normal.y, 0.0) * 0.045
				+ maxf(normal.z, 0.0) * 0.045
				- maxf(-normal.z, 0.0) * 0.030
			)
			var factor := clampf(gradient_factor * face_response, 0.58, 1.28)
			colours[vertex_index] = Color(
				clampf(base_colour.r * factor, 0.0, 1.0),
				clampf(base_colour.g * factor, 0.0, 1.0),
				clampf(base_colour.b * factor, 0.0, 1.0), 1.0)

		# Duplicate the original surface arrays so index buffers, normals, UVs,
		# tangents and every other supported channel remain unchanged.
		var coloured_arrays: Array = source_arrays.duplicate()
		coloured_arrays[Mesh.ARRAY_COLOR] = colours
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, coloured_arrays)
		var output_material: StandardMaterial3D
		if source_material is StandardMaterial3D:
			output_material = (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			output_material = StandardMaterial3D.new()
		output_material.vertex_color_use_as_albedo = true
		output.surface_set_material(output.get_surface_count() - 1, output_material)
	return output if output.get_surface_count() > 0 else null


func _sample_multi_stop_gate_gradient(gradient_position: float) -> float:
	# Seven smooth same-hue tonal stops create a visibly richer material
	# gradient while preserving the source gold, bronze and black colour families.
	if gradient_position <= 0.14:
		return _smooth_gate_gradient_lerp(0.14, 0.64, 0.82, gradient_position)
	if gradient_position <= 0.30:
		return _smooth_gate_gradient_lerp(0.16, 0.82, 1.08, gradient_position - 0.14)
	if gradient_position <= 0.48:
		return _smooth_gate_gradient_lerp(0.18, 1.08, 0.91, gradient_position - 0.30)
	if gradient_position <= 0.66:
		return _smooth_gate_gradient_lerp(0.18, 0.91, 1.18, gradient_position - 0.48)
	if gradient_position <= 0.84:
		return _smooth_gate_gradient_lerp(0.18, 1.18, 0.78, gradient_position - 0.66)
	return _smooth_gate_gradient_lerp(0.16, 0.78, 1.04, gradient_position - 0.84)


func _smooth_gate_gradient_lerp(segment_length: float, from_value: float, to_value: float, segment_position: float) -> float:
	var t := clampf(segment_position / maxf(segment_length, 0.00001), 0.0, 1.0)
	var smooth_t := t * t * (3.0 - 2.0 * t)
	return lerpf(from_value, to_value, smooth_t)

func _count_mesh_vertices(mesh: Mesh) -> int:
	var total := 0
	for surface_index in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface_index)
		if arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total

func _count_mesh_triangles(mesh: Mesh) -> int:
	var total := 0
	for surface_index in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface_index)
		var index_array := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		if not index_array.is_empty():
			total += int(float(index_array.size()) / 3.0)
		elif arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			total += int(float((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3.0)
	return total

func _optimize_gate_shadow_casters() -> void:
	var retained_shadow_casters := 0
	var disabled_shadow_casters := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null:
			continue
		var component_name := String(instance.name)
		var keep_shadow := (
			component_name.begins_with("Gate_Support_Pier")
			or component_name.begins_with("Gate_Pier_Foundation")
			or component_name.begins_with("Gate_Pier_Bottom_Step")
			or component_name.begins_with("Gate_Pier_Base_Collar")
			or component_name.begins_with("Gate_Pier_Upper_Collar")
			or component_name.begins_with("Gate_Pier_Capital_Abacus")
			or component_name.begins_with("Gate_Pier_Cap_Crown")
			or component_name.contains("Perimeter_Rail")
			or component_name.contains("Cross_Rail")
			or component_name.contains("Tie_Rail_Core")
			or component_name.contains("Structural_Brace")
			or component_name.contains("Hinge_Barrel")
			or component_name.contains("Hinge_Leaf")
			or component_name.contains("Stile")
		)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if keep_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if keep_shadow:
			retained_shadow_casters += 1
		else:
			disabled_shadow_casters += 1
	# Repeated small hardware stays batched and does not each submit a shadow.
	for node in find_children("*", "MultiMeshInstance3D", true, false):
		var instance := node as MultiMeshInstance3D
		if instance == null:
			continue
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disabled_shadow_casters += 1
	set_meta("gate_shadow_casters_retained", retained_shadow_casters)
	set_meta("gate_shadow_casters_disabled", disabled_shadow_casters)
	set_meta("gate_shadow_policy", "structural_surfaces_only_repeated_detail_shadows_disabled")

func _pier_material(hex_colour: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex_colour)
	material.roughness = 0.62 if Color(hex_colour).r > 0.35 else 0.82
	material.metallic = 0.42 if Color(hex_colour).r > 0.35 else 0.18
	return material

func _add_pier_box(node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
	var cache_key := "%s:%d" % [str(dimensions), material.get_instance_id()]
	var mesh := _pier_box_mesh_cache.get(cache_key) as BoxMesh
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = dimensions
		mesh.material = material
		_pier_box_mesh_cache[cache_key] = mesh
	var is_structural := node_name in [
		"Gate_Pier_Foundation", "Gate_Pier_Bottom_Step", "Gate_Support_Pier",
		"Gate_Pier_Base_Collar", "Gate_Pier_Upper_Collar",
		"Gate_Pier_Capital_Abacus", "Gate_Pier_Cap_Crown"
	]
	if is_structural:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "%s_%s" % [node_name, "Left" if local_position.x < 0.0 else "Right"]
		mesh_instance.mesh = mesh
		mesh_instance.position = local_position
		add_child(mesh_instance)
		_pier_structural_component_count += 1
		return
	_queue_pier_detail_batch(node_name, mesh, Transform3D(Basis.IDENTITY, local_position))

func _add_pier_cylinder(node_name: String, radius: float, depth: float, local_position: Vector3, material: Material) -> void:
	var cache_key := "%.5f:%.5f:%d" % [radius, depth, material.get_instance_id()]
	var mesh := _pier_cylinder_mesh_cache.get(cache_key) as CylinderMesh
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = depth
		mesh.radial_segments = 12
		mesh.rings = 1
		mesh.material = material
		_pier_cylinder_mesh_cache[cache_key] = mesh
	_queue_pier_detail_batch(node_name, mesh, Transform3D(Basis.IDENTITY, local_position))

func _queue_pier_detail_batch(component_name: String, mesh: Mesh, local_transform: Transform3D) -> void:
	var cache_key := str(mesh.get_instance_id())
	var entry: Dictionary = _pier_detail_batches.get(cache_key, {})
	if entry.is_empty():
		entry = {"mesh": mesh, "transforms": [], "component_name": component_name}
	var transforms: Array = entry["transforms"]
	transforms.append(local_transform)
	entry["transforms"] = transforms
	_pier_detail_batches[cache_key] = entry
	_pier_detail_component_count += 1

func _flush_pier_detail_batches() -> void:
	var batch_index := 0
	for cache_key in _pier_detail_batches:
		var entry: Dictionary = _pier_detail_batches[cache_key]
		var transforms: Array = entry["transforms"]
		var multi_mesh := MultiMesh.new()
		multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
		multi_mesh.mesh = entry["mesh"] as Mesh
		multi_mesh.instance_count = transforms.size()
		for index in range(transforms.size()):
			multi_mesh.set_instance_transform(index, transforms[index] as Transform3D)
		var instance := MultiMeshInstance3D.new()
		instance.name = "Gate_Pier_Detail_Batch_%02d" % batch_index
		instance.multimesh = multi_mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		batch_index += 1
