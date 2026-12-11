extends RefCounted
## Runtime skinned-top catalogue for the Human Factory.
## Garments reuse the character's own body topology, bone weights and Skin resource.
## Only the selected top is resident, keeping the mobile memory budget predictable.

const MALE_STYLES: Array[Dictionary] = [
	{"id": "male_01_crew_tee", "name": "Essential Crew T-Shirt", "color": "#263B55", "accent": "#D6DCE4", "bottom": 0.455, "top": 0.825, "sleeve": "short", "sleeve_bottom": 0.615, "offset": 0.012, "fit": 0.018, "neckline": "crew", "detail": "chest_logo"},
	{"id": "male_02_polo", "name": "Classic Polo Shirt", "color": "#7D2635", "accent": "#E9D8C4", "bottom": 0.455, "top": 0.825, "sleeve": "short", "sleeve_bottom": 0.595, "offset": 0.014, "fit": 0.022, "neckline": "crew", "detail": "placket"},
	{"id": "male_03_vneck", "name": "Modern V-Neck Tee", "color": "#687E6D", "accent": "#D6E2D8", "bottom": 0.470, "top": 0.825, "sleeve": "short", "sleeve_bottom": 0.620, "offset": 0.012, "fit": 0.014, "neckline": "v", "detail": "chest_logo"},
	{"id": "male_04_oxford", "name": "Oxford Button-Down", "color": "#B8C8D5", "accent": "#526A80", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.335, "offset": 0.014, "fit": 0.022, "neckline": "collar", "detail": "placket"},
	{"id": "male_05_hoodie", "name": "Everyday Pullover Hoodie", "color": "#4C525D", "accent": "#AEB7C2", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.330, "offset": 0.021, "fit": 0.035, "neckline": "high", "detail": "hood_pocket"},
	{"id": "male_06_zip_sweatshirt", "name": "Zip-Up Sweatshirt", "color": "#344D62", "accent": "#C4D2DC", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.345, "offset": 0.018, "fit": 0.030, "neckline": "high", "detail": "zipper"},
	{"id": "male_07_overshirt", "name": "Utility Casual Overshirt", "color": "#8A765C", "accent": "#D5C6AE", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.340, "offset": 0.018, "fit": 0.032, "neckline": "collar", "detail": "double_pocket"},
	{"id": "male_08_tank", "name": "Performance Tank Top", "color": "#202A32", "accent": "#E7A54B", "bottom": 0.465, "top": 0.815, "sleeve": "none", "sleeve_bottom": 0.0, "offset": 0.011, "fit": 0.010, "neckline": "scoop", "detail": "chest_logo"},
	{"id": "male_09_knit", "name": "Textured Knit Sweater", "color": "#A18A69", "accent": "#4C453B", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.335, "offset": 0.020, "fit": 0.028, "neckline": "crew", "detail": "sleeve_bands"},
	{"id": "male_10_bomber", "name": "Modern Bomber Jacket", "color": "#34473F", "accent": "#C4A76F", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.355, "offset": 0.023, "fit": 0.040, "neckline": "high", "detail": "zipper"}
]

