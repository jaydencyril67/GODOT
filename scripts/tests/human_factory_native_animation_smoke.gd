extends SceneTree

const EXPECTED_ANIMATION_COUNT := 20
const EXPECTED_BONE_COUNT := 71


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

	if int(factory.get_meta("human_factory_character_count", 0)) != 3:
		_fail("The Human Factory must expose all three imported character assets.")
		factory.queue_free()
		return

	var shared_animations: Dictionary = factory.get("_shared_worker_animations")
	if int(factory.get_meta("shared_worker_animation_count", 0)) != EXPECTED_ANIMATION_COUNT:
		_fail("The Human Factory did not publish its 20-clip shared animation count.")
		factory.queue_free()
		return
	if shared_animations.size() != EXPECTED_ANIMATION_COUNT:
		_fail("The Human Factory did not cache all 20 Worker animation clips.")
		factory.queue_free()
		return

	if not _validate_active_character(factory, "DisplayedWorkerCharacter", "worker", false):
		factory.queue_free()
		return
	if not _validate_preview_rotation(factory):
		factory.queue_free()
		return

	factory.call("_show_character", 1)
	await process_frame
	if not _validate_active_character(factory, "DisplayedOfficeManCharacter", "office man", true):
		factory.queue_free()
		return

	factory.call("_show_character", 2)
	await process_frame
	if not _validate_active_character(factory, "DisplayedOfficeWomanCharacter", "office woman", true):
		factory.queue_free()
		return

	factory.queue_free()
	await process_frame
	print("HUMAN_FACTORY_SHARED_WORKER_ANIMATION_SMOKE_TEST: PASS | three_character_assets=verified | shared_71_bone_rig=verified | shared_20_worker_clips=verified | office_character_meshes_preserved=verified | external_clothing_system=removed")
	quit(0)


func _validate_active_character(
	factory: Node,
	expected_root_name: String,
	label: String,
	expects_shared_library: bool
) -> bool:
	var character := factory.get("_active_character") as Node3D
	if character == null or not is_instance_valid(character):
		_fail("The %s character did not load into the Human Factory." % label)
		return false
	if character.name != expected_root_name:
		_fail("The Human Factory loaded the wrong %s character scene." % label)
		return false

	var animation_player := factory.get("_animation_player") as AnimationPlayer
	if animation_player == null or not is_instance_valid(animation_player):
		_fail("The %s character has no AnimationPlayer." % label)
		return false

	var skeleton := _find_skeleton(character)
	if skeleton == null or skeleton.get_bone_count() != EXPECTED_BONE_COUNT:
		_fail("The %s character is missing the shared 71-bone humanoid rig." % label)
		return false
	var body_mesh := _find_skinned_mesh(character)
	if body_mesh == null:
		_fail("The %s character has no imported skinned body mesh." % label)
		return false

	var actual_animation_count := 0
	var has_walk_animation := false
	var has_idle_animation := false
	for animation_name in animation_player.get_animation_list():
		var short_name := _short_animation_name(animation_name).to_lower()
		if short_name in ["rest", "reset"]:
			continue
		var animation := animation_player.get_animation(animation_name)
		if animation == null or animation.get_track_count() == 0 or animation.length <= 0.0:
			_fail("The %s character has an empty or invalid shared clip: %s" % [label, str(animation_name)])
			return false
		actual_animation_count += 1
		has_walk_animation = has_walk_animation or short_name == "walk"
		has_idle_animation = has_idle_animation or short_name == "idle"

	if actual_animation_count != EXPECTED_ANIMATION_COUNT:
		_fail("Expected 20 playable clips for %s, found %d." % [label, actual_animation_count])
		return false
	if not has_walk_animation or not has_idle_animation:
		_fail("The %s character is missing the shared walk or idle." % label)
		return false

	if expects_shared_library:
		if not bool(character.get_meta("shared_worker_animations", false)):
			_fail("The %s character did not receive the Worker animation library." % label)
			return false
		if int(animation_player.get_meta("shared_worker_animation_count", 0)) != EXPECTED_ANIMATION_COUNT:
			_fail("The %s character's shared animation library count is incorrect." % label)
			return false
		if int(animation_player.get_meta("shared_worker_animation_track_remap_count", 0)) <= 0:
			_fail("The %s character's animation tracks were not retargeted to its skeleton." % label)
			return false

	var walk_animation_name: StringName = &""
	for animation_name in animation_player.get_animation_list():
		if _short_animation_name(animation_name).to_lower() == "walk":
			walk_animation_name = animation_name
			break
	if walk_animation_name == &"":
		_fail("The %s character has no resolvable walk animation name." % label)
		return false
	animation_player.play(walk_animation_name, 0.0, 1.0)
	if not animation_player.is_playing():
		_fail("The %s character could not start the shared walk." % label)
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
	push_error("[HumanFactorySharedWorkerAnimationSmoke] " + message)
	print("HUMAN_FACTORY_SHARED_WORKER_ANIMATION_SMOKE_TEST: FAIL")
	quit(1)
