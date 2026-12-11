extends RefCounted
## Full 360-degree skinned outfit catalogue for the Human Factory.
## Each outfit contains an upper garment, lower garment and footwear shell.
## Shells reuse source body skin weights and the character's existing Skeleton3D.

const MALE_STYLES: Array[Dictionary] = [
	{"id":"male_01_essential_casual","name":"Essential Casual Set","color":"#263B55","lower_color":"#263B55","shoe_color":"#E7E9E8","lower_name":"Dark Denim Jeans","shoe_name":"White Sneakers","lower_start":0.075,"lower_kind":"pants","pattern":"cotton","lower_pattern":"denim","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"short","sleeve_bottom":0.615,"offset":0.020,"fit":0.024,"neckline":"crew"},
	{"id":"male_02_smart_polo","name":"Smart Polo and Chinos","color":"#7D2635","lower_color":"#B5A589","shoe_color":"#514238","lower_name":"Sand Chinos","shoe_name":"Leather Loafers","lower_start":0.075,"lower_kind":"pants","pattern":"pique","lower_pattern":"twill","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"short","sleeve_bottom":0.595,"offset":0.020,"fit":0.026,"neckline":"crew"},
	{"id":"male_03_weekend_vneck","name":"Weekend V-Neck and Shorts","color":"#687E6D","lower_color":"#343F49","shoe_color":"#E5E7E4","lower_name":"Casual Tailored Shorts","shoe_name":"Canvas Trainers","lower_start":0.300,"lower_kind":"shorts","pattern":"cotton","lower_pattern":"cotton","shoe_pattern":"canvas","bottom":0.470,"top":0.825,"sleeve":"short","sleeve_bottom":0.620,"offset":0.019,"fit":0.022,"neckline":"v"},
	{"id":"male_04_oxford_formal","name":"Oxford Shirt and Formalwear","color":"#B8C8D5","lower_color":"#303642","shoe_color":"#24211F","lower_name":"Tailored Formal Trousers","shoe_name":"Black Oxford Shoes","lower_start":0.075,"lower_kind":"pants","pattern":"poplin","lower_pattern":"wool","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.335,"offset":0.022,"fit":0.028,"neckline":"collar"},
	{"id":"male_05_hoodie_joggers","name":"Hoodie and Joggers","color":"#4C525D","lower_color":"#343A42","shoe_color":"#444B55","lower_name":"Fleece Joggers","shoe_name":"Performance Trainers","lower_start":0.075,"lower_kind":"pants","pattern":"fleece","lower_pattern":"fleece","shoe_pattern":"rubber","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.330,"offset":0.025,"fit":0.040,"neckline":"high"},
	{"id":"male_06_zip_denim","name":"Zip Sweatshirt and Denim","color":"#344D62","lower_color":"#26394D","shoe_color":"#D5D8D9","lower_name":"Straight-Leg Jeans","shoe_name":"High-Top Sneakers","lower_start":0.075,"lower_kind":"pants","pattern":"knit","lower_pattern":"denim","shoe_pattern":"canvas","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.345,"offset":0.023,"fit":0.032,"neckline":"high"},
	{"id":"male_07_utility_cargo","name":"Utility Overshirt and Cargo","color":"#8A765C","lower_color":"#686A55","shoe_color":"#59442E","lower_name":"Utility Cargo Trousers","shoe_name":"Work Boots","lower_start":0.075,"lower_kind":"pants","pattern":"canvas","lower_pattern":"canvas","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.340,"offset":0.024,"fit":0.036,"neckline":"collar"},
	{"id":"male_08_training","name":"Athletic Training Set","color":"#202A32","lower_color":"#202A32","shoe_color":"#E8E9E7","lower_name":"Performance Training Shorts","shoe_name":"Running Shoes","lower_start":0.290,"lower_kind":"shorts","pattern":"athletic","lower_pattern":"athletic","shoe_pattern":"rubber","bottom":0.465,"top":0.815,"sleeve":"none","sleeve_bottom":0.0,"offset":0.018,"fit":0.020,"neckline":"scoop"},
	{"id":"male_09_knit_chinos","name":"Knitwear and Chinos","color":"#A18A69","lower_color":"#B9A787","shoe_color":"#514238","lower_name":"Classic Chinos","shoe_name":"Casual Leather Shoes","lower_start":0.075,"lower_kind":"pants","pattern":"knit","lower_pattern":"twill","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.335,"offset":0.024,"fit":0.034,"neckline":"crew"},
	{"id":"male_10_bomber_denim","name":"Bomber Jacket and Dark Denim","color":"#34473F","lower_color":"#242C38","shoe_color":"#493D32","lower_name":"Dark Slim Jeans","shoe_name":"Leather Boots","lower_start":0.075,"lower_kind":"pants","pattern":"nylon","lower_pattern":"denim","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.355,"offset":0.026,"fit":0.042,"neckline":"high"}
]

const FEMALE_STYLES: Array[Dictionary] = [
	{"id":"female_01_everyday_denim","name":"Everyday Tee and Denim","color":"#B85D69","lower_color":"#344D68","shoe_color":"#E7E9E8","lower_name":"Blue Denim Jeans","shoe_name":"White Sneakers","lower_start":0.075,"lower_kind":"pants","pattern":"cotton","lower_pattern":"denim","shoe_pattern":"canvas","bottom":0.455,"top":0.825,"sleeve":"short","sleeve_bottom":0.620,"offset":0.020,"fit":0.022,"neckline":"crew"},
	{"id":"female_02_smart_polo","name":"Smart Polo and Tailored Trousers","color":"#56768B","lower_color":"#343B48","shoe_color":"#55483E","lower_name":"Tailored Trousers","shoe_name":"Leather Loafers","lower_start":0.075,"lower_kind":"pants","pattern":"pique","lower_pattern":"wool","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"short","sleeve_bottom":0.605,"offset":0.020,"fit":0.024,"neckline":"crew"},
	{"id":"female_03_blouse_casual","name":"Soft Blouse and Slim Pants","color":"#B59A80","lower_color":"#555D62","shoe_color":"#E3E2DE","lower_name":"Slim Casual Trousers","shoe_name":"Low-Profile Trainers","lower_start":0.075,"lower_kind":"pants","pattern":"poplin","lower_pattern":"twill","shoe_pattern":"canvas","bottom":0.455,"top":0.825,"sleeve":"short","sleeve_bottom":0.620,"offset":0.020,"fit":0.026,"neckline":"v"},
	{"id":"female_04_cap_sleeve","name":"Cap-Sleeve Top and Shorts","color":"#657C62","lower_color":"#343D43","shoe_color":"#E7E9E8","lower_name":"Tailored Shorts","shoe_name":"Canvas Sneakers","lower_start":0.300,"lower_kind":"shorts","pattern":"cotton","lower_pattern":"cotton","shoe_pattern":"canvas","bottom":0.455,"top":0.825,"sleeve":"cap","sleeve_bottom":0.680,"offset":0.019,"fit":0.022,"neckline":"scoop"},
	{"id":"female_05_blouse_formal","name":"Dress Blouse and Formal Trousers","color":"#E0D7CD","lower_color":"#34313A","shoe_color":"#26211F","lower_name":"Formal Tailored Trousers","shoe_name":"Classic Court Shoes","lower_start":0.075,"lower_kind":"pants","pattern":"poplin","lower_pattern":"wool","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.345,"offset":0.022,"fit":0.028,"neckline":"collar"},
	{"id":"female_06_hoodie_joggers","name":"Relaxed Hoodie and Joggers","color":"#6E637E","lower_color":"#46414F","shoe_color":"#D9D9D7","lower_name":"Fleece Joggers","shoe_name":"Sport Trainers","lower_start":0.075,"lower_kind":"pants","pattern":"fleece","lower_pattern":"fleece","shoe_pattern":"rubber","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.330,"offset":0.025,"fit":0.040,"neckline":"high"},
	{"id":"female_07_cardigan_denim","name":"Knit Cardigan and Denim","color":"#9B795D","lower_color":"#34465A","shoe_color":"#55483E","lower_name":"Straight-Leg Jeans","shoe_name":"Casual Leather Shoes","lower_start":0.075,"lower_kind":"pants","pattern":"knit","lower_pattern":"denim","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.335,"offset":0.024,"fit":0.034,"neckline":"open"},
	{"id":"female_08_sleeveless","name":"Sleeveless Top and Tailored Shorts","color":"#353C48","lower_color":"#474B55","shoe_color":"#E5E6E4","lower_name":"Tailored Shorts","shoe_name":"Minimal Sneakers","lower_start":0.300,"lower_kind":"shorts","pattern":"cotton","lower_pattern":"twill","shoe_pattern":"canvas","bottom":0.465,"top":0.825,"sleeve":"none","sleeve_bottom":0.0,"offset":0.019,"fit":0.021,"neckline":"high"},
	{"id":"female_09_cropped_knit","name":"Rib-Knit and High-Waist Trousers","color":"#A64D4C","lower_color":"#343D4B","shoe_color":"#4D4038","lower_name":"High-Waist Trousers","shoe_name":"Leather Ankle Boots","lower_start":0.075,"lower_kind":"pants","pattern":"knit","lower_pattern":"wool","shoe_pattern":"leather","bottom":0.555,"top":0.825,"sleeve":"long","sleeve_bottom":0.355,"offset":0.023,"fit":0.030,"neckline":"crew"},
	{"id":"female_10_denim_jacket","name":"Denim Jacket and Dark Pants","color":"#405B79","lower_color":"#303541","shoe_color":"#514238","lower_name":"Dark Straight-Leg Pants","shoe_name":"Leather Ankle Boots","lower_start":0.075,"lower_kind":"pants","pattern":"denim","lower_pattern":"twill","shoe_pattern":"leather","bottom":0.455,"top":0.825,"sleeve":"long","sleeve_bottom":0.345,"offset":0.026,"fit":0.042,"neckline":"collar"}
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
	var part_surface_counts := {"top": 0, "bottom": 0, "shoes": 0}
	var part_triangle_counts := {"top": 0, "bottom": 0, "shoes": 0}

	for part in ["top", "bottom", "shoes"]:
		for surface_index in range(source_mesh.mesh.get_surface_count()):
			if source_mesh.mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var shell := _build_garment_shell(source_mesh, surface_index, skeleton, style, str(part))
			if shell.is_empty():
				continue
			generated_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shell["arrays"])
			var material := _make_fabric_material(
				Color(str(_get_part_color(style, str(part)))),
				"HumanFactory_%s_%s" % [str(part).capitalize(), str(style["id"])],
				str(style.get("pattern" if part == "top" else ("lower_pattern" if part == "bottom" else "shoe_pattern"), "cotton"))
			)
			generated_mesh.surface_set_material(generated_mesh.get_surface_count() - 1, material)
			part_surface_counts[part] = int(part_surface_counts[part]) + 1
			part_triangle_counts[part] = int(part_triangle_counts[part]) + int(shell["triangle_count"])

	if int(part_surface_counts["top"]) == 0 or int(part_surface_counts["bottom"]) == 0 or int(part_surface_counts["shoes"]) == 0:
		push_warning("[HumanFactoryClothing] Full outfit could not be built for " + str(style["id"]) + " (upper, lower and footwear are all required)")
		return null

	var garment := MeshInstance3D.new()
	garment.name = "HumanFactoryOutfit_" + str(style["id"])
	garment.mesh = generated_mesh
	garment.skin = source_mesh.skin
	garment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garment.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	garment.render_priority = 1
	garment.transform = source_mesh.transform
	source_mesh.get_parent().add_child(garment)
	garment.skeleton = garment.get_path_to(skeleton)

	garment.set_meta("clothing_gender", gender.to_lower())
	garment.set_meta("clothing_style_id", str(style["id"]))
	garment.set_meta("clothing_style_name", str(style["name"]))
	garment.set_meta("clothing_style_index", style_index)
	garment.set_meta("clothing_triangle_count", int(part_triangle_counts["top"]) + int(part_triangle_counts["bottom"]) + int(part_triangle_counts["shoes"]))
	garment.set_meta("clothing_top_triangles", int(part_triangle_counts["top"]))
	garment.set_meta("clothing_bottom_triangles", int(part_triangle_counts["bottom"]))
	garment.set_meta("clothing_shoe_triangles", int(part_triangle_counts["shoes"]))
	garment.set_meta("clothing_part_count", int(part_surface_counts["top"] > 0) + int(part_surface_counts["bottom"] > 0) + int(part_surface_counts["shoes"] > 0))
	garment.set_meta("clothing_has_front_back", true)
	garment.set_meta("clothing_has_closed_edges", true)
	garment.set_meta("clothing_skinned", true)
	garment.set_meta("clothing_skin_source", "matching_character_body_skin_and_weights")
	garment.set_meta("clothing_animation_safe", true)
	garment.set_meta("clothing_physics_mode", "shared_skeleton_skinning_no_per_frame_simulation")
	garment.set_meta("clothing_mobile_optimized", true)
	garment.set_meta("clothing_fit_mode", "skin_following_clearance_no_body_scaling")
	garment.set_meta("clothing_shell_clearance_model_units", "3.5-8.0mm")
	garment.set_meta("clothing_layer_names", PackedStringArray([
		"upper:" + str(style["name"]),
		"lower:" + str(style["lower_name"]),
		"footwear:" + str(style["shoe_name"])
	]))
	return garment


static func _get_part_color(style: Dictionary, part: String) -> String:
	match part:
		"bottom":
			return str(style.get("lower_color", style.get("color", "#343A42")))
		"shoes":
			return str(style.get("shoe_color", "#454545"))
		_:
			return str(style.get("color", "#34465A"))


static func _build_garment_shell(
	source_instance: MeshInstance3D,
	surface_index: int,
	skeleton: Skeleton3D,
	style: Dictionary,
	part: String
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
	if source_normals.size() != source_vertices.size():
		return {}

	var source_bones := PackedInt32Array()
	var source_weights := PackedFloat32Array()
	if source_arrays.size() > Mesh.ARRAY_BONES and source_arrays[Mesh.ARRAY_BONES] is PackedInt32Array:
		source_bones = source_arrays[Mesh.ARRAY_BONES]
	if source_arrays.size() > Mesh.ARRAY_WEIGHTS and source_arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
		source_weights = source_arrays[Mesh.ARRAY_WEIGHTS]
	var vertex_count := source_vertices.size()
	if source_bones.size() < vertex_count * 4 or source_weights.size() < vertex_count * 4:
		return {}
	var bone_slots := floori(float(source_bones.size()) / float(vertex_count))

	var arm_weights := PackedFloat32Array()
	arm_weights.resize(vertex_count)
	var arm_bind_lookup := PackedByteArray()
	arm_bind_lookup.resize(source_instance.skin.get_bind_count())
	var has_arm_bone_mapping := false
	for bind_index in range(source_instance.skin.get_bind_count()):
		var bone_label := str(source_instance.skin.get_bind_name(bind_index)).to_lower()
		if bone_label.is_empty():
			var skeleton_bone := source_instance.skin.get_bind_bone(bind_index)
			if skeleton_bone >= 0 and skeleton_bone < skeleton.get_bone_count():
				bone_label = str(skeleton.get_bone_name(skeleton_bone)).to_lower()
		var normalized_bone_label := bone_label.replace("_", "").replace("-", "").replace(" ", "").replace(".", "").replace(":", "")
		var is_arm_bone := (
			normalized_bone_label.contains("clavicle")
			or normalized_bone_label.contains("upperarm")
			or normalized_bone_label.contains("lowerarm")
			or normalized_bone_label.contains("leftarm")
			or normalized_bone_label.contains("rightarm")
			or normalized_bone_label.contains("arml")
			or normalized_bone_label.contains("armr")
		)
		arm_bind_lookup[bind_index] = 1 if is_arm_bone else 0
		has_arm_bone_mapping = has_arm_bone_mapping or is_arm_bone

	if has_arm_bone_mapping:
		for vertex_index in range(vertex_count):
			var influence := 0.0
			for slot in range(bone_slots):
				var data_index := vertex_index * bone_slots + slot
				if data_index >= source_bones.size() or data_index >= source_weights.size():
					continue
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

	var selected := PackedInt32Array()
	var boundary_edges: Dictionary = {}
	var triangle_count := floori(float(triangle_indices.size()) / 3.0)
	for triangle_index in range(triangle_count):
		var base := triangle_index * 3
		var a := triangle_indices[base]
		var b := triangle_indices[base + 1]
		var c := triangle_indices[base + 2]
		if a < 0 or b < 0 or c < 0 or a >= vertex_count or b >= vertex_count or c >= vertex_count:
			continue
		var centre := (source_vertices[a] + source_vertices[b] + source_vertices[c]) / 3.0
		var mean_abs_x := (absf(source_vertices[a].x) + absf(source_vertices[b].x) + absf(source_vertices[c].x)) / 3.0
		var mean_arm := (arm_weights[a] + arm_weights[b] + arm_weights[c]) / 3.0
		if not _is_part_triangle(centre, mean_abs_x, mean_arm, has_arm_bone_mapping, style, part):
			continue
		selected.append(a)
		selected.append(b)
		selected.append(c)
		_record_boundary_edge(a, b, source_vertices, boundary_edges)
		_record_boundary_edge(b, c, source_vertices, boundary_edges)
		_record_boundary_edge(c, a, source_vertices, boundary_edges)

	if selected.size() < 60:
		return {}

	# Clothing follows the imported body surface; it must never scale the
	# character's torso, hips, arms or legs to create garment clearance.
	var outer_offset := clampf(float(style.get("offset", 0.004)) * 0.22, 0.0035, 0.006)
	var inner_offset := maxf(0.001, outer_offset - 0.002)
	if part == "bottom":
		outer_offset += 0.0008
		inner_offset = maxf(0.001, outer_offset - 0.002)
	elif part == "shoes":
		# A small shoe allowance only; no percentage-based foot enlargement.
		outer_offset = 0.0055
		inner_offset = 0.0025

	var outer_vertices := PackedVector3Array()
	var inner_vertices := PackedVector3Array()
	var outer_normals := PackedVector3Array()
	var inner_normals := PackedVector3Array()
	outer_vertices.resize(vertex_count)
	inner_vertices.resize(vertex_count)
	outer_normals.resize(vertex_count)
	inner_normals.resize(vertex_count)
	for vertex_index in range(vertex_count):
		var normal := source_normals[vertex_index].normalized()
		var body_vertex := source_vertices[vertex_index]
		outer_vertices[vertex_index] = body_vertex + normal * outer_offset
		inner_vertices[vertex_index] = body_vertex + normal * inner_offset
		outer_normals[vertex_index] = normal
		inner_normals[vertex_index] = -normal

	var output_indices := PackedInt32Array()
	output_indices.resize(0)
	for index in range(0, selected.size(), 3):
		var a := selected[index]
		var b := selected[index + 1]
		var c := selected[index + 2]
		output_indices.append(a)
		output_indices.append(b)
		output_indices.append(c)
		output_indices.append(c + vertex_count)
		output_indices.append(b + vertex_count)
		output_indices.append(a + vertex_count)

	for edge_key in boundary_edges.keys():
		var edge: Dictionary = boundary_edges[edge_key]
		if int(edge["count"]) != 1:
			continue
		var a := int(edge["a"])
		var b := int(edge["b"])
		output_indices.append(a)
		output_indices.append(b)
		output_indices.append(b + vertex_count)
		output_indices.append(a)
		output_indices.append(b + vertex_count)
		output_indices.append(a + vertex_count)

	var output_arrays: Array = []
	output_arrays.resize(Mesh.ARRAY_MAX)
	output_arrays[Mesh.ARRAY_VERTEX] = outer_vertices + inner_vertices
	output_arrays[Mesh.ARRAY_NORMAL] = outer_normals + inner_normals
	output_arrays[Mesh.ARRAY_INDEX] = output_indices
	if source_arrays.size() > Mesh.ARRAY_TEX_UV and source_arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		var uv: PackedVector2Array = source_arrays[Mesh.ARRAY_TEX_UV]
		output_arrays[Mesh.ARRAY_TEX_UV] = uv + uv
	if source_arrays.size() > Mesh.ARRAY_TEX_UV2 and source_arrays[Mesh.ARRAY_TEX_UV2] is PackedVector2Array:
		var uv2: PackedVector2Array = source_arrays[Mesh.ARRAY_TEX_UV2]
		output_arrays[Mesh.ARRAY_TEX_UV2] = uv2 + uv2
	output_arrays[Mesh.ARRAY_BONES] = source_bones + source_bones
	output_arrays[Mesh.ARRAY_WEIGHTS] = source_weights + source_weights

	return {
		"arrays": output_arrays,
		"triangle_count": floori(float(output_indices.size()) / 3.0)
	}


static func _record_boundary_edge(
	a: int,
	b: int,
	vertices: PackedVector3Array,
	edges: Dictionary
) -> void:
	# GLB exporters split vertices at UV/material seams. The split vertices
	# share a position but have different indices; use position-based edges so
	# those seams do not get mistaken for holes in the garment shell.
	var key_a := _position_key(vertices[a])
	var key_b := _position_key(vertices[b])
	if key_a > key_b:
		var swap_key := key_a
		key_a = key_b
		key_b = swap_key
	var key := key_a + "|" + key_b
	if not edges.has(key):
		edges[key] = {"a": a, "b": b, "count": 1}
	else:
		var edge: Dictionary = edges[key]
		edge["count"] = int(edge["count"]) + 1
		edges[key] = edge


static func _position_key(position: Vector3) -> String:
	const POSITION_QUANTIZATION := 10000.0
	return "%d,%d,%d" % [
		roundi(position.x * POSITION_QUANTIZATION),
		roundi(position.y * POSITION_QUANTIZATION),
		roundi(position.z * POSITION_QUANTIZATION)
	]


static func _is_part_triangle(
	centre: Vector3,
	mean_abs_x: float,
	mean_arm_weight: float,
	has_arm_bone_mapping: bool,
	style: Dictionary,
	part: String
) -> bool:
	match part:
		"top":
			var bottom := float(style.get("bottom", 0.455))
			var top := float(style.get("top", 0.825))
			# Broader shoulder coverage prevents narrow, jagged cut-outs. When
			# arm weights are known, they keep the torso distinct from sleeves.
			var torso := centre.y >= bottom and centre.y <= top and mean_abs_x <= 0.47
			if has_arm_bone_mapping:
				torso = torso and mean_arm_weight < 0.86
			var sleeve := false
			var sleeve_mode := str(style.get("sleeve", "short"))
			var sleeve_start := float(style.get("sleeve_bottom", 0.60)) - 0.035
			if sleeve_mode != "none" and centre.y >= sleeve_start and centre.y <= minf(top + 0.04, 0.89):
				if has_arm_bone_mapping:
					# Slight overlap at the shoulder seam avoids gaps between
					# the torso panel and the skinned sleeve panels.
					sleeve = mean_arm_weight >= 0.08
				else:
					sleeve = mean_abs_x >= 0.14 and mean_abs_x <= 0.72
			return torso or sleeve
		"bottom":
			var lower_start := float(style.get("lower_start", 0.075)) - 0.015
			return centre.y >= lower_start and centre.y <= 0.525 and mean_abs_x <= 0.58
		"shoes":
			return centre.y >= -0.035 and centre.y <= 0.135 and mean_abs_x <= 0.34
	return false


static func _make_fabric_material(color: Color, material_name: String, pattern: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 fabric_tint : source_color = vec4(0.25, 0.30, 0.38, 1.0);
uniform int fabric_pattern = 0;
uniform float fabric_roughness = 0.84;
uniform float fabric_specular = 0.20;

void fragment() {
	vec2 uv = UV;
	// Subtle woven detail adds fabric character without the old harsh speckle.
	float warp = sin(uv.x * 240.0 + sin(uv.y * 19.0) * 0.12);
	float weft = sin(uv.y * 240.0 + sin(uv.x * 19.0) * 0.12);
	float weave = (warp + weft) * 0.5;
	float broad_variation = sin((uv.x * 0.73 + uv.y) * 28.0) * 0.006;
	float texture_value = 1.0 + weave * 0.012 + broad_variation;
	if (fabric_pattern == 1) {
		float twill = sin((uv.x * 0.72 + uv.y) * 180.0) * 0.014;
		texture_value += twill;
	} else if (fabric_pattern == 2) {
		float rib = sin(uv.x * 220.0) * 0.017;
		texture_value += rib;
	} else if (fabric_pattern == 3) {
		float basket_weave = sin(uv.x * 250.0) * sin(uv.y * 250.0) * 0.012;
		texture_value += basket_weave;
	} else if (fabric_pattern == 4) {
		float jersey = sin((uv.x + uv.y * 0.2) * 210.0) * 0.010;
		texture_value += jersey;
	} else if (fabric_pattern == 5) {
		float pique = sin(uv.x * 185.0) * sin(uv.y * 185.0) * 0.014;
		texture_value += pique;
	} else if (fabric_pattern == 6) {
		float leather_grain = sin(uv.x * 125.0 + sin(uv.y * 73.0) * 0.35) * 0.008;
		texture_value += leather_grain;
	}
	ALBEDO = fabric_tint.rgb * texture_value;
	ROUGHNESS = fabric_roughness;
	METALLIC = 0.0;
	SPECULAR = fabric_specular;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("fabric_tint", color)
	material.set_shader_parameter("fabric_pattern", _pattern_id(pattern))
	material.set_shader_parameter("fabric_roughness", _pattern_roughness(pattern))
	material.set_shader_parameter("fabric_specular", _pattern_specular(pattern))
	material.resource_name = material_name
	return material


static func _pattern_roughness(pattern: String) -> float:
	match pattern:
		"leather":
			return 0.62
		"nylon":
			return 0.70
		"rubber":
			return 0.88
		"fleece", "wool", "knit":
			return 0.96
		_:
			return 0.84


static func _pattern_specular(pattern: String) -> float:
	return 0.30 if pattern == "leather" else (0.24 if pattern == "nylon" else 0.18)


static func _pattern_id(pattern: String) -> int:
	match pattern:
		"denim", "twill", "wool":
			return 1
		"knit", "fleece":
			return 2
		"canvas":
			return 3
		"athletic", "nylon":
			return 4
		"pique":
			return 5
		"leather":
			return 6
		"rubber":
			return 7
		_:
			return 0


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