const FEMALE_STYLES: Array[Dictionary] = [
	{"id": "female_01_crew_tee", "name": "Fitted Crew T-Shirt", "color": "#B85D69", "accent": "#F2D9D8", "bottom": 0.455, "top": 0.825, "sleeve": "short", "sleeve_bottom": 0.620, "offset": 0.012, "fit": 0.010, "neckline": "crew", "detail": "chest_logo"},
	{"id": "female_02_polo", "name": "Smart Polo Top", "color": "#56768B", "accent": "#DCE8E9", "bottom": 0.455, "top": 0.825, "sleeve": "short", "sleeve_bottom": 0.605, "offset": 0.013, "fit": 0.012, "neckline": "crew", "detail": "placket"},
	{"id": "female_03_vneck_blouse", "name": "Soft V-Neck Blouse", "color": "#B59A80", "accent": "#6D5546", "bottom": 0.455, "top": 0.825, "sleeve": "short", "sleeve_bottom": 0.620, "offset": 0.013, "fit": 0.014, "neckline": "v", "detail": "chest_logo"},
	{"id": "female_04_cap_sleeve", "name": "Tailored Cap-Sleeve Top", "color": "#657C62", "accent": "#D5E0CF", "bottom": 0.455, "top": 0.825, "sleeve": "cap", "sleeve_bottom": 0.680, "offset": 0.012, "fit": 0.012, "neckline": "scoop", "detail": "shoulder_panel"},
	{"id": "female_05_blouse", "name": "Long-Sleeve Dress Blouse", "color": "#E0D7CD", "accent": "#957B70", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.345, "offset": 0.014, "fit": 0.016, "neckline": "collar", "detail": "placket"},
	{"id": "female_06_hoodie", "name": "Relaxed Studio Hoodie", "color": "#6E637E", "accent": "#D7D1E1", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.330, "offset": 0.021, "fit": 0.036, "neckline": "high", "detail": "hood_pocket"},
	{"id": "female_07_cardigan", "name": "Layered Knit Cardigan", "color": "#9B795D", "accent": "#E0CDB8", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.335, "offset": 0.019, "fit": 0.030, "neckline": "open", "detail": "zipper"},
	{"id": "female_08_sleeveless", "name": "High-Neck Sleeveless Top", "color": "#353C48", "accent": "#D4B58D", "bottom": 0.465, "top": 0.825, "sleeve": "none", "sleeve_bottom": 0.0, "offset": 0.012, "fit": 0.010, "neckline": "high", "detail": "chest_logo"},
	{"id": "female_09_cropped_knit", "name": "Cropped Rib-Knit Top", "color": "#A64D4C", "accent": "#F0C5B5", "bottom": 0.555, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.355, "offset": 0.018, "fit": 0.025, "neckline": "crew", "detail": "sleeve_bands"},
	{"id": "female_10_denim_jacket", "name": "Structured Denim Jacket", "color": "#405B79", "accent": "#B9C9D5", "bottom": 0.455, "top": 0.825, "sleeve": "long", "sleeve_bottom": 0.345, "offset": 0.022, "fit": 0.035, "neckline": "collar", "detail": "double_pocket"}
]


static func get_style_count(gender: String) -> int:
	return FEMALE_STYLES.size() if gender.to_lower() == "female" else MALE_STYLES.size()


static func get_style(gender: String, index: int) -> Dictionary:
	var catalog := FEMALE_STYLES if gender.to_lower() == "female" else MALE_STYLES
	if catalog.is_empty():
		return {}
	return catalog[posmod(index, catalog.size())].duplicate(true)


static func build_outfit(character_root: Node3D, gender: String, style_index: int) -> MeshInstance3D:
	if not is_instance_valid(character_root):
		return null

	var style := get_style(gender, style_index)
	if style.is_empty():
		return null

	var source_mesh := _find_skinned_mesh(character_root)
	var skeleton := _find_skeleton(character_root)
	if source_mesh == null or skeleton == null or source_mesh.skin == null:
		push_warning("[HumanFactoryClothing] The selected character has no reusable skinned body mesh.")
		return null

	var generated_mesh := ArrayMesh.new()
	var main_triangle_count := 0
	var detail_triangle_count := 0

	for surface_index in range(source_mesh.mesh.get_surface_count()):
		if source_mesh.mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
			continue

		var main_surface := _build_surface(source_mesh, surface_index, skeleton, style, false)
		if main_surface.is_empty():
			continue
		generated_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, main_surface["arrays"])
		generated_mesh.surface_set_material(generated_mesh.get_surface_count() - 1, _make_fabric_material(Color(str(style["color"])), "Fabric"))

		main_triangle_count += int(main_surface["triangle_count"])

		var detail_surface := _build_surface(source_mesh, surface_index, skeleton, style, true)
		if not detail_surface.is_empty():
			generated_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, detail_surface["arrays"])
			generated_mesh.surface_set_material(generated_mesh.get_surface_count() - 1, _make_fabric_material(Color(str(style["accent"])), "GarmentDetail"))
			detail_triangle_count += int(detail_surface["triangle_count"])

	if generated_mesh.get_surface_count() == 0 or main_triangle_count < 40:
		push_warning("[HumanFactoryClothing] Outfit generation found too little garment surface for " + str(style["id"]))
		return null

	var garment := MeshInstance3D.new()
	garment.name = "HumanFactoryClothing_" + str(style["id"])
	garment.mesh = generated_mesh
	garment.skin = source_mesh.skin
	garment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garment.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	garment.transform = source_mesh.transform
	source_mesh.get_parent().add_child(garment)
	garment.skeleton = garment.get_path_to(skeleton)

	garment.set_meta("clothing_gender", gender.to_lower())
	garment.set_meta("clothing_style_id", str(style["id"]))
	garment.set_meta("clothing_style_name", str(style["name"]))
	garment.set_meta("clothing_style_index", style_index)
	garment.set_meta("clothing_triangle_count", main_triangle_count)
	garment.set_meta("clothing_detail_triangle_count", detail_triangle_count)
	garment.set_meta("clothing_skinned", true)
	garment.set_meta("clothing_skin_source", "matching_character_body_skin_and_weights")
	garment.set_meta("clothing_animation_safe", true)
	garment.set_meta("clothing_physics_mode", "shared_skeleton_skinning_no_per_frame_simulation")
	garment.set_meta("clothing_mobile_optimized", true)
	return garment


