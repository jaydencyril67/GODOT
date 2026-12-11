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
		push_warning("[HumanFactoryClothing] A skinned body mesh, Skin palette and Skeleton3D are required.")
		return null

	var mesh_from_skeleton := source_mesh.global_transform.affine_inverse() * skeleton.global_transform
	var bind_map := _make_skin_bind_map(source_mesh.skin, skeleton)
	for required_bone in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]:
		var skeleton_bone := skeleton.find_bone(StringName(required_bone))
		var bind_index := _skin_bind_index(bind_map, required_bone)
		if skeleton_bone < 0 or bind_index < 0:
			var bind_names: Array[String] = []
			for bind in range(source_mesh.skin.get_bind_count()):
				bind_names.append("%d:%s->%d" % [bind, str(source_mesh.skin.get_bind_name(bind)), source_mesh.skin.get_bind_bone(bind)])
			push_warning("[HumanFactoryClothing] Required rig bone is unresolved: %s | skeleton=%d | skin_binds=%d | bindings=%s" % [required_bone, skeleton_bone, source_mesh.skin.get_bind_count(), str(bind_names)])
			return null

	var top_data := _new_surface_data()
	var lower_data := _new_surface_data()
	var shoe_data := _new_surface_data()
	if not _build_upper_garment(top_data, skeleton, mesh_from_skeleton, bind_map, style):
		return null
	if not _build_lower_garment(lower_data, skeleton, mesh_from_skeleton, bind_map, style):
		return null
	if not _build_footwear(shoe_data, skeleton, mesh_from_skeleton, bind_map):
		return null

	var generated_mesh := ArrayMesh.new()
	var part_data := [top_data, lower_data, shoe_data]
	var part_names := ["top", "bottom", "shoes"]
	var triangle_counts: Dictionary = {}
	var vertex_counts: Dictionary = {}
	for part_index in range(part_data.size()):
		var data: Dictionary = part_data[part_index]
		if data["indices"].size() < 36 or data["vertices"].size() < 24:
			push_warning("[HumanFactoryClothing] Independent garment geometry is incomplete for " + str(part_names[part_index]))
			return null
		var arrays := _surface_to_arrays(data)
		generated_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var part_name := str(part_names[part_index])
		var pattern_key := "pattern" if part_name == "top" else ("lower_pattern" if part_name == "bottom" else "shoe_pattern")
		var material := _make_fabric_material(
			Color(str(_get_part_color(style, part_name))),
			"HumanFactory_%s_%s" % [part_name.capitalize(), str(style["id"])],
			str(style.get(pattern_key, "cotton"))
		)
		generated_mesh.surface_set_material(generated_mesh.get_surface_count() - 1, material)
		triangle_counts[part_name] = floori(float(data["indices"].size()) / 3.0)
		vertex_counts[part_name] = data["vertices"].size()

	if generated_mesh.get_surface_count() != 3:
		push_warning("[HumanFactoryClothing] A complete top, lower garment and footwear mesh is required.")
		return null

	var garment := MeshInstance3D.new()
	garment.name = "HumanFactoryOutfit_" + str(style["id"])
	garment.mesh = generated_mesh
	# The garment has its own vertices and topology, while sharing only the
	# character's Skin bind palette and Skeleton3D for native animation.
	garment.skin = source_mesh.skin
	garment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	garment.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	garment.transform = source_mesh.transform
	source_mesh.get_parent().add_child(garment)
	garment.skeleton = garment.get_path_to(skeleton)

	var total_triangles := int(triangle_counts["top"]) + int(triangle_counts["bottom"]) + int(triangle_counts["shoes"])
	var total_vertices := int(vertex_counts["top"]) + int(vertex_counts["bottom"]) + int(vertex_counts["shoes"])
	garment.set_meta("clothing_gender", gender.to_lower())
	garment.set_meta("clothing_style_id", str(style["id"]))
	garment.set_meta("clothing_style_name", str(style["name"]))
	garment.set_meta("clothing_style_index", style_index)
	garment.set_meta("clothing_triangle_count", total_triangles)
	garment.set_meta("clothing_top_triangles", int(triangle_counts["top"]))
	garment.set_meta("clothing_bottom_triangles", int(triangle_counts["bottom"]))
	garment.set_meta("clothing_shoe_triangles", int(triangle_counts["shoes"]))
	garment.set_meta("clothing_top_vertices", int(vertex_counts["top"]))
	garment.set_meta("clothing_bottom_vertices", int(vertex_counts["bottom"]))
	garment.set_meta("clothing_shoe_vertices", int(vertex_counts["shoes"]))
	garment.set_meta("clothing_geometry_vertex_count", total_vertices)
	garment.set_meta("clothing_part_count", 3)
	garment.set_meta("clothing_has_front_back", true)
	garment.set_meta("clothing_has_closed_edges", true)
	garment.set_meta("clothing_skinned", true)
	garment.set_meta("clothing_geometry_independent_of_body", true)
	garment.set_meta("clothing_geometry_source", "independent_skeleton_derived_garment_panels")
	garment.set_meta("clothing_skin_source", "shared_skeleton_bind_palette_independent_garment_weights")
	garment.set_meta("clothing_animation_safe", true)
	garment.set_meta("clothing_physics_mode", "shared_skeleton_skinning_no_per_frame_simulation")
	garment.set_meta("clothing_mobile_optimized", true)
	garment.set_meta("clothing_fit_mode", "skeleton_derived_pattern_panels_no_body_scaling")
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


