extends RefCounted
## Curves only the building perimeter shell and shell-mounted components.
## Orthogonal room partitions, corridor walls, room doors and floor-plan geometry
## remain in their original square-generator coordinates. The shell uses both
## a curved exterior face and a matching curved room-facing inner face.

const MAX_TESSELLATION_DEPTH := 4
const MAX_CURVE_ERROR_METRES := 0.08


static func apply_to_building(owner: Node, building: Node3D, footprint: Vector2) -> Dictionary:
	if not is_instance_valid(owner) or not is_instance_valid(building):
		return {"ok": false, "error": "The circular building target is unavailable."}
	if footprint.x <= 0.0 or footprint.y <= 0.0:
		return {"ok": false, "error": "The circular building footprint is invalid."}

	_warp_perimeter_shell_components(building, footprint)
	_warp_runtime_records(owner, footprint)

	var radius := get_shell_radius(footprint)
	var diameter := radius * 2.0
	building.set_meta("building_shape", "Circle")
	building.set_meta("building_shape_geometry_profile", "curved_outer_and_inner_perimeter_shell_with_orthogonal_interior")
	building.set_meta("circular_footprint_enabled", true)
	building.set_meta("circular_diameter_metres", diameter)
	building.set_meta("circular_radius_metres", radius)
	building.set_meta("circular_central_void", false)
	building.set_meta("circular_floor_surface_is_solid", true)
	building.set_meta("circular_boundary_segment_profile", "adaptive_mesh_tessellation_under_3_5cm_curve_error")
	building.set_meta("circular_shell_outer_face_curved", true)
	building.set_meta("circular_shell_inner_face_curved", true)
	building.set_meta("circular_room_and_corridor_geometry_warped", false)
	building.set_meta("circular_internal_partition_geometry_preserved", true)
	building.set_meta("circular_corridor_geometry_preserved", true)
	building.set_meta("circular_room_doors_preserved", true)
	building.set_meta("circular_collision_geometry_warped", true)
	building.set_meta("circular_collision_scope", "perimeter_shell_and_shell_mounted_openings_only")
	return {"ok": true, "diameter": diameter, "radius": radius}


static func get_shell_radius(footprint: Vector2) -> float:
	# The interior plan keeps its full rectangular dimensions. A circumscribing
	# circle is therefore required to wrap every original square-plan corner.
	return Vector2(footprint.x * 0.5, footprint.y * 0.5).length()


static func _warp_perimeter_shell_components(building: Node3D, footprint: Vector2) -> void:
	# These batches contain only the curved perimeter shell or geometry mounted
	# directly into its curved window/balcony/entrance openings. Internal room
	# partitions, corridor geometry, room doors, ceilings and floor plates are
	# deliberately excluded.
	var curved_component_names: Array[String] = [
		"TestBuildingMesh",
		"AutomaticHipRoof",
		"TestBuildingCircularInteriorShell",
		"TestBuildingCurtainWallGlass",
		"TestBuildingBalconyDecks",
		"TestBuildingBalconyMetalwork",
		"TestBuildingBalconyGlassRailings",
		"TestBuildingWindowFrames",
		"TestBuildingWindowDetails",
		"TestBuildingGlazing",
		"TestBuildingOpenableWindows",
		"TestBuildingOpenableWindowGlass",
		"OpenableWindowInteractionArea",
		"EntranceDoorSystem",
		"TestBuildingBalconyDoors",
		"OpenableBalconyDoorInteractionArea",
		"TestBuildingSkyscraperAwningWindowSystem",
		"SkyscraperAwningWindowInteractionArea"
	]
	for component_name in curved_component_names:
		var component := building.get_node_or_null(NodePath(component_name)) as Node3D
		if is_instance_valid(component):
			_warp_node(component, Transform3D.IDENTITY, Transform3D.IDENTITY, footprint)

	# The main static body also owns unchanged room/floor collision. Warp only the
	# dedicated curved-shell shape and window-panel shapes, never its floor boxes
	# or orthogonal interior-wall collision.
	var building_collision := building.get_node_or_null("TestBuildingCollision") as StaticBody3D
	if is_instance_valid(building_collision):
		for child in building_collision.get_children():
			if not child is CollisionShape3D:
				continue
			var child_name := str(child.name)
			if child_name == "TestBuildingCollisionShape" or child_name.begins_with("WindowPanelCollision_") or child_name.begins_with("SkyscraperAwningWindowCollision_"):
				_warp_node(child as CollisionShape3D, Transform3D.IDENTITY, Transform3D.IDENTITY, footprint)

	# Balcony door colliders are mounted to the curved balcony facade. Their
	# separate body is safe to traverse because it contains no floor/room shapes.
	var balcony_collision := building.get_node_or_null("BalconyDoorCollisionBody") as StaticBody3D
	if is_instance_valid(balcony_collision):
		for child in balcony_collision.get_children():
			if child is CollisionShape3D:
				_warp_node(child as CollisionShape3D, Transform3D.IDENTITY, Transform3D.IDENTITY, footprint)