static func _build_surface(
	source_instance: MeshInstance3D,
	surface_index: int,
	skeleton: Skeleton3D,
	style: Dictionary,
	details_only: bool
) -> Dictionary:
	var source_arrays: Array = source_instance.mesh.surface_get_arrays(surface_index)
	if source_arrays.size() <= Mesh.ARRAY_VERTEX:
		return {}

	var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
	if source_vertices.is_empty():
		return {}

	var source_normals := PackedVector3Array()
	if source_arrays.size() > Mesh.ARRAY_NORMAL and source_arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		source_normals = source_arrays[Mesh.ARRAY_NORMAL]

	var source_bones := PackedInt32Array()
	var source_weights := PackedFloat32Array()
	if source_arrays.size() > Mesh.ARRAY_BONES and source_arrays[Mesh.ARRAY_BONES] is PackedInt32Array:
		source_bones = source_arrays[Mesh.ARRAY_BONES]
	if source_arrays.size() > Mesh.ARRAY_WEIGHTS and source_arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
		source_weights = source_arrays[Mesh.ARRAY_WEIGHTS]

	var vertex_count := source_vertices.size()
	var bone_slots := 0
	if vertex_count > 0 and source_bones.size() >= vertex_count * 4 and source_weights.size() >= vertex_count * 4:
		bone_slots = floori(float(source_bones.size()) / float(vertex_count))

	var arm_bind_lookup := PackedByteArray()
	var has_arm_bone_mapping := false
	if source_instance.skin != null and bone_slots > 0:
		arm_bind_lookup.resize(source_instance.skin.get_bind_count())
		for bind_index in range(source_instance.skin.get_bind_count()):
			var bone_label := str(source_instance.skin.get_bind_name(bind_index)).to_lower()
			if bone_label.is_empty():
				var skeleton_bone := source_instance.skin.get_bind_bone(bind_index)
				if skeleton_bone >= 0 and skeleton_bone < skeleton.get_bone_count():
					bone_label = str(skeleton.get_bone_name(skeleton_bone)).to_lower()
			var is_arm_bone := (
				bone_label.contains("clavicle")
				or bone_label.contains("upperarm")
				or bone_label.contains("lowerarm")
			)
			arm_bind_lookup[bind_index] = 1 if is_arm_bone else 0
			has_arm_bone_mapping = has_arm_bone_mapping or is_arm_bone

	var arm_weights := PackedFloat32Array()
	arm_weights.resize(vertex_count)
	if has_arm_bone_mapping:
		for vertex_index in range(vertex_count):
			var influence := 0.0
			for slot in range(bone_slots):
				var data_index := vertex_index * bone_slots + slot
				var bind_index := source_bones[data_index]
				if bind_index >= 0 and bind_index < arm_bind_lookup.size() and arm_bind_lookup[bind_index] == 1:
					influence += source_weights[data_index]
			arm_weights[vertex_index] = clampf(influence, 0.0, 1.0)

	var source_indices := PackedInt32Array()
	if source_arrays.size() > Mesh.ARRAY_INDEX and source_arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
		source_indices = source_arrays[Mesh.ARRAY_INDEX]

	var triangle_indices := source_indices
	if triangle_indices.is_empty():
		triangle_indices.resize(vertex_count)
		for vertex_index in range(vertex_count):
			triangle_indices[vertex_index] = vertex_index

	var selected_indices := PackedInt32Array()
	var triangle_count := floori(float(triangle_indices.size()) / 3.0)
	for triangle_index in range(triangle_count):
		var base := triangle_index * 3
		var index_a := triangle_indices[base]
		var index_b := triangle_indices[base + 1]
		var index_c := triangle_indices[base + 2]
		if index_a >= vertex_count or index_b >= vertex_count or index_c >= vertex_count:
			continue

		var centre := (source_vertices[index_a] + source_vertices[index_b] + source_vertices[index_c]) / 3.0
		var mean_abs_x := (absf(source_vertices[index_a].x) + absf(source_vertices[index_b].x) + absf(source_vertices[index_c].x)) / 3.0
		var mean_arm_weight := (arm_weights[index_a] + arm_weights[index_b] + arm_weights[index_c]) / 3.0
		var is_garment_triangle := _is_garment_triangle(
			centre,
			mean_abs_x,
			mean_arm_weight,
			has_arm_bone_mapping,
			style
		)

		var include_triangle := is_garment_triangle
		if details_only:
			include_triangle = is_garment_triangle and _is_detail_triangle(centre, mean_abs_x, mean_arm_weight, style)
		if include_triangle:
			selected_indices.append(index_a)
			selected_indices.append(index_b)
			selected_indices.append(index_c)

	if selected_indices.is_empty():
		return {}

	var output_arrays: Array = source_arrays.duplicate(true)
	var output_vertices := source_vertices.duplicate()
	var offset := float(style.get("offset", 0.012)) + (0.005 if details_only else 0.0)
	var fit := float(style.get("fit", 0.015))
	for vertex_index in range(output_vertices.size()):
		var vertex := output_vertices[vertex_index]
		vertex.x *= 1.0 + fit
		vertex.z *= 1.0 + fit
		if source_normals.size() == output_vertices.size():
			vertex += source_normals[vertex_index].normalized() * offset
		output_vertices[vertex_index] = vertex

	output_arrays[Mesh.ARRAY_VERTEX] = output_vertices
	output_arrays[Mesh.ARRAY_INDEX] = selected_indices
	return {
		"arrays": output_arrays,
		"triangle_count": floori(float(selected_indices.size()) / 3.0)
	}


