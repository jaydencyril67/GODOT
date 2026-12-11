extends SceneTree

const EXPECTED_ANIMATIONS := [
	"consume",
	"crouch_idle_loop",
	"death01",
	"driving_loop",
	"farm_harvest",
	"farm_plantseed",
	"fixing_kneeling",
	"idle_loop",
	"idle_talking_loop",
	"interact",
	"jump_land",
	"jump_start",
	"push_loop",
	"sitting_enter",
	"sitting_exit",
	"sitting_idle_loop",
	"sitting_talking_loop",
	"walk_carry_loop",
	"walk_formal_loop",
	"walk_loop",
]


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
	var idle_key: StringName = &""
	for animation_key in animation_player.get_animation_list():
		var clip_name := _short_animation_name(animation_key).to_lower()
		if clip_name in ["rest", "reset"]:
			continue
		var clip := animation_player.get_animation(animation_key)
		if clip == null or clip.get_track_count() == 0 or clip.length <= 0.0:
			_fail("The %s GLB contains an empty or invalid native clip: %s" % [label, str(animation_key)])
			return false
		actual_names.append(clip_name)
		if clip_name == "idle_loop":
			idle_key = animation_key

	if actual_names.size() != EXPECTED_ANIMATIONS.size():
		_fail("Expected 20 embedded animations for %s, found %d: %s" % [label, actual_names.size(), str(actual_names)])
		return false
	for expected_name in EXPECTED_ANIMATIONS:
		if not actual_names.has(expected_name):
			_fail("The %s GLB is missing built-in animation '%s'." % [label, expected_name])
			return false
	if idle_key == &"":
		_fail("The %s GLB has no idle_loop animation for the factory preview." % label)
		return false

	animation_player.play(idle_key, 0.0, 1.0)
	if not animation_player.is_playing():
		_fail("The %s GLB's native idle animation did not start." % label)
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