static func _new_surface_data() -> Dictionary:
	return {
		"vertices": [],
		"normals": [],
		"uvs": [],
		"indices": [],
		"bones": [],
		"weights": []
	}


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


static func _bone_position(
	skeleton: Skeleton3D,
	mesh_from_skeleton: Transform3D,
	bone_name: String
) -> Vector3:
	var bone_index := skeleton.find_bone(StringName(bone_name))
	if bone_index < 0:
		return Vector3.ZERO
	return mesh_from_skeleton * skeleton.get_bone_global_rest(bone_index).origin


static func _build_upper_garment(
	data: Dictionary,
	skeleton: Skeleton3D,
	mesh_from_skeleton: Transform3D,
	bind_map: Dictionary,
	style: Dictionary
) -> bool:
	var pelvis := _bone_position(skeleton, mesh_from_skeleton, "pelvis")
	var spine_01 := _bone_position(skeleton, mesh_from_skeleton, "spine_01")
	var spine_02 := _bone_position(skeleton, mesh_from_skeleton, "spine_02")
	var spine_03 := _bone_position(skeleton, mesh_from_skeleton, "spine_03")
	var neck := _bone_position(skeleton, mesh_from_skeleton, "neck_01")
	var upper_l := _bone_position(skeleton, mesh_from_skeleton, "upperarm_l")
	var upper_r := _bone_position(skeleton, mesh_from_skeleton, "upperarm_r")
	var thigh_l := _bone_position(skeleton, mesh_from_skeleton, "thigh_l")
	var thigh_r := _bone_position(skeleton, mesh_from_skeleton, "thigh_r")

	var shoulder_half := maxf(absf(upper_l.x - upper_r.x) * 0.5, 0.105)
	var hip_half := maxf(absf(thigh_l.x - thigh_r.x) * 0.5, 0.055)
	var shoulder_radius := clampf(shoulder_half * 0.86, 0.115, 0.185)
	var waist_radius := clampf(hip_half + 0.040, 0.095, 0.155)
	var shoulder_depth := maxf(0.060, shoulder_radius * 0.56)
	var waist_depth := maxf(0.055, waist_radius * 0.58)

	var points: Array[Vector3] = [
		pelvis + Vector3.UP * -0.035,
		pelvis + Vector3.UP * 0.020,
		spine_01,
		spine_02,
		spine_03,
		neck + Vector3.UP * -0.035
	]
	var radius_x: Array[float] = [
		waist_radius * 0.96,
		waist_radius,
		lerpf(waist_radius, shoulder_radius * 0.92, 0.42),
		shoulder_radius * 0.92,
		shoulder_radius,
		0.057
	]
	var radius_z: Array[float] = [
		waist_depth * 0.96,
		waist_depth,
		lerpf(waist_depth, shoulder_depth * 0.92, 0.42),
		shoulder_depth * 0.92,
		shoulder_depth,
		0.047
	]
	var bone_names: Array[StringName] = [
		&"pelvis", &"pelvis", &"spine_01", &"spine_02", &"spine_03", &"neck_01"
	]
	_append_path_tube(data, points, radius_x, radius_z, bone_names, bind_map, 16)

	var sleeve_mode := str(style.get("sleeve", "short"))
	if sleeve_mode != "none":
		var sleeve_fraction := 0.56 if sleeve_mode == "short" else (0.34 if sleeve_mode == "cap" else 1.0)
		for side in ["l", "r"]:
			var clavicle_name: String = "clavicle_" + str(side)
			var upper_name: String = "upperarm_" + str(side)
			var lower_name: String = "lowerarm_" + str(side)
			var hand_name: String = "hand_" + str(side)
			var shoulder := _bone_position(skeleton, mesh_from_skeleton, clavicle_name)
			var upper := _bone_position(skeleton, mesh_from_skeleton, upper_name)
			var elbow := _bone_position(skeleton, mesh_from_skeleton, lower_name)
			var wrist := _bone_position(skeleton, mesh_from_skeleton, hand_name)
			var arm_scale := clampf(shoulder_half * 0.31, 0.038, 0.052)
			var arm_points: Array[Vector3] = [shoulder]
			var arm_radii_x: Array[float] = [arm_scale * 1.20]
			var arm_radii_z: Array[float] = [arm_scale * 1.08]
			var arm_bones: Array[StringName] = [StringName(clavicle_name)]
			if sleeve_mode == "long":
				arm_points.append(upper)
				arm_points.append(elbow)
				arm_points.append(wrist - (wrist - elbow).normalized() * 0.018)
				arm_radii_x.append(arm_scale * 1.10)
				arm_radii_x.append(arm_scale * 0.90)
				arm_radii_x.append(arm_scale * 0.68)
				arm_radii_z.append(arm_scale * 1.02)
				arm_radii_z.append(arm_scale * 0.86)
				arm_radii_z.append(arm_scale * 0.64)
				arm_bones.append(StringName(upper_name))
				arm_bones.append(StringName(lower_name))
				arm_bones.append(StringName(lower_name))
			else:
				arm_points.append(upper.lerp(elbow, sleeve_fraction))
				arm_radii_x.append(arm_scale * (0.92 if sleeve_mode == "cap" else 0.84))
				arm_radii_z.append(arm_scale * (0.92 if sleeve_mode == "cap" else 0.82))
				arm_bones.append(StringName(upper_name))
			_append_path_tube(data, arm_points, arm_radii_x, arm_radii_z, arm_bones, bind_map, 10)

	return data["indices"].size() >= 36


