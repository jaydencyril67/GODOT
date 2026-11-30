extends Node3D
## Reusable CC0 rigged human assembly for the Human Factory.
## The body and hair are cached on the device after first download. Shorts are
## bundled locally. Body animation is used as the master pose for fitted parts.

signal status_changed(message: String)
signal load_completed
signal load_failed(message: String)

const BODY_URL := "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/base_body_anim.glb"
const HAIR_URL := "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/hair_short04.glb"
const SHORTS_PATH := "res://assets/characters/realistic/shorts.glb"
const CACHE_DIRECTORY := "user://human_factory_cache"
const BODY_CACHE_PATH := CACHE_DIRECTORY + "/base_body_anim.glb"
const HAIR_CACHE_PATH := CACHE_DIRECTORY + "/hair_short04.glb"
const MIN_BODY_BYTES := 7_000_000
const MIN_HAIR_BYTES := 900_000

@export var start_on_ready := true

var _requests: Dictionary = {}
var _pending_assets: Dictionary = {}
var _download_errors: Dictionary = {}
var _loaded := false
var _quantization_extension: GLTFDocumentExtension
var _body_skeleton: Skeleton3D
var _body_animation_player: AnimationPlayer
var _linked_skeletons: Array[Skeleton3D] = []
var _bone_links: Array[Dictionary] = []


func _ready() -> void:
	set_process_priority(100)
	add_to_group("human_factory_realistic_character")
	if start_on_ready:
		begin_loading()


func _process(_delta: float) -> void:
	_sync_linked_skeletons()


func begin_loading() -> void:
	if _loaded or not _requests.is_empty() or not _pending_assets.is_empty():
		return
	_download_errors.clear()
	var absolute_cache := ProjectSettings.globalize_path(CACHE_DIRECTORY)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_cache)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		load_failed.emit("Could not create the local character asset cache.")
		return

	status_changed.emit("PREPARING REALISTIC CHARACTER ASSETS")
	_pending_assets = {
		"body": {"url": BODY_URL, "path": BODY_CACHE_PATH, "minimum": MIN_BODY_BYTES},
		"hair": {"url": HAIR_URL, "path": HAIR_CACHE_PATH, "minimum": MIN_HAIR_BYTES}
	}
	for asset_key in _pending_assets.keys():
		var asset: Dictionary = _pending_assets[asset_key]
		var path := str(asset["path"])
		if _cached_file_is_valid(path, int(asset["minimum"])):
			_pending_assets.erase(asset_key)
		else:
			_start_asset_download(str(asset_key), str(asset["url"]), path)

	if _pending_assets.is_empty() and _requests.is_empty():
		_assemble_character()


func _cached_file_is_valid(path: String, minimum_bytes: int) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	return file.get_length() >= minimum_bytes


func _start_asset_download(asset_key: String, url: String, cache_path: String) -> void:
	var request := HTTPRequest.new()
	request.name = "Download_%s" % asset_key.capitalize()
	request.timeout = 0.0
	request.use_threads = true
	request.max_redirects = 8
	request.download_file = ProjectSettings.globalize_path(cache_path)
	request.request_completed.connect(_on_download_completed.bind(asset_key, cache_path, request))
	add_child(request)
	_requests[asset_key] = request
	if asset_key == "body":
		status_changed.emit("DOWNLOADING THE HIGH-DETAIL HUMAN BODY")
	else:
		status_changed.emit("DOWNLOADING HAIR AND HEAD DETAILS")
	var request_error := request.request(url)
	if request_error != OK:
		_download_errors[asset_key] = "The %s asset request could not start." % asset_key
		_requests.erase(asset_key)
		_pending_assets.erase(asset_key)
		request.queue_free()
		_finish_download_phase()


func _on_download_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	_body: PackedByteArray,
	asset_key: String,
	cache_path: String,
	request: HTTPRequest
) -> void:
	_requests.erase(asset_key)
	if is_instance_valid(request):
		request.queue_free()
	var minimum_bytes := MIN_BODY_BYTES if asset_key == "body" else MIN_HAIR_BYTES
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not _cached_file_is_valid(cache_path, minimum_bytes):
		_download_errors[asset_key] = "The %s asset download failed (HTTP %d)." % [asset_key, response_code]
	_pending_assets.erase(asset_key)
	_finish_download_phase()


func _finish_download_phase() -> void:
	if not _pending_assets.is_empty() or not _requests.is_empty():
		return
	if _download_errors.has("body"):
		load_failed.emit(str(_download_errors["body"]) + " Check the internet connection and retry.")
		return
	_assemble_character()