static func _is_garment_triangle(
	centre: Vector3,
	mean_abs_x: float,
	mean_arm_weight: float,
	has_arm_bone_mapping: bool,
	style: Dictionary
) -> bool:
	var bottom := float(style.get("bottom", 0.455))
	var top := float(style.get("top", 0.825))
	var torso_limit := 0.385 if bottom <= 0.50 else 0.365
	var arm_mode := str(style.get("sleeve", "short"))
	var sleeve_bottom := float(style.get("sleeve_bottom", 0.60))
	var sleeve_top := minf(top, 0.845)

	var is_torso := (
		centre.y >= bottom
		and centre.y <= top
		and mean_abs_x <= torso_limit
		and (not has_arm_bone_mapping or mean_arm_weight < 0.24)
	)

	var is_sleeve := false
	if arm_mode != "none" and centre.y >= sleeve_bottom and centre.y <= sleeve_top:
		if has_arm_bone_mapping:
			is_sleeve = mean_arm_weight >= 0.20
		else:
			is_sleeve = mean_abs_x >= 0.17 and mean_abs_x <= 0.52

	if arm_mode == "cap":
		is_sleeve = is_sleeve and centre.y >= sleeve_bottom

	if not (is_torso or is_sleeve):
		return false

	var neckline := str(style.get("neckline", "crew"))
	if centre.z > 0.012 and centre.y > 0.745:
		var cut_width := 0.0
		if neckline == "v":
			cut_width = clampf((centre.y - 0.745) * 0.74, 0.0, 0.060)
		elif neckline == "scoop":
			cut_width = clampf((centre.y - 0.745) * 0.48, 0.0, 0.038)
		elif neckline == "open":
			cut_width = clampf((centre.y - 0.745) * 0.22, 0.0, 0.016)
		if absf(centre.x) < cut_width:
			return false

	return true


static func _is_detail_triangle(centre: Vector3, mean_abs_x: float, mean_arm_weight: float, style: Dictionary) -> bool:
	if centre.z <= 0.012:
		return false

	var detail := str(style.get("detail", "none"))
	match detail:
		"placket":
			return centre.y >= 0.585 and centre.y <= 0.805 and absf(centre.x) <= 0.020
		"zipper":
			return centre.y >= 0.485 and centre.y <= 0.805 and absf(centre.x) <= 0.010
		"chest_logo":
			return centre.y >= 0.690 and centre.y <= 0.735 and centre.x >= 0.075 and centre.x <= 0.145
		"double_pocket":
			return centre.y >= 0.630 and centre.y <= 0.705 and mean_abs_x >= 0.085 and mean_abs_x <= 0.175
		"hood_pocket":
			return centre.y >= 0.505 and centre.y <= 0.605 and mean_abs_x <= 0.145
		"sleeve_bands":
			return mean_arm_weight >= 0.20 and centre.y >= 0.535 and centre.y <= 0.575
		"shoulder_panel":
			return centre.y >= 0.735 and centre.y <= 0.795 and mean_abs_x >= 0.155 and mean_abs_x <= 0.275
		_:
			return false


static func _make_fabric_material(color: Color, material_name: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = material_name
	material.albedo_color = color
	material.roughness = 0.91
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return material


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
