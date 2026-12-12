extends RefCounted
## Binds imported Tencent garment meshes to an existing character rig.
## Garment geometry and materials remain authored in the source GLB; this
## adapter only fits the imported mesh and supplies skeletal skin weights.

const T_SHIRT_SCENE: PackedScene = preload("res://assets/characters/realistic/T-shirt.glb")

const BONE_SEGMENTS := [
	["spine_01", "pelvis", "spine_01"],
	["spine_02", "spine_01", "spine_02"],
	["spine_03", "spine_02", "spine_03"],
	["neck_01", "spine_03", "neck_01"],
	["clavicle_l", "spine_03", "clavicle_l"],
	["upperarm_l", "clavicle_l", "upperarm_l"],
	["lowerarm_l", "upperarm_l", "lowerarm_l"],
	["clavicle_r", "spine_03", "clavicle_r"],
	["upperarm_r", "clavicle_r", "upperarm_r"],
	["lowerarm_r", "upperarm_r", "lowerarm_r"]
]


static func equip_t_shirt(character_root: Node3D) -> MeshInstance3D:
	if not is_instance_valid(character_root):
		return null

	var body_mesh := _find_skinned_mesh(character_root)
	var skeleton := _find_skeleton(character_root)
	if body_mesh == null or skeleton == null or body_mesh.skin == null:
		push_warning("[TencentGarmentFitter] The character has no skinned body mesh, Skin or Skeleton3D.")
		return null

	var imported_scene := T_SHIRT_SCENE.instantiate()
	if imported_scene == null:
		push_error("[TencentGarmentFitter] Godot could not instantiate the Tencent T-shirt GLB.")
		return null

	var imported_mesh_instance := _find_first_mesh(imported_scene)
	if imported_mesh_instance == null or imported_mesh_instance.mesh == null:
		imported_scene.free()
		push_error("[TencentGarmentFitter] The Tencent T-shirt GLB contains no renderable garment mesh.")
		return null

	var fit := _calculate_fit(imported_mesh_instance.mesh.get_aabb(), body_mesh, skeleton)
	if fit.is_empty():
		imported_scene.free()
		push_error("[TencentGarmentFitter] The T-shirt could not be fitted to the character rig.")
		return null

	var garment_mesh := _build_skinned_mesh(
		imported_mesh_instance.mesh,
		body_mesh,
		skeleton,
		fit
	)
	imported_scene.free()
	if garment_mesh == null or garment_mesh.get_surface_count() == 0:
		push_error("[TencentGarmentFitter] The imported T-shirt could not be bound to the character skeleton.")
		return null

	var garment := MeshInstance3D.new()
	garment.name = "Tencent_White_TShirt"
	garment.mesh = garment_mesh
	garment.skin = body_mesh.skin
	garment.transform = body_mesh.transform
	garment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garment.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body_mesh.get_parent().add_child(garment)
	garment.skeleton = garment.get_path_to(skeleton)

	garment.set_meta("clothing_source", "Tencent 3D GLB")
	garment.set_meta("clothing_source_path", "res://assets/characters/realistic/T-shirt.glb")
	garment.set_meta("clothing_source_geometry_preserved", true)
	garment.set_meta("clothing_skinned", true)
	garment.set_meta("clothing_shared_character_skin", true)
	garment.set_meta("clothing_skeleton_bone_count", skeleton.get_bone_count())
	garment.set_meta("clothing_fit_scale", fit["scale"])
	garment.set_meta("clothing_fit_target_bounds", fit["target_bounds"])
	garment.set_meta("clothing_vertex_count", _count_vertices(garment_mesh))
	garment.set_meta("clothing_binding_method", "nearest_humanoid_bone_segments")
	return garment