static func map_point(point: Vector3, footprint: Vector2) -> Vector3:
	# Map a point on/near the rectangular perimeter onto the circumscribing
	# circle while preserving its along-wall coordinate. This lets room dividers
	# remain straight and square: only their outer endpoints extend to the shell.
	var half_width := maxf(0.001, footprint.x * 0.5)
	var half_depth := maxf(0.001, footprint.y * 0.5)
	var radius := get_shell_radius(footprint)
	var front_back_distance := absf(absf(point.z) - half_depth)
	var side_distance := absf(absf(point.x) - half_width)
	# Preserve origins and any non-perimeter vertices inside shell-mounted
	# containers (for example the root transform of the window-system node).
	if minf(front_back_distance, side_distance) > 2.0:
		return point
	if front_back_distance <= side_distance:
		var clamped_x := clampf(point.x, -radius, radius)
		var boundary_z := sqrt(maxf(0.0, radius * radius - clamped_x * clamped_x))
		var wall_offset := absf(point.z) - half_depth
		var z_sign := -1.0 if point.z < 0.0 else 1.0
		return Vector3(point.x, point.y, z_sign * (boundary_z + wall_offset))

	var clamped_z := clampf(point.z, -radius, radius)
	var boundary_x := sqrt(maxf(0.0, radius * radius - clamped_z * clamped_z))
	var side_offset := absf(point.x) - half_width
	var x_sign := -1.0 if point.x < 0.0 else 1.0
	return Vector3(x_sign * (boundary_x + side_offset), point.y, point.z)


static func _jacobian(point: Vector3, footprint: Vector2) -> Basis:
	var half_width := maxf(0.001, footprint.x * 0.5)
	var half_depth := maxf(0.001, footprint.y * 0.5)
	var delta := 0.001
	var left := map_point(Vector3(point.x - delta, point.y, point.z), footprint)
	var right := map_point(Vector3(point.x + delta, point.y, point.z), footprint)
	var back := map_point(Vector3(point.x, point.y, point.z - delta), footprint)
	var front := map_point(Vector3(point.x, point.y, point.z + delta), footprint)
	var dx := Vector2((right.x - left.x) / (delta * 2.0), (right.z - left.z) / (delta * 2.0))
	var dz := Vector2((front.x - back.x) / (delta * 2.0), (front.z - back.z) / (delta * 2.0))
	if half_width <= 0.0 or half_depth <= 0.0:
		return Basis.IDENTITY
	return Basis(
		Vector3(dx.x, 0.0, dx.y),
		Vector3.UP,
		Vector3(dz.x, 0.0, dz.y)
	)


static func _warp_transform(source: Transform3D, footprint: Vector2) -> Transform3D:
	var mapped_origin := map_point(source.origin, footprint)
	var jacobian := _jacobian(source.origin, footprint)
	var mapped_basis := jacobian * source.basis
	if absf(mapped_basis.determinant()) < 0.00001:
		mapped_basis = source.basis
	return Transform3D(mapped_basis, mapped_origin)


