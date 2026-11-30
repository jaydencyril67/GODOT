extends Node3D
## Loads a reusable CC0 MakeHuman-derived character package.
## The large textured body and hair are cached on device after first use; the
## shorts GLB is bundled locally. The generator code is not part of this game.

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


func _ready() -> void:
	add_to_group("human_factory_realistic_character")
	if start_on_ready:
		begin_loading()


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

	if _pending_assets.is_empty():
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
		request.queue_free()
		_pending_assets.erase(asset_key)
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
	return
	_pending_assets.erase(asset_key)
	_finish_download_phase()


func _finish_download_phase() -> void:
	if not _pending_assets.is_empty() or not _requests.is_empty():
		return
	if _download_errors.has("body"):
		load_failed.emit(str(_download_errors["body"]) + " Check the internet connection and reopen Human Factory.")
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

	var shorts_scene := _load_gltf_scene(SHORTS_PATH)
	if shorts_scene == null:
		body_scene.queue_free()
		load_failed.emit("The bundled shorts asset could not be imported.")
		return
	shorts_scene.name = "CC0_Rigged_Shorts"
	add_child(shorts_scene)

	if _cached_file_is_valid(HAIR_CACHE_PATH, MIN_HAIR_BYTES):
		var hair_scene := _load_gltf_scene(HAIR_CACHE_PATH)
		if hair_scene != null:
			hair_scene.name = "Short_Hair"
			add_child(hair_scene)

	_loaded = true
	add_to_group("human_factory_character_loaded")
	if _download_errors.has("hair"):
		status_changed.emit("BODY AND SHORTS READY · HAIR DOWNLOAD FAILED")
	else:
		status_changed.emit("REALISTIC HUMAN READY · PBR SKIN · RIGGED BODY · SHORTS")
	load_completed.emit()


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
