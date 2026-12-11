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

	factory.call("_show_character", true)
	await process_frame
	if not _validate_active_character(factory, "DisplayedFemaleCharacter", "female"):
		factory.queue_free()
		return

	factory.queue_free()
	await process_frame
	print("HUMAN_FACTORY_NATIVE_ANIMATION_SMOKE_TEST: PASS")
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
	for animation_key in animation_player.get_animation_list():
		var clip_name := _short_animation_name(animation_key).to_lower()
		if clip_name in ["rest", "reset"]:
			continue
		var clip := animation_player.get_animation(animation_key)
		if clip == null or clip.get_track_count() == 0 or clip.length <= 0.0:
			_fail("The %s GLB contains an empty or invalid native clip: %s" % [label, str(animation_key)])
			return false
		actual_names.append(clip_name)

	if actual_names.size() != EXPECTED_ANIMATION_COUNT:
		_fail("Expected 20 embedded animations for %s, found %d: %s" % [label, actual_names.size(), str(actual_names)])
		return false

	# The factory selects an idle-like clip when available, otherwise its first
	# valid imported clip. Verify that the factory's actual selection is playing.
	var selected_animation := animation_player.current_animation
	if not animation_player.is_playing() or selected_animation.is_empty():
		_fail("The %s GLB's selected native preview animation did not start." % label)
		return false
	if not animation_player.has_animation(selected_animation):
		_fail("The %s factory preview selected a clip absent from its imported GLB." % label)
		return false
	var selected_clip := animation_player.get_animation(selected_animation)
	if selected_clip == null or selected_clip.get_track_count() == 0:
		_fail("The %s factory preview selected an unusable native animation." % label)
		return false
	return true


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