static func _calculate_fit(source_bounds: AABB, body_mesh: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	if source_bounds.size.x <= 0.001 or source_bounds.size.y <= 0.001 or source_bounds.size.z <= 0.001:
		return {}

	var body_bounds := body_mesh.get_aabb()
	if body_bounds.size.y <= 0.001 or body_bounds.size.x <= 0.001:
		return {}

	var pelvis := _bone_position(skeleton, body_mesh, "pelvis")
	var neck := _bone_position(skeleton, body_mesh, "neck_01")
	var spine_03 := _bone_position(skeleton, body_mesh, "spine_03")
	if pelvis == Vector3.INF or neck == Vector3.INF or spine_03 == Vector3.INF:
		return {}

	var left_clavicle := _bone_position(skeleton, body_mesh, "clavicle_l")
	var right_clavicle := _bone_position(skeleton, body_mesh, "clavicle_r")
	var left_upperarm := _bone_position(skeleton, body_mesh, "upperarm_l")
	var right_upperarm := _bone_position(skeleton, body_mesh, "upperarm_r")
	var left_lowerarm := _bone_position(skeleton, body_mesh, "lowerarm_l")
	var right_lowerarm := _bone_position(skeleton, body_mesh, "lowerarm_r")

	var x_positions := [
		left_clavicle.x, right_clavicle.x,
		left_upperarm.x, right_upperarm.x,
		left_lowerarm.x, right_lowerarm.x
	]
	var target_min_x: float = float(x_positions[0])
	var target_max_x: float = float(x_positions[0])
	for x_value in x_positions:
		target_min_x = minf(target_min_x, float(x_value))
		target_max_x = maxf(target_max_x, float(x_value))

	var x_padding := maxf(body_bounds.size.x * 0.018, 0.008)
	target_min_x -= x_padding
	target_max_x += x_padding
	var minimum_shirt_width := body_bounds.size.x * 0.45
	var maximum_shirt_width := body_bounds.size.x * 0.94
	var target_width := clampf(target_max_x - target_min_x, minimum_shirt_width, maximum_shirt_width)
	var x_center := (target_min_x + target_max_x) * 0.5
	target_min_x = x_center - target_width * 0.5
	target_max_x = x_center + target_width * 0.5

	var body_min_y := body_bounds.position.y
	var body_max_y := body_bounds.end.y
	var body_height := body_bounds.size.y
	var target_min_y := clampf(
		pelvis.y - body_height * 0.025,
		body_min_y + body_height * 0.34,
		body_max_y - body_height * 0.24
	)
	var target_max_y := clampf(
		neck.y + body_height * 0.015,
		target_min_y + body_height * 0.25,
		body_max_y - body_height * 0.012
	)
	if target_max_y - target_min_y > body_height * 0.64:
		target_min_y = target_max_y - body_height * 0.52
	if target_max_y <= target_min_y:
		return {}

	var target_center_z := body_bounds.position.z + body_bounds.size.z * 0.5
	var target_depth := maxf(body_bounds.size.z * 1.18, 0.12)
	var target_min := Vector3(target_min_x, target_min_y, target_center_z - target_depth * 0.5)
	var target_size := Vector3(target_width, target_max_y - target_min_y, target_depth)
	var target_bounds := AABB(target_min, target_size)
	var fit_scale := Vector3(
		target_size.x / source_bounds.size.x,
		target_size.y / source_bounds.size.y,
		target_size.z / source_bounds.size.z
	)
	if fit_scale.x <= 0.0 or fit_scale.y <= 0.0 or fit_scale.z <= 0.0:
		return {}

	return {
		"source_min": source_bounds.position,
		"target_min": target_min,
		"scale": fit_scale,
		"target_bounds": target_bounds
	}


static func _build_skinned_mesh(
	source_mesh: Mesh,
	body_mesh: MeshInstance3D,
	skeleton: Skeleton3D,
	fit: Dictionary
) -> ArrayMesh:
	var result := ArrayMesh.new()
	var scale: Vector3 = fit["scale"]
	var source_min: Vector3 = fit["source_min"]
	var target_min: Vector3 = fit["target_min"]
	var fallback_material := StandardMaterial3D.new()
	fallback_material.albedo_color = Color.WHITE
	fallback_material.roughness = 0.9
	fallback_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	for surface_index in range(source_mesh.get_surface_count()):
		var arrays := source_mesh.surface_get_arrays(surface_index)
		if arrays.size() <= Mesh.ARRAY_VERTEX or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			return null

		var source_vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		if source_vertices.is_empty():
			return null
		var fitted_vertices := PackedVector3Array()
		fitted_vertices.resize(source_vertices.size())
		for vertex_index in range(source_vertices.size()):
			var vertex := source_vertices[vertex_index]
			fitted_vertices[vertex_index] = Vector3(
				target_min.x + (vertex.x - source_min.x) * scale.x,
				target_min.y + (vertex.y - source_min.y) * scale.y,
				target_min.z + (vertex.z - source_min.z) * scale.z
			)
		arrays[Mesh.ARRAY_VERTEX] = fitted_vertices

		if arrays.size() > Mesh.ARRAY_NORMAL and arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			var source_normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
			var fitted_normals := PackedVector3Array()
			fitted_normals.resize(source_normals.size())
			for normal_index in range(source_normals.size()):
				var normal := source_normals[normal_index]
				fitted_normals[normal_index] = Vector3(
					normal.x / scale.x,
					normal.y / scale.y,
					normal.z / scale.z
				).normalized()
			arrays[Mesh.ARRAY_NORMAL] = fitted_normals

		if arrays.size() > Mesh.ARRAY_TANGENT and arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
			var tangents := arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array
			for tangent_index in range(0, tangents.size(), 4):
				var tangent := Vector3(
					tangents[tangent_index],
					tangents[tangent_index + 1],
					tangents[tangent_index + 2]
				)
				tangent = Vector3(tangent.x / scale.x, tangent.y / scale.y, tangent.z / scale.z).normalized()
				tangents[tangent_index] = tangent.x
				tangents[tangent_index + 1] = tangent.y
				tangents[tangent_index + 2] = tangent.z
			arrays[Mesh.ARRAY_TANGENT] = tangents

		var skin_arrays := _create_skin_arrays(fitted_vertices, body_mesh, skeleton)
		if skin_arrays.is_empty():
			return null
		arrays[Mesh.ARRAY_BONES] = skin_arrays["bones"]
		arrays[Mesh.ARRAY_WEIGHTS] = skin_arrays["weights"]
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

		var source_material := source_mesh.surface_get_material(surface_index)
		result.surface_set_material(
			result.get_surface_count() - 1,
			source_material if source_material != null else fallback_material
		)

	return result


static func _create_skin_arrays(
	vertices: PackedVector3Array,
	body_mesh: MeshInstance3D,
	skeleton: Skeleton3D
) -> Dictionary:
	var skin := body_mesh.skin
	if skin == null:
		return {}

	var mesh_from_skeleton := body_mesh.global_transform.affine_inverse() * skeleton.global_transform
	var bind_map := _make_skin_bind_map(skin, skeleton)

	var segments: Array[Dictionary] = []
	for definition in BONE_SEGMENTS:
		var influence_bone_name := str(definition[0])
		var start_bone_name := str(definition[1])
		var end_bone_name := str(definition[2])
		var influence_bone := skeleton.find_bone(StringName(influence_bone_name))
		var start_bone := skeleton.find_bone(StringName(start_bone_name))
		var end_bone := skeleton.find_bone(StringName(end_bone_name))
		var bind_index := _skin_bind_index(bind_map, influence_bone_name)
		if influence_bone < 0 or start_bone < 0 or end_bone < 0 or bind_index < 0:
			continue

		var start_position: Vector3 = mesh_from_skeleton * skeleton.get_bone_global_rest(start_bone).origin
		var end_position: Vector3 = mesh_from_skeleton * skeleton.get_bone_global_rest(end_bone).origin
		segments.append({
			"bind_index": bind_index,
			"start": start_position,
			"end": end_position
		})

	if segments.size() < 4:
		push_warning("[TencentGarmentFitter] The character Skin palette does not expose enough torso and arm bones.")
		return {}

	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(vertices.size() * 4)
	weights.resize(vertices.size() * 4)

	for vertex_index in range(vertices.size()):
		var vertex := vertices[vertex_index]
		var nearest: Array[Dictionary] = []
		for segment in segments:
			var start_position: Vector3 = segment["start"]
			var end_position: Vector3 = segment["end"]
			var direction := end_position - start_position
			var direction_length_squared := direction.length_squared()
			var progress := 0.0
			if direction_length_squared > 0.000001:
				progress = clampf((vertex - start_position).dot(direction) / direction_length_squared, 0.0, 1.0)
			var closest_point := start_position + direction * progress
			nearest.append({
				"distance": vertex.distance_to(closest_point),
				"bind_index": int(segment["bind_index"])
			})
		nearest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["distance"]) < float(b["distance"])
		)

		var total_weight := 0.0
		var raw_weights: Array[float] = []
		for influence_index in range(4):
			var influence_weight := 0.0
			if influence_index < nearest.size():
				var distance := maxf(float(nearest[influence_index]["distance"]), 0.018)
				influence_weight = 1.0 / (distance * distance)
			raw_weights.append(influence_weight)
			total_weight += influence_weight

		for influence_index in range(4):
			var array_index := vertex_index * 4 + influence_index
			if influence_index < nearest.size():
				bones[array_index] = int(nearest[influence_index]["bind_index"])
				weights[array_index] = raw_weights[influence_index] / total_weight
			else:
				bones[array_index] = 0
				weights[array_index] = 0.0

	return {"bones": bones, "weights": weights}