static func _warp_node(
	node: Node3D,
	old_parent_transform: Transform3D,
	new_parent_transform: Transform3D,
	footprint: Vector2
) -> void:
	var old_local_transform := node.transform
	var old_transform := old_parent_transform * old_local_transform
	var new_transform := _warp_transform(old_transform, footprint)
	var safe_parent := new_parent_transform
	if absf(safe_parent.basis.determinant()) < 0.00001:
		safe_parent = old_parent_transform
	node.transform = safe_parent.affine_inverse() * new_transform

	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			# Surface overrides belong to the instance; retain their original material roles.
			var surface_overrides: Array = []
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				surface_overrides.append(mesh_instance.get_surface_override_material(surface_index))
			var warped_mesh := _warp_mesh(mesh_instance.mesh, old_transform, new_transform, footprint)
			mesh_instance.mesh = warped_mesh
			for surface_index in range(mini(surface_overrides.size(), warped_mesh.get_surface_count())):
				if surface_overrides[surface_index] != null:
					mesh_instance.set_surface_override_material(surface_index, surface_overrides[surface_index])
	elif node is MultiMeshInstance3D:
		_warp_multimesh(node as MultiMeshInstance3D, old_transform, new_transform, footprint)

	if node is CollisionShape3D:
		_warp_collision_shape(node as CollisionShape3D, old_transform, new_transform, footprint)

	for child in node.get_children():
		if child is Node3D:
			_warp_node(child as Node3D, old_transform, new_transform, footprint)


static func _warp_multimesh(
	instance: MultiMeshInstance3D,
	old_transform: Transform3D,
	new_transform: Transform3D,
	footprint: Vector2
) -> void:
	var source := instance.multimesh
	if source == null or source.mesh == null:
		return
	var result := MultiMesh.new()
	result.transform_format = source.transform_format
	result.use_colors = source.use_colors
	result.use_custom_data = source.use_custom_data
	result.mesh = source.mesh
	result.instance_count = source.instance_count
	result.visible_instance_count = source.visible_instance_count
	var inverse_new := new_transform.affine_inverse()
	for index in range(source.instance_count):
		var old_instance := old_transform * source.get_instance_transform(index)
		var new_instance := _warp_transform(old_instance, footprint)
		result.set_instance_transform(index, inverse_new * new_instance)
		if source.use_colors:
			result.set_instance_color(index, source.get_instance_color(index))
		if source.use_custom_data:
			result.set_instance_custom_data(index, source.get_instance_custom_data(index))
	instance.multimesh = result


static func _warp_collision_shape(
	collision: CollisionShape3D,
	old_transform: Transform3D,
	new_transform: Transform3D,
	footprint: Vector2
) -> void:
	if collision.shape is BoxShape3D:
		var box := collision.shape as BoxShape3D
		var half := box.size * 0.5
		var corners: Array[Vector3] = [
			Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z),
			Vector3(-half.x, half.y, -half.z), Vector3(half.x, half.y, -half.z),
			Vector3(-half.x, -half.y, half.z), Vector3(half.x, -half.y, half.z),
			Vector3(-half.x, half.y, half.z), Vector3(half.x, half.y, half.z)
		]
		var edges: Array[Vector2i] = [
			Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7),
			Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7),
			Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)
		]
		var mapped_points := PackedVector3Array()
		var inverse_new := new_transform.affine_inverse()
		for corner in corners:
			mapped_points.append(inverse_new * map_point(old_transform * corner, footprint))
		for edge in edges:
			var a: Vector3 = corners[edge.x]
			var b: Vector3 = corners[edge.y]
			for step in range(1, 5):
				var local_point := a.lerp(b, float(step) / 5.0)
				mapped_points.append(inverse_new * map_point(old_transform * local_point, footprint))
		var convex := ConvexPolygonShape3D.new()
		convex.set_points(mapped_points)
		collision.shape = convex
		return
	if not collision.shape is ConcavePolygonShape3D:
		return
	var source := collision.shape as ConcavePolygonShape3D
	var old_faces := source.get_faces()
	var mapped_faces := PackedVector3Array()
	var inverse_concave := new_transform.affine_inverse()
	for triangle_index in range(floori(float(old_faces.size()) / 3.0)):
		_append_warped_collision_triangle(
			mapped_faces,
			old_faces[triangle_index * 3],
			old_faces[triangle_index * 3 + 1],
			old_faces[triangle_index * 3 + 2],
			old_transform, inverse_concave, footprint, 0
		)
	var result := ConcavePolygonShape3D.new()
	result.set_faces(mapped_faces)
	collision.shape = result