func _assemble_character() -> void:
	if _loaded:
		return
	status_changed.emit("BUILDING THE RIGGED CHARACTER")
	var body_scene := _load_gltf_scene(BODY_CACHE_PATH)
	if body_scene == null:
		load_failed.emit("The downloaded base-human model could not be imported by Godot.")
		return
	body_scene.name = "Realistic_Body_53_Bone_Rig"
	add_child(body_scene)
	_soften_character_materials(body_scene)
	_body_skeleton = _find_first_skeleton(body_scene)
	_body_animation_player = _find_first_animation_player(body_scene)
	if _body_skeleton == null:
		body_scene.queue_free()
		load_failed.emit("The realistic body asset did not contain its expected humanoid skeleton.")
		return
	_play_default_idle()

	var shorts_scene := _load_gltf_scene(SHORTS_PATH)
	if shorts_scene == null:
		body_scene.queue_free()
		_body_skeleton = null
		load_failed.emit("The bundled shorts asset could not be imported.")
		return
	shorts_scene.name = "CC0_Rigged_Shorts"
	add_child(shorts_scene)
	_soften_character_materials(shorts_scene)
	_register_linked_skeleton(shorts_scene)

	if _cached_file_is_valid(HAIR_CACHE_PATH, MIN_HAIR_BYTES):
		var hair_scene := _load_gltf_scene(HAIR_CACHE_PATH)
		if hair_scene != null:
			hair_scene.name = "Short_Hair"
			add_child(hair_scene)
			_soften_character_materials(hair_scene)
			_register_linked_skeleton(hair_scene)

	_loaded = true
	_sync_linked_skeletons()
	add_to_group("human_factory_character_loaded")
	if _download_errors.has("hair"):
		status_changed.emit("BODY AND SHORTS READY · HAIR DOWNLOAD FAILED")
	else:
		status_changed.emit("REALISTIC HUMAN READY · PBR SKIN · 53-BONE RIG · SHORTS")
	load_completed.emit()


func _soften_character_materials(root_node: Node) -> void:
	# Keep the original skin/clothing textures and colours, but remove the
	# overly glossy, plastic-like response across all imported character parts.
	for child in root_node.get_children():
		if child is MeshInstance3D:
			var mesh_instance := child as MeshInstance3D
			var mesh := mesh_instance.mesh
			if mesh != null:
				for surface_index in range(mesh.get_surface_count()):
					var source_material := mesh_instance.get_active_material(surface_index)
					if source_material is StandardMaterial3D:
						var softened := (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
						softened.roughness = maxf(softened.roughness, 0.76)
						softened.metallic = 0.0
						softened.specular = minf(softened.specular, 0.28)
						softened.clearcoat = 0.0
						mesh_instance.set_surface_override_material(surface_index, softened)
					elif source_material is ORMMaterial3D:
						var softened_orm := (source_material as ORMMaterial3D).duplicate() as ORMMaterial3D
						softened_orm.roughness = maxf(softened_orm.roughness, 0.76)
						softened_orm.metallic = 0.0
						mesh_instance.set_surface_override_material(surface_index, softened_orm)
			if mesh_instance.material_override is StandardMaterial3D:
				var softened_override := (mesh_instance.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				softened_override.roughness = maxf(softened_override.roughness, 0.76)
				softened_override.metallic = 0.0
				softened_override.specular = minf(softened_override.specular, 0.28)
				softened_override.clearcoat = 0.0
				mesh_instance.material_override = softened_override
		_soften_character_materials(child)


func _find_first_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_first_skeleton(child)
		if found != null:
			return found
	return null


func _find_first_animation_player(root_node: Node) -> AnimationPlayer:
	if root_node is AnimationPlayer:
		return root_node as AnimationPlayer
	for child in root_node.get_children():
		var found := _find_first_animation_player(child)
		if found != null:
			return found
	return null


func _register_linked_skeleton(asset_root: Node) -> void:
	if not is_instance_valid(_body_skeleton):
		return
	var asset_skeleton := _find_first_skeleton(asset_root)
	if not is_instance_valid(asset_skeleton) or asset_skeleton == _body_skeleton:
		return
	var links: Dictionary = {}
	for source_bone in range(_body_skeleton.get_bone_count()):
		var bone_name := _body_skeleton.get_bone_name(source_bone)
		var target_bone := asset_skeleton.find_bone(bone_name)
		if target_bone >= 0:
			links[source_bone] = target_bone
	if links.is_empty():
		return
	_linked_skeletons.append(asset_skeleton)
	_bone_links.append(links)


func _sync_linked_skeletons() -> void:
	if not is_instance_valid(_body_skeleton):
		return
	for link_index in range(_linked_skeletons.size()):
		var target_skeleton := _linked_skeletons[link_index]
		if not is_instance_valid(target_skeleton):
			continue
		var links: Dictionary = _bone_links[link_index]
		for source_bone_value in links.keys():
			var source_bone := int(source_bone_value)
			var target_bone := int(links[source_bone_value])
			if source_bone < _body_skeleton.get_bone_count() and target_bone < target_skeleton.get_bone_count():
				target_skeleton.set_bone_pose(target_bone, _body_skeleton.get_bone_pose(source_bone))


func _play_default_idle() -> void:
	if not is_instance_valid(_body_animation_player):
		return
	for animation_name in ["idle", "idle_breathe", "RESET"]:
		if _body_animation_player.has_animation(animation_name):
			_body_animation_player.play(animation_name)
			return


func _register_gltf_quantization_support() -> void:
	if is_instance_valid(_quantization_extension):
		return
	_quantization_extension = preload("res://scripts/gltf_mesh_quantization_extension.gd").new()
	GLTFDocument.register_gltf_document_extension(_quantization_extension, true)


func _load_gltf_scene(path: String) -> Node3D:
	_register_gltf_quantization_support()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var parse_error := document.append_from_file(path, state)
	if parse_error != OK:
		push_error("Human Factory could not parse %s: %s" % [path, error_string(parse_error)])
		return null
	var generated_scene := document.generate_scene(state)
	if generated_scene == null or not generated_scene is Node3D:
		push_error("Human Factory generated an invalid 3D scene from %s." % path)
		if is_instance_valid(generated_scene):
			generated_scene.free()
		return null
	return generated_scene as Node3D