static func _build_lower_garment(
	data: Dictionary,
	skeleton: Skeleton3D,
	mesh_from_skeleton: Transform3D,
	bind_map: Dictionary,
	style: Dictionary
) -> bool:
	var pelvis := _bone_position(skeleton, mesh_from_skeleton, "pelvis")
	var thigh_l := _bone_position(skeleton, mesh_from_skeleton, "thigh_l")
	var thigh_r := _bone_position(skeleton, mesh_from_skeleton, "thigh_r")
	var hip_half := clampf(absf(thigh_l.x - thigh_r.x) * 0.5 + 0.040, 0.095, 0.155)
	var hip_depth := maxf(0.064, hip_half * 0.66)
	var waist_extra := 0.025 if float(style.get("lower_start", 0.075)) > 0.50 else 0.0
	var hip_points: Array[Vector3] = [
		pelvis + Vector3.UP * (0.055 + waist_extra),
		pelvis + Vector3.UP * 0.010,
		pelvis + Vector3.UP * -0.075,
		pelvis + Vector3.UP * -0.160
	]
	var hip_radius_x: Array[float] = [hip_half * 0.96, hip_half, hip_half * 0.98, hip_half * 0.86]
	var hip_radius_z: Array[float] = [hip_depth * 0.94, hip_depth, hip_depth * 0.98, hip_depth * 0.82]
	var hip_bones: Array[StringName] = [&"pelvis", &"pelvis", &"pelvis", &"pelvis"]
	_append_path_tube(data, hip_points, hip_radius_x, hip_radius_z, hip_bones, bind_map, 16)

	var is_shorts := str(style.get("lower_kind", "pants")) == "shorts"
	for side in ["l", "r"]:
		var thigh_name: String = "thigh_" + str(side)
		var calf_name: String = "calf_" + str(side)
		var foot_name: String = "foot_" + str(side)
		var thigh := _bone_position(skeleton, mesh_from_skeleton, thigh_name)
		var calf := _bone_position(skeleton, mesh_from_skeleton, calf_name)
		var foot := _bone_position(skeleton, mesh_from_skeleton, foot_name)
		var leg_direction := (calf - thigh).normalized()
		var start := thigh - leg_direction * 0.045
		var leg_points: Array[Vector3] = [start]
		var leg_radius_x: Array[float] = [0.066]
		var leg_radius_z: Array[float] = [0.060]
		var leg_bones: Array[StringName] = [StringName(thigh_name)]
		if is_shorts:
			leg_points.append(thigh.lerp(calf, 0.25))
			leg_points.append(thigh.lerp(calf, 0.47))
			leg_radius_x.append(0.061)
			leg_radius_x.append(0.057)
			leg_radius_z.append(0.057)
			leg_radius_z.append(0.053)
			leg_bones.append(StringName(thigh_name))
			leg_bones.append(StringName(thigh_name))
		else:
			leg_points.append(thigh.lerp(calf, 0.38))
			leg_points.append(calf)
			leg_points.append(calf.lerp(foot, 0.86))
			leg_radius_x.append(0.058)
			leg_radius_x.append(0.047)
			leg_radius_x.append(0.036)
			leg_radius_z.append(0.055)
			leg_radius_z.append(0.044)
			leg_radius_z.append(0.034)
			leg_bones.append(StringName(thigh_name))
			leg_bones.append(StringName(calf_name))
			leg_bones.append(StringName(calf_name))
		_append_path_tube(data, leg_points, leg_radius_x, leg_radius_z, leg_bones, bind_map, 12)

	return data["indices"].size() >= 36