static func _make_skin_bind_map(skin: Skin, skeleton: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	for bind_index in range(skin.get_bind_count()):
		var bind_name := str(skin.get_bind_name(bind_index)).strip_edges()
		if not bind_name.is_empty():
			_register_skin_bind_name(result, bind_name, bind_index)
		var bone_index := skin.get_bind_bone(bind_index)
		if bone_index >= 0 and bone_index < skeleton.get_bone_count():
			_register_skin_bind_name(result, str(skeleton.get_bone_name(bone_index)), bind_index)
	return result


static func _register_skin_bind_name(bind_map: Dictionary, raw_name: String, bind_index: int) -> void:
	var normalized := raw_name.strip_edges().to_lower()
	if normalized.is_empty():
		return
	bind_map[normalized] = bind_index
	var slash_parts := normalized.split("/")
	var leaf_name := str(slash_parts[slash_parts.size() - 1])
	var colon_parts := leaf_name.split(":")
	leaf_name = str(colon_parts[colon_parts.size() - 1])
	var compact_name := leaf_name.replace("_", "").replace("-", "").replace(" ", "").replace(".", "")
	if not compact_name.is_empty():
		bind_map[compact_name] = bind_index
	bind_map[leaf_name] = bind_index


static func _skin_bind_index(bind_map: Dictionary, bone_name: String) -> int:
	var normalized := bone_name.strip_edges().to_lower()
	if bind_map.has(normalized):
		return int(bind_map[normalized])
	var compact_name := normalized.replace("_", "").replace("-", "").replace(" ", "").replace(".", "")
	if bind_map.has(compact_name):
		return int(bind_map[compact_name])
	return -1


static func _bone_position(skeleton: Skeleton3D, body_mesh: MeshInstance3D, bone_name: String) -> Vector3:
	var bone_index := skeleton.find_bone(StringName(bone_name))
	if bone_index < 0:
		return Vector3.INF
	var mesh_from_skeleton := body_mesh.global_transform.affine_inverse() * skeleton.global_transform
	return mesh_from_skeleton * skeleton.get_bone_global_rest(bone_index).origin


static func _find_first_mesh(root_node: Node) -> MeshInstance3D:
	if root_node is MeshInstance3D:
		var mesh_instance := root_node as MeshInstance3D
		if mesh_instance.mesh != null:
			return mesh_instance
	for child in root_node.get_children():
		var found := _find_first_mesh(child)
		if found != null:
			return found
	return null


static func _find_skinned_mesh(root_node: Node) -> MeshInstance3D:
	if root_node is MeshInstance3D:
		var mesh_instance := root_node as MeshInstance3D
		if mesh_instance.mesh != null and mesh_instance.skin != null:
			return mesh_instance
	for child in root_node.get_children():
		var found := _find_skinned_mesh(child)
		if found != null:
			return found
	return null


static func _find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


static func _count_vertices(mesh: Mesh) -> int:
	var total := 0
	for surface_index in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface_index)
		if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total