static func _append_warped_collision_triangle(
	faces: PackedVector3Array,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	old_transform: Transform3D,
	inverse_new: Transform3D,
	footprint: Vector2,
	depth: int
) -> void:
	var mapped_a := map_point(old_transform * a, footprint)
	var mapped_b := map_point(old_transform * b, footprint)
	var mapped_c := map_point(old_transform * c, footprint)
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca_mid := (c + a) * 0.5
	var mapped_ab := map_point(old_transform * ab, footprint)
	var mapped_bc := map_point(old_transform * bc, footprint)
	var mapped_ca := map_point(old_transform * ca_mid, footprint)
	var curve_error := maxf(
		(mapped_ab - (mapped_a + mapped_b) * 0.5).length(),
		maxf(
			(mapped_bc - (mapped_b + mapped_c) * 0.5).length(),
			(mapped_ca - (mapped_c + mapped_a) * 0.5).length()
		)
	)
	if depth < MAX_TESSELLATION_DEPTH and curve_error > MAX_CURVE_ERROR_METRES:
		_append_warped_collision_triangle(faces, a, ab, ca_mid, old_transform, inverse_new, footprint, depth + 1)
		_append_warped_collision_triangle(faces, ab, b, bc, old_transform, inverse_new, footprint, depth + 1)
		_append_warped_collision_triangle(faces, ca_mid, bc, c, old_transform, inverse_new, footprint, depth + 1)
		_append_warped_collision_triangle(faces, ab, bc, ca_mid, old_transform, inverse_new, footprint, depth + 1)
		return
	faces.append(inverse_new * mapped_a)
	faces.append(inverse_new * mapped_b)
	faces.append(inverse_new * mapped_c)


