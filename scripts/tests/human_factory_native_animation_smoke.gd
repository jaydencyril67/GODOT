extends SceneTree

const EXPECTED_ANIMATION_COUNT := 20
const ClothingFactoryScene: PackedScene = preload("res://scenes/clothing_factory.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var factory_scene := load("res://scenes/human_factory.tscn") as PackedScene
	if factory_scene == null:
		_fail("Could not load the Human Factory scene.")
		return

	var factory := factory_scene.instantiate()
	root.add_child(factory)
	await process_frame

	if not _validate_active_character(factory, "DisplayedMaleCharacter", "male"):
		factory.queue_free()
		return
	if not _validate_preview_rotation(factory):
		factory.queue_free()
		return
	if not await _validate_clothing_factory_entry(factory):
		factory.queue_free()
		return

	factory.call("_show_character", true)
	await process_frame
	if not _validate_active_character(factory, "DisplayedFemaleCharacter", "female"):
		factory.queue_free()
		return

	factory.queue_free()
	await process_frame
	print("HUMAN_FACTORY_NATIVE_ANIMATION_SMOKE_TEST: PASS | male_female_character_loading=verified | clothing_factory_navigation=verified | ash_background=verified | constructed_white_tshirt_mesh=verified | cotton_albedo_normal_roughness=verified | tangent_frame=verified | mobile_texture_budget=verified | fabric_thickness=verified | collar_hem_cuffs=verified | seam_and_drape_details=verified | uv_layout=verified | surface_normals=verified | non_degenerate_topology=verified | no_trousers=verified | rotation_360=verified")
	quit(0)


func _validate_active_character(factory: Node, expected_root_name: String, label: String) -> bool:
	var character := factory.get("_active_character") as Node
	if character == null or not is_instance_valid(character):
		_fail("The %s character did not load into the Human Factory." % label)
		return false
	if character.name != expected_root_name:
		_fail("The Human Factory loaded the wrong %s character scene." % label)
		return false

	var animation_player := factory.get("_animation_player") as AnimationPlayer
	if animation_player == null or not is_instance_valid(animation_player):
		_fail("The %s character has no imported AnimationPlayer." % label)
		return false

	var skeleton := _find_skeleton(character)
	if skeleton == null or skeleton.get_bone_count() < 70:
		_fail("The %s character is missing its 71-joint humanoid rig." % label)
		return false
	if _count_meshes(character) < 1:
		_fail("The %s character has no imported skinned mesh." % label)
		return false

	var actual_names: Array[String] = []
	var first_valid_key: StringName = &""
	for animation_key in animation_player.get_animation_list():
		var clip_name := _short_animation_name(animation_key).to_lower()
		if clip_name in ["rest", "reset"]:
			continue
		var clip := animation_player.get_animation(animation_key)
		if clip == null or clip.get_track_count() == 0 or clip.length <= 0.0:
			_fail("The %s GLB contains an empty or invalid native clip: %s" % [label, str(animation_key)])
			return false
		actual_names.append(clip_name)
		if first_valid_key == &"":
			first_valid_key = animation_key

	if actual_names.size() != EXPECTED_ANIMATION_COUNT:
		_fail("Expected 20 embedded animations for %s, found %d: %s" % [label, actual_names.size(), str(actual_names)])
		return false
	if first_valid_key == &"":
		_fail("The %s GLB has no playable embedded animation." % label)
		return false

	animation_player.play(first_valid_key, 0.0, 1.0)
	if not animation_player.is_playing():
		_fail("The %s GLB's native animation did not start." % label)
		return false
	return true


func _validate_preview_rotation(factory: Node) -> bool:
	var pivot := factory.get("_rotation_pivot") as Node3D
	if pivot == null or not is_instance_valid(pivot):
		_fail("The Human Factory has no character rotation pivot.")
		return false
	factory.call("_rotate_character_by_degrees", 90.0)
	if absf(pivot.rotation.y - PI * 0.5) > 0.001:
		_fail("The Human Factory rotation controls did not rotate the model by 90 degrees.")
		return false
	factory.call("_rotate_character_by_degrees", 270.0)
	if absf(wrapf(pivot.rotation.y, -PI, PI)) > 0.001:
		_fail("The Human Factory model cannot complete a full 360-degree rotation.")
		return false
	factory.call("_reset_character_rotation")
	return absf(pivot.rotation.y) <= 0.001


func _validate_clothing_factory_entry(factory: Node) -> bool:
	var button := factory.find_child("ClothingFactoryButton", true, false) as Button
	if button == null or button.text != "CLOTHING FACTORY":
		_fail("The Human Factory does not expose the separate Clothing Factory button.")
		return false

	var navigation_state := {"requested": false}
	factory.connect("clothing_factory_requested", func(): navigation_state["requested"] = true)
	button.pressed.emit()
	if not bool(navigation_state["requested"]):
		_fail("The Clothing Factory button did not emit its navigation request.")
		return false

	if ClothingFactoryScene == null:
		_fail("The standalone Clothing Factory scene could not be loaded.")
		return false
	var clothing_factory := ClothingFactoryScene.instantiate()
	if clothing_factory == null:
		_fail("The standalone Clothing Factory scene could not be instantiated.")
		return false
	root.add_child(clothing_factory)
	await process_frame
	var environment_node := clothing_factory.get_node_or_null("ClothingFactoryEnvironment") as WorldEnvironment
	if environment_node == null or environment_node.environment == null:
		_fail("The Clothing Factory has no background environment.")
		clothing_factory.queue_free()
		return false
	if environment_node.environment.background_mode != Environment.BG_COLOR or environment_node.environment.background_color != Color("#A6A6A6"):
		_fail("The Clothing Factory background is not the requested plain ash colour.")
		clothing_factory.queue_free()
		return false
	var shirt := clothing_factory.get_node_or_null("RawWhiteTShirtMesh") as MeshInstance3D
	if shirt == null or shirt.mesh == null:
		_fail("The Clothing Factory did not generate its raw white T-shirt mesh.")
		clothing_factory.queue_free()
		return false
	if _count_meshes(clothing_factory) != 1:
		_fail("The first-stage Clothing Factory must contain only one garment mesh; trousers and other garments are out of scope.")
		clothing_factory.queue_free()
		return false
	if shirt.mesh.get_surface_count() != 1:
		_fail("The raw T-shirt must be one plain, untextured mesh surface.")
		clothing_factory.queue_free()
		return false

	var mesh_arrays: Array = shirt.mesh.surface_get_arrays(0)
	var vertices := mesh_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := mesh_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var tangents := mesh_arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array
	var uvs := mesh_arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var indices := mesh_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	if vertices.size() < 800 or indices.size() < 5000:
		_fail("The refined T-shirt mesh has insufficient quad-panel geometry.")
		clothing_factory.queue_free()
		return false
	if normals.size() != vertices.size() or uvs.size() != vertices.size():
		_fail("The T-shirt mesh must have a normal and UV coordinate for every vertex.")
		clothing_factory.queue_free()
		return false
	if tangents.size() != vertices.size() * 4:
		_fail("The T-shirt mesh must include a generated tangent frame for normal mapping.")
		clothing_factory.queue_free()
		return false
	for vertex_index in range(vertices.size()):
		if normals[vertex_index].length_squared() < 0.8 or normals[vertex_index].length_squared() > 1.2:
			_fail("The T-shirt contains a missing or invalid generated surface normal.")
			clothing_factory.queue_free()
			return false
		var uv := uvs[vertex_index]
		if uv.x < -0.001 or uv.x > 1.001 or uv.y < -0.001 or uv.y > 1.001:
			_fail("The T-shirt UV layout extends outside its normalized 0-to-1 garment space.")
			clothing_factory.queue_free()
			return false
	for triangle_index in range(0, indices.size(), 3):
		var a := vertices[indices[triangle_index]]
		var b := vertices[indices[triangle_index + 1]]
		var c := vertices[indices[triangle_index + 2]]
		if (b - a).cross(c - a).length_squared() < 0.0000000001:
			_fail("The T-shirt topology contains a degenerate triangle.")
			clothing_factory.queue_free()
			return false
	var shirt_bounds := shirt.mesh.get_aabb()
	if shirt_bounds.size.x < 1.1 or shirt_bounds.size.y < 0.75 or shirt_bounds.size.z < 0.20:
		_fail("The raw T-shirt mesh does not have full torso, sleeve and cloth depth.")
		clothing_factory.queue_free()
		return false
	var fabric_thickness := float(shirt.get_meta("fabric_thickness_m", 0.0))
	if fabric_thickness < 0.005 or fabric_thickness > 0.010:
		_fail("The T-shirt does not contain the expected thin inner fabric shell.")
		clothing_factory.queue_free()
		return false
	var constructed_features: PackedStringArray = shirt.get_meta("constructed_features", PackedStringArray())
	var required_features := [
		"fabric_inner_surface",
		"closed_edge_returns",
		"crew_neck_collar",
		"finished_lower_hem",
		"finished_sleeve_cuffs",
		"raised_seam_details",
		"subtle_drape_folds"
	]
	for feature in required_features:
		if not constructed_features.has(feature):
			_fail("The T-shirt construction is missing a required Step 3 feature: %s" % feature)
			clothing_factory.queue_free()
			return false
	var shirt_material := shirt.material_override as StandardMaterial3D
	if shirt_material == null or shirt_material.albedo_color != Color.WHITE:
		_fail("The T-shirt must retain a neutral white fabric base colour.")
		clothing_factory.queue_free()
		return false
	if shirt_material.albedo_texture == null or not shirt_material.normal_enabled or shirt_material.normal_texture == null or shirt_material.roughness_texture == null:
		_fail("The procedural cotton material must provide albedo, normal and roughness maps.")
		clothing_factory.queue_free()
		return false
	if absf(shirt_material.normal_scale - 0.42) > 0.001 or absf(shirt_material.roughness - 0.92) > 0.01 or shirt_material.metallic != 0.0:
		_fail("The cotton material has incorrect normal, roughness or metallic settings.")
		clothing_factory.queue_free()
		return false
	if shirt_material.uv1_scale != Vector3(8.0, 8.0, 1.0):
		_fail("The cotton weave must use the intended repeat scale for a fine fabric grain.")
		clothing_factory.queue_free()
		return false
	if shirt_material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		_fail("The cotton material must use mipmapped linear filtering for stable mobile rendering.")
		clothing_factory.queue_free()
		return false
	var albedo_image := shirt_material.albedo_texture.get_image()
	var normal_image := shirt_material.normal_texture.get_image()
	var roughness_image := shirt_material.roughness_texture.get_image()
	if albedo_image == null or normal_image == null or roughness_image == null:
		_fail("The cotton texture maps must be readable image textures.")
		clothing_factory.queue_free()
		return false
	if albedo_image.get_width() != 256 or albedo_image.get_height() != 256 or normal_image.get_width() != 256 or roughness_image.get_width() != 256:
		_fail("The procedural cotton maps must use the optimized 256-pixel texture size.")
		clothing_factory.queue_free()
		return false
	var fabric_sample := albedo_image.get_pixel(40, 80)
	if fabric_sample.r < 0.90 or fabric_sample.r > 1.0 or fabric_sample.r != fabric_sample.g or fabric_sample.g != fabric_sample.b:
		_fail("The cotton albedo map must remain neutral white without a colour tint.")
		clothing_factory.queue_free()
		return false
	var normal_sample_a := normal_image.get_pixel(30, 30)
	var normal_sample_b := normal_image.get_pixel(32, 30)
	if normal_sample_a.is_equal_approx(normal_sample_b):
		_fail("The cotton normal map does not contain woven surface detail.")
		clothing_factory.queue_free()
		return false
	var fabric_type := str(shirt.get_meta("fabric_material_type", ""))
	if fabric_type != "procedural_cotton_plain_weave" or int(shirt.get_meta("fabric_texture_size", 0)) != 256:
		_fail("The shirt is not using the registered procedural cotton fabric profile.")
		clothing_factory.queue_free()
		return false
	clothing_factory.queue_free()
	return true


func _find_skinned_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null and mesh_instance.skin != null:
			return mesh_instance
	for child in node.get_children():
		var found := _find_skinned_mesh(child)
		if found != null:
			return found
	return null


func _short_animation_name(animation_name: StringName) -> String:
	var short_name := str(animation_name)
	var separator_index := short_name.rfind("/")
	if separator_index >= 0:
		short_name = short_name.substr(separator_index + 1)
	return short_name


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _count_meshes(node: Node) -> int:
	var total := 1 if node is MeshInstance3D and (node as MeshInstance3D).mesh != null else 0
	for child in node.get_children():
		total += _count_meshes(child)
	return total


func _fail(message: String) -> void:
	push_error("[HumanFactoryNativeAnimationSmoke] " + message)
	print("HUMAN_FACTORY_NATIVE_ANIMATION_SMOKE_TEST: FAIL")
	quit(1)