static func _build_footwear(
	data: Dictionary,
	skeleton: Skeleton3D,
	mesh_from_skeleton: Transform3D,
	bind_map: Dictionary
) -> bool:
	for side in ["l", "r"]:
		var foot_name: String = "foot_" + str(side)
		var ball_name: String = "ball_" + str(side)
		var foot := _bone_position(skeleton, mesh_from_skeleton, foot_name)
		var ball := _bone_position(skeleton, mesh_from_skeleton, ball_name)
		var forward := ball - foot
		forward.y = 0.0
		if forward.length_squared() < 0.0004:
			forward = Vector3.FORWARD
		forward = forward.normalized()
		var shoe_points: Array[Vector3] = [
			foot - forward * 0.075 + Vector3.DOWN * 0.012,
			foot + forward * 0.025 + Vector3.DOWN * 0.008,
			ball + forward * 0.095 + Vector3.DOWN * 0.010
		]
		var shoe_radius_x: Array[float] = [0.040, 0.052, 0.034]
		var shoe_radius_z: Array[float] = [0.030, 0.034, 0.020]
		var shoe_bones: Array[StringName] = [
			StringName(foot_name), StringName(foot_name), StringName(ball_name)
		]
		_append_path_tube(data, shoe_points, shoe_radius_x, shoe_radius_z, shoe_bones, bind_map, 12)
	return data["indices"].size() >= 36