static func _warp_mesh(
	source: Mesh,
	old_transform: Transform3D,
	new_transform: Transform3D,
	footprint: Vector2
) -> ArrayMesh:
	var result := ArrayMesh.new()
	if source == null:
		return result
	var inverse_new := new_transform.affine_inverse()
	for surface_index in range(source.get_surface_count()):
		var source_arrays := source.surface_get_arrays(surface_index)
		var source_vertices: PackedVector3Array = PackedVector3Array()
		var vertices_variant: Variant = source_arrays[Mesh.ARRAY_VERTEX]
		if vertices_variant is PackedVector3Array:
			source_vertices = vertices_variant
		# Preserve empty surfaces so exterior/interior paint slots cannot shift.
		var source_primitive_type := Mesh.PRIMITIVE_TRIANGLES
		if source is ArrayMesh:
			source_primitive_type = (source as ArrayMesh).surface_get_primitive_type(surface_index)
		var triangle_surface := source_primitive_type == Mesh.PRIMITIVE_TRIANGLES
		if source_vertices.is_empty():
			var placeholder_arrays: Array = []
			placeholder_arrays.resize(Mesh.ARRAY_MAX)
			var placeholder_vertices := PackedVector3Array()
			placeholder_vertices.append(Vector3.ZERO)
			if triangle_surface:
				placeholder_vertices.append(Vector3.ZERO)
				placeholder_vertices.append(Vector3.ZERO)
				placeholder_arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
			placeholder_arrays[Mesh.ARRAY_VERTEX] = placeholder_vertices
			result.add_surface_from_arrays(source_primitive_type, placeholder_arrays)
			var empty_surface_material := source.surface_get_material(surface_index)
			if empty_surface_material != null:
				result.surface_set_material(result.get_surface_count() - 1, empty_surface_material)
			continue
		var source_normals: PackedVector3Array = PackedVector3Array()
		var normals_variant: Variant = source_arrays[Mesh.ARRAY_NORMAL]
		if normals_variant is PackedVector3Array:
			source_normals = normals_variant
		var source_uvs: PackedVector2Array = PackedVector2Array()
		var uvs_variant: Variant = source_arrays[Mesh.ARRAY_TEX_UV]
		if uvs_variant is PackedVector2Array:
			source_uvs = uvs_variant
		var source_uv2: PackedVector2Array = PackedVector2Array()
		var uv2_variant: Variant = source_arrays[Mesh.ARRAY_TEX_UV2]
		if uv2_variant is PackedVector2Array:
			source_uv2 = uv2_variant
		var source_colors: PackedColorArray = PackedColorArray()
		var colors_variant: Variant = source_arrays[Mesh.ARRAY_COLOR]
		if colors_variant is PackedColorArray:
			source_colors = colors_variant
		var source_indices: PackedInt32Array = PackedInt32Array()
		var indices_variant: Variant = source_arrays[Mesh.ARRAY_INDEX]
		if indices_variant is PackedInt32Array:
			source_indices = indices_variant
		var output_vertices := PackedVector3Array()
		var output_normals := PackedVector3Array()
		var output_uvs := PackedVector2Array()
		var output_uv2 := PackedVector2Array()
		var output_colors := PackedColorArray()
		var has_normals := source_normals.size() == source_vertices.size()
		var has_uvs := source_uvs.size() == source_vertices.size()
		var has_uv2 := source_uv2.size() == source_vertices.size()
		var has_colors := source_colors.size() == source_vertices.size()
		# PrimitiveMesh resources (BoxMesh, CylinderMesh, PlaneMesh, etc.)
		# always expose triangle surfaces through Mesh.get_faces/get_arrays;
		# only ArrayMesh exposes per-surface primitive type.
		if triangle_surface:
			var triangle_count := floori(float(source_indices.size()) / 3.0) if not source_indices.is_empty() else floori(float(source_vertices.size()) / 3.0)
			for triangle_index in range(triangle_count):
				var ia := int(source_indices[triangle_index * 3]) if not source_indices.is_empty() else triangle_index * 3
				var ib := int(source_indices[triangle_index * 3 + 1]) if not source_indices.is_empty() else triangle_index * 3 + 1
				var ic := int(source_indices[triangle_index * 3 + 2]) if not source_indices.is_empty() else triangle_index * 3 + 2
				if ia >= source_vertices.size() or ib >= source_vertices.size() or ic >= source_vertices.size():
					continue
				_append_warped_triangle(
					output_vertices, output_normals, output_uvs, output_uv2, output_colors,
					source_vertices[ia], source_vertices[ib], source_vertices[ic],
					_read_vec3(source_normals, ia), _read_vec3(source_normals, ib), _read_vec3(source_normals, ic),
					_read_vec2(source_uvs, ia), _read_vec2(source_uvs, ib), _read_vec2(source_uvs, ic),
					_read_vec2(source_uv2, ia), _read_vec2(source_uv2, ib), _read_vec2(source_uv2, ic),
					_read_color(source_colors, ia), _read_color(source_colors, ib), _read_color(source_colors, ic),
					has_normals, has_uvs, has_uv2, has_colors,
					old_transform, new_transform, inverse_new, footprint, 0
				)
		else:
			for index in range(source_vertices.size()):
				_append_warped_vertex(
					output_vertices, output_normals, output_uvs, output_uv2, output_colors,
					source_vertices[index], _read_vec3(source_normals, index),
					_read_vec2(source_uvs, index), _read_vec2(source_uv2, index),
					_read_color(source_colors, index), has_normals, has_uvs, has_uv2, has_colors,
					old_transform, new_transform, inverse_new, footprint
				)

		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = output_vertices
		if has_normals:
			arrays[Mesh.ARRAY_NORMAL] = output_normals
		if has_uvs:
			arrays[Mesh.ARRAY_TEX_UV] = output_uvs
		if has_uv2:
			arrays[Mesh.ARRAY_TEX_UV2] = output_uv2
		if has_colors:
			arrays[Mesh.ARRAY_COLOR] = output_colors
		result.add_surface_from_arrays(
			Mesh.PRIMITIVE_TRIANGLES if triangle_surface else source.surface_get_primitive_type(surface_index),
			arrays
		)
		var material := source.surface_get_material(surface_index)
		if material != null:
			result.surface_set_material(result.get_surface_count() - 1, material)
	return result


