extends SceneTree

const LIBRARY_SCRIPT = preload("res://scripts/characters/digital_world_human_animation_library.gd")
const MODEL_PATHS := [
	"res://assets/characters/realistic/maleasset_rigged-v1.glb",
	"res://assets/characters/realistic/Femaleasset_rigged-v1.glb"
]
const EXPECTED_ANIMATIONS := [
	"standing", "walking", "running", "jumping", "turning",
	"falling", "talking", "laughing", "complaining_shouting",
	"sitting", "getting_up"
]

func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var reference_bone_names: Array[String] = []
	for model_path in MODEL_PATHS:
		var packed_character := load(model_path) as PackedScene
		if packed_character == null:
			_fail("Could not load model scene: " + model_path)
			return

		var character := packed_character.instantiate()
		root.add_child(character)
		await process_frame

		var animation_player := _find_animation_player(character)
		var skeleton := _find_skeleton(character)
		if animation_player == null or skeleton == null:
			_fail("The model is missing an AnimationPlayer or Skeleton3D: " + model_path)
			character.queue_free()
			return

		var bone_names: Array[String] = []
		for bone_index in range(skeleton.get_bone_count()):
			bone_names.append(skeleton.get_bone_name(bone_index))
		if reference_bone_names.is_empty():
			reference_bone_names = bone_names
		elif reference_bone_names != bone_names:
			_fail("Male and female skeleton bone order/names do not match.")
			character.queue_free()
			return

		var installation: Dictionary = LIBRARY_SCRIPT.install(animation_player, skeleton)
		if not bool(installation.get("ok", false)):
			_fail("Library installation failed for %s: %s" % [model_path, str(installation)])
			character.queue_free()
			return

		var library := animation_player.get_animation_library(&"digital_world")
		if library == null:
			_fail("Digital World animation library was not registered for " + model_path)
			character.queue_free()
			return
		for animation_name in EXPECTED_ANIMATIONS:
			if not library.has_animation(StringName(animation_name)):
				_fail("Missing animation '%s' for %s" % [animation_name, model_path])
				character.queue_free()
				return
			var clip := library.get_animation(StringName(animation_name))
			if clip == null or clip.get_track_count() < 1:
				_fail("Animation '%s' has no usable tracks for %s" % [animation_name, model_path])
				character.queue_free()
				return

		var chest_index := skeleton.find_bone("chest")
		if chest_index < 0:
			_fail("The chest bone is missing for " + model_path)
			character.queue_free()
			return
		var chest_before := skeleton.get_bone_pose_rotation(chest_index)
		animation_player.play("digital_world/talking")
		await process_frame
		animation_player.advance(0.25)
		if not animation_player.is_playing():
			_fail("A custom animation did not start for " + model_path)
			character.queue_free()
			return
		var chest_after := skeleton.get_bone_pose_rotation(chest_index)
		if chest_before.angle_to(chest_after) <= 0.0001:
			_fail("Talking clip did not change the chest bone pose for " + model_path)
			character.queue_free()
			return
		animation_player.stop()
		character.queue_free()
		await process_frame

	print("HUMAN_ANIMATION_LIBRARY_SMOKE_TEST: PASS")
	quit(0)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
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


func _fail(message: String) -> void:
	push_error("[HumanAnimationLibrarySmoke] " + message)
	print("HUMAN_ANIMATION_LIBRARY_SMOKE_TEST: FAIL")
	quit(1)
