extends SceneTree

const FACTORY_SCENE := "res://scenes/human_factory.tscn"
const REALISTIC_CHARACTER_SCENE := "res://scenes/realistic_human_character.tscn"
const SHORTS_ASSET := "res://assets/characters/realistic/shorts.glb"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var quantization_support := preload("res://scripts/gltf_mesh_quantization_extension.gd").new()
	GLTFDocument.register_gltf_document_extension(quantization_support, true)
	if not GLTFDocument.get_supported_gltf_extensions().has("KHR_mesh_quantization"):
		_fail("The Human Factory glTF quantization extension was not registered.")
		return

	# Verify the bundled garment is a real skinned GLB, not a procedural proxy.
	var gltf_document := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var parse_result := gltf_document.append_from_file(SHORTS_ASSET, gltf_state)
	if parse_result != OK:
		_fail("The bundled shorts GLB could not be parsed: %s" % error_string(parse_result))
		return
	var shorts_scene := gltf_document.generate_scene(gltf_state)
	if shorts_scene == null:
		_fail("The bundled shorts GLB did not generate a scene.")
		return
	var shorts_meshes := _collect_meshes(shorts_scene)
	var skeletons := _collect_skeletons(shorts_scene)
	if shorts_meshes.is_empty() or skeletons.is_empty():
		_fail("The shorts asset must contain visible skinned geometry and a skeleton.")
		return
	var maximum_bones := 0
	for skeleton in skeletons:
		maximum_bones = maxi(maximum_bones, skeleton.get_bone_count())
	if maximum_bones < 40:
		_fail("The bundled shorts skeleton is incomplete: %d bones found." % maximum_bones)
		return

	var character_packed := load(REALISTIC_CHARACTER_SCENE) as PackedScene
	if character_packed == null:
		_fail("The realistic human assembly scene could not be loaded.")
		return
	var character := character_packed.instantiate() as Node3D
	if character == null:
		_fail("The realistic human assembly scene did not instantiate.")
		return
	character.set("start_on_ready", false)
	root.add_child(character)
	await process_frame
	if not character.is_in_group("human_factory_realistic_character"):
		_fail("The realistic human loader did not register its character assembly.")
		return
	character.queue_free()
	await process_frame
	character = null

	var factory_packed := load(FACTORY_SCENE) as PackedScene
	if factory_packed == null:
		_fail("The Human Factory scene could not be loaded.")
		return
	var factory := factory_packed.instantiate() as Node3D
	if factory == null:
		_fail("The Human Factory did not instantiate.")
		return
	factory.set("skip_character_download", true)
	root.add_child(factory)
	await process_frame

	var preview := factory.get_node_or_null("Character_Rotation_Pivot/RealisticHumanCharacter")
	if preview == null or not preview.is_in_group("human_factory_realistic_character"):
		_fail("The Human Factory does not contain the realistic character assembly.")
		return
	if not preview.has_method("create_variant") or not preview.has_method("configure_variant"):
		_fail("The realistic character loader is missing shared-asset variation methods.")
		return
	if int(factory.call("get_lineup_profile_count")) != 6:
		_fail("The Human Factory must define six distinct human appearance profiles.")
		return
	var first_slot: Vector3 = factory.call("get_lineup_slot_position", 0)
	var last_slot: Vector3 = factory.call("get_lineup_slot_position", 5)
	if first_slot.x >= last_slot.x or not is_equal_approx(first_slot.y, last_slot.y):
		_fail("The six-person studio lineup positions are not ordered on one level.")
		return
	if factory.find_child("Studio_Backdrop", true, false) == null:
		_fail("The neutral studio backdrop is missing.")

	var pivot := factory.get_node_or_null("Character_Rotation_Pivot") as Node3D
	var camera := factory.get_node_or_null("HumanFactory_Camera") as Camera3D
	if pivot == null or camera == null:
		_fail("The Human Factory is missing its preview pivot or camera.")
		return

	var initial_rotation := pivot.rotation.y
	factory.call("rotate_preview", 0.4)
	if is_equal_approx(initial_rotation, pivot.rotation.y):
		_fail("Manual preview rotation did not change the character orientation.")
		return

	var target := Vector3(0.0, 0.95, 0.0)
	var initial_zoom := camera.position.distance_to(target)
	factory.call("set_zoom_distance", 3.8)
	var changed_zoom := camera.position.distance_to(target)
	if changed_zoom >= initial_zoom:
		_fail("Manual preview zoom did not bring the camera closer.")
		return

	for control_name in ["RotateLeftButton", "RotateRightButton", "ZoomOutButton", "ZoomInButton", "ResetViewButton", "AutoRotateButton"]:
		if factory.find_child(control_name, true, false) == null:
			_fail("The Human Factory is missing the %s view control." % control_name)
			return

	print("HUMAN_FACTORY_CHARACTER_SMOKE_TEST: PASS | shorts_meshes=%d | rig_bones=%d | orbit=verified | zoom=verified" % [shorts_meshes.size(), maximum_bones])
	factory.queue_free()
	shorts_scene.free()
	await process_frame
	await process_frame
	factory = null
	preview = null
	pivot = null
	camera = null
	shorts_scene = null
	gltf_state = null
	gltf_document = null
	character_packed = null
	factory_packed = null
	quit(0)


func _collect_meshes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		found.append(node as MeshInstance3D)
	for child in node.get_children():
		found.append_array(_collect_meshes(child))
	return found


func _collect_skeletons(node: Node) -> Array[Skeleton3D]:
	var found: Array[Skeleton3D] = []
	if node is Skeleton3D:
		found.append(node as Skeleton3D)
	for child in node.get_children():
		found.append_array(_collect_skeletons(child))
	return found


func _fail(message: String) -> void:
	push_error("HUMAN_FACTORY_CHARACTER_SMOKE_TEST: FAIL | " + message)
	quit(1)