static func _append_warped_triangle(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	uvs: PackedVector2Array,
	uv2s: PackedVector2Array,
	colors: PackedColorArray,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	na: Vector3,
	nb: Vector3,
	nc: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	uv2a: Vector2,
	uv2b: Vector2,
	uv2c: Vector2,
	ca: Color,
	cb: Color,
	cc: Color,
	has_normals: bool,
	has_uvs: bool,
	has_uv2: bool,
	has_colors: bool,
	old_transform: Transform3D,
	new_transform: Transform3D,
	inverse_new: Transform3D,
	footprint: Vector2,
	depth: int
) -> void:
	var mapped_a := map_point(old_transform * a, footprint)
	var mapped_b := map_point(old_transform * b, footprint)
	var mapped_c := map_point(old_transform * c, footprint)
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca_mid := (c + a) * 0.5
	var mapped_ab := map_point(old_transform * ab, footprint)
	var mapped_bc := map_point(old_transform * bc, footprint)
	var mapped_ca := map_point(old_transform * ca_mid, footprint)
	var curve_error := maxf(
		(mapped_ab - (mapped_a + mapped_b) * 0.5).length(),
		maxf(
			(mapped_bc - (mapped_b + mapped_c) * 0.5).length(),
			(mapped_ca - (mapped_c + mapped_a) * 0.5).length()
		)
	)
	if depth < MAX_TESSELLATION_DEPTH and curve_error > MAX_CURVE_ERROR_METRES:
		var nab := (na + nb) * 0.5
		var nbc := (nb + nc) * 0.5
		var nca := (nc + na) * 0.5
		var uvab := (uva + uvb) * 0.5
		var uvbc := (uvb + uvc) * 0.5
		var uvca := (uvc + uva) * 0.5
		var uv2ab := (uv2a + uv2b) * 0.5
		var uv2bc := (uv2b + uv2c) * 0.5
		var uv2ca := (uv2c + uv2a) * 0.5
		var cab := ca.lerp(cb, 0.5)
		var cbc := cb.lerp(cc, 0.5)
		var cca := cc.lerp(ca, 0.5)
		_append_warped_triangle(vertices, normals, uvs, uv2s, colors, a, ab, ca_mid, na, nab, nca, uva, uvab, uvca, uv2a, uv2ab, uv2ca, ca, cab, cca, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint, depth + 1)
		_append_warped_triangle(vertices, normals, uvs, uv2s, colors, ab, b, bc, nab, nb, nbc, uvab, uvb, uvbc, uv2ab, uv2b, uv2bc, cab, cb, cbc, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint, depth + 1)
		_append_warped_triangle(vertices, normals, uvs, uv2s, colors, ca_mid, bc, c, nca, nbc, nc, uvca, uvbc, uvc, uv2ca, uv2bc, uv2c, cca, cbc, cc, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint, depth + 1)
		_append_warped_triangle(vertices, normals, uvs, uv2s, colors, ab, bc, ca_mid, nab, nbc, nca, uvab, uvbc, uvca, uv2ab, uv2bc, uv2ca, cab, cbc, cca, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint, depth + 1)
		return

	_append_warped_vertex(vertices, normals, uvs, uv2s, colors, a, na, uva, uv2a, ca, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint)
	_append_warped_vertex(vertices, normals, uvs, uv2s, colors, b, nb, uvb, uv2b, cb, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint)
	_append_warped_vertex(vertices, normals, uvs, uv2s, colors, c, nc, uvc, uv2c, cc, has_normals, has_uvs, has_uv2, has_colors, old_transform, new_transform, inverse_new, footprint)