static func _append_path_tube(
	data: Dictionary,
	points: Array[Vector3],
	radius_a: Array[float],
	radius_b: Array[float],
	bone_names: Array[StringName],
	bind_map: Dictionary,
	radial_segments: int
) -> void:
	if points.size() < 2 or radius_a.size() != points.size() or radius_b.size() != points.size() or bone_names.size() != points.size():
		return

	var centers: Array[Vector3] = []
	var sampled_radius_a: Array[float] = []
	var sampled_radius_b: Array[float] = []
	var sampled_bone_a: Array[StringName] = []
	var sampled_bone_b: Array[StringName] = []
	var sampled_bone_weight: Array[float] = []
	var sample_steps := 4
	for segment_index in range(points.size() - 1):
		for step in range(sample_steps + 1):
			if segment_index > 0 and step == 0:
				continue
			var t := float(step) / float(sample_steps)
			centers.append(points[segment_index].lerp(points[segment_index + 1], t))
			sampled_radius_a.append(lerpf(radius_a[segment_index], radius_a[segment_index + 1], t))
			sampled_radius_b.append(lerpf(radius_b[segment_index], radius_b[segment_index + 1], t))
			sampled_bone_a.append(bone_names[segment_index])
			sampled_bone_b.append(bone_names[segment_index + 1])
			sampled_bone_weight.append(t)

	var ring_starts: Array[int] = []
	for ring_index in range(centers.size()):
		var before_index := maxi(0, ring_index - 1)
		var after_index := mini(centers.size() - 1, ring_index + 1)
		var tangent := (centers[after_index] - centers[before_index]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		var reference_axis := Vector3.UP
		if absf(tangent.dot(reference_axis)) > 0.92:
			reference_axis = Vector3.FORWARD
		var axis_a := tangent.cross(reference_axis).normalized()
		var axis_b := tangent.cross(axis_a).normalized()
		var ring_start: int = data["vertices"].size()
		ring_starts.append(ring_start)
		for radial_index in range(radial_segments):
			var angle := TAU * float(radial_index) / float(radial_segments)
			var cos_angle := cos(angle)
			var sin_angle := sin(angle)
			var radial := (axis_a * cos_angle + axis_b * sin_angle).normalized()
			var position := (
				centers[ring_index]
				+ axis_a * cos_angle * sampled_radius_a[ring_index]
				+ axis_b * sin_angle * sampled_radius_b[ring_index]
			)
			var uv := Vector2(float(radial_index) / float(radial_segments), float(ring_index) / float(maxi(1, centers.size() - 1)))
			_append_weighted_vertex(
				data,
				position,
				radial,
				uv,
				_skin_bind_index(bind_map, str(sampled_bone_a[ring_index])),
				_skin_bind_index(bind_map, str(sampled_bone_b[ring_index])),
				sampled_bone_weight[ring_index]
			)

	if ring_starts.is_empty():
		return
	for ring_index in range(1, ring_starts.size()):
		var previous_start := ring_starts[ring_index - 1]
		var current_start := ring_starts[ring_index]
		for radial_index in range(radial_segments):
			var next_index := (radial_index + 1) % radial_segments
			var a := previous_start + radial_index
			var b := previous_start + next_index
			var c := current_start + next_index
			var d := current_start + radial_index
			data["indices"].append_array([a, b, c, a, c, d])

	var start_tangent := (centers[1] - centers[0]).normalized()
	var end_tangent := (centers[centers.size() - 1] - centers[centers.size() - 2]).normalized()
	var start_center: int = data["vertices"].size()
	_append_weighted_vertex(data, centers[0], -start_tangent, Vector2(0.5, 0.0), _skin_bind_index(bind_map, str(bone_names[0])), int(bind_map.get(str(bone_names[0]).to_lower(), 0)), 0.0)
	var end_center: int = data["vertices"].size()
	_append_weighted_vertex(data, centers[centers.size() - 1], end_tangent, Vector2(0.5, 1.0), _skin_bind_index(bind_map, str(bone_names[bone_names.size() - 1])), int(bind_map.get(str(bone_names[bone_names.size() - 1]).to_lower(), 0)), 0.0)
	for radial_index in range(radial_segments):
		var next_index := (radial_index + 1) % radial_segments
		data["indices"].append_array([
			start_center, ring_starts[0] + next_index, ring_starts[0] + radial_index,
			end_center, ring_starts[ring_starts.size() - 1] + radial_index, ring_starts[ring_starts.size() - 1] + next_index
		])


static func _append_weighted_vertex(
	data: Dictionary,
	position: Vector3,
	normal: Vector3,
	uv: Vector2,
	bone_a: int,
	bone_b: int,
	weight_b: float
) -> void:
	data["vertices"].append(position)
	data["normals"].append(normal.normalized())
	data["uvs"].append(uv)
	var blend := clampf(weight_b, 0.0, 1.0)
	if bone_a == bone_b:
		blend = 0.0
	data["bones"].append_array([bone_a, bone_b, bone_a, bone_a])
	data["weights"].append_array([1.0 - blend, blend, 0.0, 0.0])


static func _surface_to_arrays(data: Dictionary) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for value in data["vertices"]:
		vertices.append(value)
	for value in data["normals"]:
		normals.append(value)
	for value in data["uvs"]:
		uvs.append(value)
	for value in data["indices"]:
		indices.append(value)
	for value in data["bones"]:
		bones.append(value)
	for value in data["weights"]:
		weights.append(value)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	return arrays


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
	float warp = sin(uv.x * 260.0 + sin(uv.y * 23.0) * 0.14);
	float weft = sin(uv.y * 260.0 + sin(uv.x * 23.0) * 0.14);
	float weave = (warp + weft) * 0.5;
	float texture_value = 1.0 + weave * 0.010;
	if (fabric_pattern == 1) {
		texture_value += sin((uv.x * 0.72 + uv.y) * 180.0) * 0.014;
	} else if (fabric_pattern == 2) {
		texture_value += sin(uv.x * 220.0) * 0.017;
	} else if (fabric_pattern == 3) {
		texture_value += sin(uv.x * 250.0) * sin(uv.y * 250.0) * 0.012;
	} else if (fabric_pattern == 4) {
		texture_value += sin((uv.x + uv.y * 0.2) * 210.0) * 0.010;
	} else if (fabric_pattern == 5) {
		texture_value += sin(uv.x * 185.0) * sin(uv.y * 185.0) * 0.014;
	} else if (fabric_pattern == 6) {
		texture_value += sin(uv.x * 125.0 + sin(uv.y * 73.0) * 0.35) * 0.008;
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
