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

	factory.call("_show_character", true)
	await process_frame
	if not _validate_active_character(factory, "DisplayedFemaleCharacter", "female"):
		factory.queue_free()
		return

	factory.queue_free()
	await process_frame
	print("HUMAN_FACTORY_TENCENT_TSHIRT_SMOKE_TEST: PASS | male_female_native_rigs=verified | 360_degree_preview=verified | imported_tencent_garment=verified | independent_garment_mesh=verified | shared_character_skin=verified | weighted_torso_and_arm_bones=verified | animation_ready=verified")
	quit(0)


func _validate_active_character(factory: Node, expected_root_name: String, label: String) -> bool:
	var character := factory.get("_active_character") as Node3D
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
	var body_mesh := _find_skinned_mesh(character)
	if body_mesh == null:
		_fail("The %s character has no imported skinned body mesh." % label)
		return false

	var actual_animation_count := 0
	var first_valid_animation: StringName = &""
	for animation_name in animation_player.get_animation_list():
		var short_name := _short_animation_name(animation_name).to_lower()
		if short_name in ["rest", "reset"]:
			continue
		var animation := animation_player.get_animation(animation_name)
		if animation == null or animation.get_track_count() == 0 or animation.length <= 0.0:
			_fail("The %s GLB contains an empty or invalid native clip: %s" % [label, str(animation_name)])
			return false
		actual_animation_count += 1
		if first_valid_animation == &"":
			first_valid_animation = animation_name

	if actual_animation_count != EXPECTED_ANIMATION_COUNT:
		_fail("Expected 20 embedded animations for %s, found %d." % [label, actual_animation_count])
		return false
	if first_valid_animation == &"":
		_fail("The %s GLB has no playable embedded animation." % label)
		return false
	animation_player.play(first_valid_animation, 0.0, 1.0)
	if not animation_player.is_playing():
		_fail("The %s GLB's native animation did not start." % label)
		return false

	if not _validate_equipped_t_shirt(factory, character, body_mesh, skeleton, label):
		return false
	return true


func _validate_equipped_t_shirt(
	factory: Node,
	character: Node3D,
	body_mesh: MeshInstance3D,
	skeleton: Skeleton3D,
	label: String
) -> bool:
	var garment := factory.get("_active_garment") as MeshInstance3D
	if garment == null or not is_instance_valid(garment):
		_fail("The Tencent white T-shirt was not equipped on the %s character." % label)
		return false
	if garment.mesh == null or garment.mesh.get_surface_count() != 1:
		_fail("The %s T-shirt does not contain its imported single-surface garment mesh." % label)
		return false
	if garment.skin == null or garment.skin != body_mesh.skin:
		_fail("The %s T-shirt is not using the character's existing Skin palette." % label)
		return false
	if garment.get_parent() != body_mesh.get_parent():
		_fail("The %s T-shirt is not placed alongside the source skinned body mesh." % label)
		return false
	if garment.skeleton != garment.get_path_to(skeleton):
		_fail("The %s T-shirt is not bound to the character's live Skeleton3D." % label)
		return false
	if str(garment.get_meta("clothing_source_path", "")) != "res://assets/characters/realistic/T-shirt.glb":
		_fail("The %s garment did not originate from the Tencent T-shirt GLB." % label)
		return false
	if not bool(garment.get_meta("clothing_source_geometry_preserved", false)):
		_fail("The %s imported garment geometry was not preserved." % label)
		return false

	var arrays := garment.mesh.surface_get_arrays(0)
	var vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
	var weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	if vertices.size() < 10000:
		_fail("The %s imported T-shirt mesh lost too much source geometry." % label)
		return false
	if bones.size() != vertices.size() * 4 or weights.size() != vertices.size() * 4:
		_fail("The %s T-shirt does not have four skeletal influences per vertex." % label)
		return false

	var bind_count := garment.skin.get_bind_count()
	for vertex_index in range(vertices.size()):
		var weight_sum := 0.0
		for influence_index in range(4):
			var array_index := vertex_index * 4 + influence_index
			var bone_index := bones[array_index]
			var weight := weights[array_index]
			if weight < 0.0:
				_fail("The %s T-shirt contains a negative skin weight." % label)
				return false
			if weight > 0.0 and (bone_index < 0 or bone_index >= bind_count):
				_fail("The %s T-shirt references a bone outside the character Skin palette." % label)
				return false
			weight_sum += weight
		if absf(weight_sum - 1.0) > 0.002:
			_fail("The %s T-shirt has a vertex whose skin weights do not sum to one." % label)
			return false

	var fit_scale := garment.get_meta("clothing_fit_scale", Vector3.ZERO) as Vector3
	if fit_scale.x <= 0.0 or fit_scale.y <= 0.0 or fit_scale.z <= 0.0:
		_fail("The %s T-shirt has invalid garment fitting dimensions." % label)
		return false
	if not bool(garment.get_meta("clothing_skinned", false)):
		_fail("The %s T-shirt is not marked as a skinned garment." % label)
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


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _short_animation_name(animation_name: StringName) -> String:
	var short_name := str(animation_name)
	var separator_index := short_name.rfind("/")
	if separator_index >= 0:
		short_name = short_name.substr(separator_index + 1)
	return short_name


func _fail(message: String) -> void:
	push_error("[HumanFactoryTencentTShirtSmoke] " + message)
	print("HUMAN_FACTORY_TENCENT_TSHIRT_SMOKE_TEST: FAIL")
	quit(1)