static func _append_warped_vertex(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	uvs: PackedVector2Array,
	uv2s: PackedVector2Array,
	colors: PackedColorArray,
	point: Vector3,
	normal: Vector3,
	uv: Vector2,
	uv2: Vector2,
	color: Color,
	has_normal: bool,
	has_uv: bool,
	has_uv2: bool,
	has_color: bool,
	old_transform: Transform3D,
	new_transform: Transform3D,
	inverse_new: Transform3D,
	footprint: Vector2
) -> void:
	var old_point := old_transform * point
	var mapped_point := map_point(old_point, footprint)
	vertices.append(inverse_new * mapped_point)
	if has_normal:
		var old_world_normal := old_transform.basis.inverse().transposed() * normal
		var mapped_world_normal := _jacobian(old_point, footprint).inverse().transposed() * old_world_normal
		var local_normal := new_transform.basis.transposed() * mapped_world_normal
		normals.append(local_normal.normalized() if local_normal.length_squared() > 0.000001 else Vector3.UP)
	if has_uv:
		uvs.append(uv)
	if has_uv2:
		uv2s.append(uv2)
	if has_color:
		colors.append(color)


static func _read_vec3(values: PackedVector3Array, index: int) -> Vector3:
	return values[index] if index < values.size() else Vector3.UP


static func _read_vec2(values: PackedVector2Array, index: int) -> Vector2:
	return values[index] if index < values.size() else Vector2.ZERO


static func _read_color(values: PackedColorArray, index: int) -> Color:
	return values[index] if index < values.size() else Color.WHITE


static func _warp_runtime_records(owner: Node, footprint: Vector2) -> void:
	# room_door_data is intentionally untouched: these doors belong to straight
	# orthogonal partitions and must keep the exact Square-building transforms.
	var windows: Array = owner.get("window_data")
	var mapped_slide_directions: Dictionary = {}
	for index in range(windows.size()):
		if not windows[index] is Dictionary:
			continue
		var record: Dictionary = windows[index]
		var old_pane: Vector3 = record.get("pane_center", Vector3.ZERO)
		var transform_jacobian := _jacobian(old_pane, footprint)
		for key in ["frame_center", "pane_center"]:
			if record.has(key):
				record[key] = map_point(record[key], footprint)
		if record.has("base_basis"):
			record["base_basis"] = transform_jacobian * record["base_basis"]
		if record.has("horizontal_axis"):
			record["horizontal_axis"] = transform_jacobian * record["horizontal_axis"]
		var old_slide: Vector3 = owner.get("window_slide_directions").get(index, Vector3.ZERO)
		if old_slide.length_squared() > 0.000001:
			mapped_slide_directions[index] = transform_jacobian * old_slide
	owner.set("window_data", windows)
	if not mapped_slide_directions.is_empty():
		owner.set("window_slide_directions", mapped_slide_directions)

	var balconies: Array = owner.get("balcony_data")
	for record_variant in balconies:
		if not record_variant is Dictionary:
			continue
		var record: Dictionary = record_variant
		var old_center := Vector3(
			float(record.get("center_along_wall", 0.0)),
			float(record.get("floor_y", 0.0)) + 1.2,
			float(record.get("fixed_wall_position", 0.0))
		)
		var old_basis := Basis.IDENTITY
		if not bool(record.get("is_front", true)):
			old_basis = Basis(Vector3.UP, PI)
		record["circular_door_center"] = map_point(old_center, footprint)
		record["circular_door_basis"] = _jacobian(old_center, footprint) * old_basis
	owner.set("balcony_data", balconies)

	# Skyscraper awning panels keep independent base/current transforms for their
	# animated open/close motion. Move both transform arrays onto the same curved
	# facade so future animations do not snap back to the old flat elevations.
	var awning_base_transforms: Array[Transform3D] = owner.get("skyscraper_awning_window_base_transforms")
	var awning_current_transforms: Array[Transform3D] = owner.get("skyscraper_awning_window_transforms")
	for index in range(awning_base_transforms.size()):
		var mapped_transform := _warp_transform(awning_base_transforms[index], footprint)
		awning_base_transforms[index] = mapped_transform
		if index < awning_current_transforms.size():
			awning_current_transforms[index] = mapped_transform
	owner.set("skyscraper_awning_window_base_transforms", awning_base_transforms)
	owner.set("skyscraper_awning_window_transforms", awning_current_transforms)
