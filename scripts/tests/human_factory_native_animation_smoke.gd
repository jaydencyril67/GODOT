extends SceneTree

const EXPECTED_ANIMATION_COUNT := 20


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
	if not await _validate_clothing_catalog(factory, "male"):
		factory.queue_free()
		return

	factory.call("_show_character", true)
	await process_frame
	if not _validate_active_character(factory, "DisplayedFemaleCharacter", "female"):
		factory.queue_free()
		return
	if not await _validate_clothing_catalog(factory, "female"):
		factory.queue_free()
		return

	factory.queue_free()
	await process_frame
	print("HUMAN_FACTORY_NATIVE_ANIMATION_SMOKE_TEST: PASS | male_complete_outfits=10 | female_complete_outfits=10 | independent_skeleton_garments=verified | skin_weights=verified | rotation_360=verified")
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


func _validate_clothing_catalog(factory: Node, expected_gender: String) -> bool:
	var character := factory.get("_active_character") as Node3D
	var clothe_button := factory.get("_clothe_button") as Button
	var clothing_status := factory.get("_clothing_status_label") as Label
	if character == null or not is_instance_valid(character):
		_fail("The %s clothing test has no active character." % expected_gender)
		return false
	if clothe_button == null or clothe_button.disabled or clothe_button.text != "CLOTHE":
		_fail("The Human Factory CLOTHE button is missing or unavailable for %s." % expected_gender)
		return false
	if clothing_status == null:
		_fail("The Human Factory clothing status label is missing.")
		return false

	var source_mesh := _find_skinned_mesh(character)
	var skeleton := _find_skeleton(character)
	if source_mesh == null or skeleton == null or source_mesh.skin == null:
		_fail("The %s character does not expose a reusable skinned source mesh." % expected_gender)
		return false

	var found_style_ids: Dictionary = {}
	for style_index in range(10):
		factory.call("_on_clothe_button_pressed")
		await process_frame
		var garment := factory.get("_active_clothing") as MeshInstance3D
		if garment == null or not is_instance_valid(garment):
			_fail("The %s CLOTHE button failed to generate outfit %d." % [expected_gender, style_index + 1])
			return false
		if str(garment.get_meta("clothing_gender", "")) != expected_gender:
			_fail("The %s character received a clothing item from the wrong gender catalogue." % expected_gender)
			return false

		var style_id := str(garment.get_meta("clothing_style_id", ""))
		if style_id.is_empty() or found_style_ids.has(style_id):
			_fail("The %s clothing catalogue contains a missing or repeated outfit at index %d." % [expected_gender, style_index])
			return false
		found_style_ids[style_id] = true

		if garment.mesh == null or not garment.mesh is ArrayMesh or garment.mesh.get_surface_count() != 3:
			_fail("The %s outfit %d must contain exactly three separate garment meshes." % [expected_gender, style_index + 1])
			return false
		if str(garment.get_meta("clothing_fit_mode", "")) != "skeleton_derived_pattern_panels_no_body_scaling":
			_fail("The %s outfit %d is not using the independent skeleton-derived garment fit." % [expected_gender, style_index + 1])
			return false
		if not bool(garment.get_meta("clothing_geometry_independent_of_body", false)):
			_fail("The %s outfit %d was generated from body surface geometry." % [expected_gender, style_index + 1])
			return false
		if str(garment.get_meta("clothing_geometry_source", "")) != "independent_skeleton_derived_garment_panels":
			_fail("The %s outfit %d does not use independent garment geometry." % [expected_gender, style_index + 1])
			return false
		if not bool(garment.get_meta("clothing_has_front_back", false)) or not bool(garment.get_meta("clothing_has_closed_edges", false)):
			_fail("The %s outfit %d is not a complete 360-degree garment surface." % [expected_gender, style_index + 1])
			return false
		if int(garment.get_meta("clothing_part_count", 0)) != 3:
			_fail("The %s outfit %d does not contain upper, lower and footwear layers." % [expected_gender, style_index + 1])
			return false
		if int(garment.get_meta("clothing_geometry_vertex_count", 0)) < 120:
			_fail("The %s outfit %d has insufficient independent garment vertices." % [expected_gender, style_index + 1])
			return false
		if int(garment.get_meta("clothing_top_triangles", 0)) <= 0 or int(garment.get_meta("clothing_bottom_triangles", 0)) <= 0 or int(garment.get_meta("clothing_shoe_triangles", 0)) <= 0:
			_fail("The %s outfit %d has an empty upper, lower or footwear layer." % [expected_gender, style_index + 1])
			return false
		if garment.skin != source_mesh.skin:
			_fail("The %s outfit %d does not share the active skeleton's Skin bind palette." % [expected_gender, style_index + 1])
			return false

		var garment_skeleton := garment.get_node_or_null(garment.get_skeleton_path()) as Skeleton3D
		if garment_skeleton != skeleton:
			_fail("The %s outfit %d is not attached to the active character skeleton." % [expected_gender, style_index + 1])
			return false

		for surface_index in range(garment.mesh.get_surface_count()):
			var arrays: Array = garment.mesh.surface_get_arrays(surface_index)
			if arrays.size() <= Mesh.ARRAY_WEIGHTS:
				_fail("The %s outfit %d surface %d is missing skin-weight arrays." % [expected_gender, style_index + 1, surface_index])
				return false
			var outfit_bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
			var outfit_weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
			var outfit_vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var outfit_normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
			var outfit_uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
			var outfit_indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			if outfit_vertices.size() < 24 or outfit_normals.size() != outfit_vertices.size() or outfit_uvs.size() != outfit_vertices.size():
				_fail("The %s outfit %d surface %d has incomplete geometry, normals or UVs." % [expected_gender, style_index + 1, surface_index])
				return false
			if outfit_bones.size() != outfit_vertices.size() * 4 or outfit_weights.size() != outfit_vertices.size() * 4:
				_fail("The %s outfit %d surface %d has invalid four-influence skin arrays." % [expected_gender, style_index + 1, surface_index])
				return false
			if outfit_indices.size() < 120:
				_fail("The %s outfit %d surface %d has too little independent garment geometry." % [expected_gender, style_index + 1, surface_index])
				return false

			var min_x := INF
			var max_x := -INF
			var min_z := INF
			var max_z := -INF
			for vertex in outfit_vertices:
				min_x = minf(min_x, vertex.x)
				max_x = maxf(max_x, vertex.x)
				min_z = minf(min_z, vertex.z)
				max_z = maxf(max_z, vertex.z)
			if max_x - min_x < 0.055 or max_z - min_z < 0.055:
				_fail("The %s outfit %d surface %d is not wrapping the character front, back and sides." % [expected_gender, style_index + 1, surface_index])
				return false

			for vertex_index in range(outfit_vertices.size()):
				var weight_sum := 0.0
				for influence in range(4):
					var data_index := vertex_index * 4 + influence
					var weight := outfit_weights[data_index]
					weight_sum += weight
					if weight > 0.0001 and (outfit_bones[data_index] < 0 or outfit_bones[data_index] >= garment.skin.get_bind_count()):
						_fail("The %s outfit %d references an invalid skeleton bind at vertex %d." % [expected_gender, style_index + 1, vertex_index])
						return false
				if absf(weight_sum - 1.0) > 0.01:
					_fail("The %s outfit %d has unnormalized skin weights at vertex %d." % [expected_gender, style_index + 1, vertex_index])
					return false

		if not bool(garment.get_meta("clothing_animation_safe", false)):
			_fail("The %s outfit %d is not marked as animation-safe skinned clothing." % [expected_gender, style_index + 1])
			return false

	if found_style_ids.size() != 10:
		_fail("Expected 10 unique %s tops, found %d." % [expected_gender, found_style_ids.size()])
		return false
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
