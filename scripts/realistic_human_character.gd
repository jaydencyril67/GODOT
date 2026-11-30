extends Node3D
## Shared Grab3D CC0 construction-worker asset loader.
## The full rigged character is downloaded once per device and cached locally.
## Each worker gets an independent skeleton/animation player while mesh resources
## and textures are shared to avoid duplicating the 13 MB source asset ten times.

signal status_changed(message: String)
signal load_completed
signal load_failed(message: String)

const MODEL_URL := "https://grab3d.com/dl/construction-worker-rigged/construction-worker-rigged.glb"
const CACHE_DIRECTORY := "user://character_asset_cache"
const MODEL_CACHE_PATH := CACHE_DIRECTORY + "/grab3d_construction_worker_rigged.glb"
const MODEL_DOWNLOAD_TEMP_PATH := CACHE_DIRECTORY + "/grab3d_construction_worker_rigged.download"
const MIN_MODEL_BYTES := 5_000_000
const MAX_DOWNLOAD_ATTEMPTS := 2
const LOD_MIN_VERTEX_COUNT := 30_000

@export var start_on_ready := true

var _request: HTTPRequest
var _base_worker_scene: Node3D
var _loaded := false
var _quantization_extension: GLTFDocumentExtension
var _runtime_lod_surface_count := 0
var _download_attempts := 0


func _ready() -> void:
	add_to_group("grab3d_worker_asset_loader")
	if start_on_ready:
		begin_loading()


func begin_loading() -> void:
	if _loaded or is_instance_valid(_request):
		return

	var directory_error := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(CACHE_DIRECTORY)
	)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		load_failed.emit("Could not create the local worker asset cache.")
		return

	_download_attempts = 0
	if _cached_model_is_valid():
		status_changed.emit("LOADING THE VERIFIED CACHED GRAB3D WORKER")
		_assemble_worker_scene()
		return

	_remove_cached_file(MODEL_CACHE_PATH)
	_remove_cached_file(MODEL_DOWNLOAD_TEMP_PATH)
	_start_worker_download()


func _start_worker_download() -> void:
	if is_instance_valid(_request):
		return
	_download_attempts += 1
	_remove_cached_file(MODEL_DOWNLOAD_TEMP_PATH)
	status_changed.emit(
		"DOWNLOADING GRAB3D WORKER · ATTEMPT %d/%d" % [
			_download_attempts, MAX_DOWNLOAD_ATTEMPTS
		]
	)
	_request = HTTPRequest.new()
	_request.name = "Grab3DWorkerDownload"
	_request.timeout = 90.0
	_request.use_threads = true
	_request.max_redirects = 8
	# Download to a temporary file. The permanent cache is only replaced after
	# the complete GLB header and every chunk have passed structural validation.
	_request.download_file = ProjectSettings.globalize_path(MODEL_DOWNLOAD_TEMP_PATH)
	_request.request_completed.connect(_on_model_download_completed)
	add_child(_request)

	var request_error := _request.request(MODEL_URL)
	if request_error != OK:
		_request.queue_free()
		_request = null
		_retry_or_fail("The Grab3D worker download could not start (%s)." % error_string(request_error))


func _remove_cached_file(path: String) -> void:
	var absolute_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		var remove_error := DirAccess.remove_absolute(absolute_path)
		if remove_error != OK:
			push_warning("[Grab3DWorker] Could not remove incomplete cache file: " + path)


func _cached_model_is_valid() -> bool:
	return _is_valid_glb_file(MODEL_CACHE_PATH, MIN_MODEL_BYTES)


## Checks the complete GLB container rather than trusting the magic bytes and
## a minimum file size. This catches interrupted downloads that were previously
## accepted into the permanent cache and later failed inside Godot's GLTF parser.
func _is_valid_glb_file(path: String, minimum_bytes: int = MIN_MODEL_BYTES) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var actual_size := file.get_length()
	if actual_size < minimum_bytes or actual_size < 20:
		return false

	file.seek(0)
	if file.get_buffer(4).get_string_from_ascii() != "glTF":
		return false
	var version := file.get_32()
	var declared_total_size := file.get_32()
	if version != 2 or declared_total_size != actual_size:
		return false

	var offset := 12
	var chunk_index := 0
	while offset < actual_size:
		if actual_size - offset < 8:
			return false
		file.seek(offset)
		var chunk_length := int(file.get_32())
		var chunk_type := file.get_buffer(4)
		offset += 8
		if chunk_length <= 0 or chunk_length % 4 != 0:
			return false
		if chunk_length > actual_size - offset:
			return false

		if chunk_index == 0:
			if chunk_type != PackedByteArray([0x4A, 0x53, 0x4F, 0x4E]):
				return false
			var json_bytes := file.get_buffer(chunk_length)
			var json_value: Variant = JSON.parse_string(json_bytes.get_string_from_utf8().strip_edges())
			if not json_value is Dictionary:
				return false
		elif chunk_index == 1:
			if chunk_type != PackedByteArray([0x42, 0x49, 0x4E, 0x00]):
				return false
			file.seek(offset + chunk_length)
		else:
			file.seek(offset + chunk_length)

		offset += chunk_length
		chunk_index += 1

	return chunk_index >= 2 and offset == actual_size


func _on_model_download_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	_body: PackedByteArray
) -> void:
	if is_instance_valid(_request):
		_request.queue_free()
	_request = null

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_remove_cached_file(MODEL_DOWNLOAD_TEMP_PATH)
		_retry_or_fail(
			"Grab3D returned HTTP %d (request result %d)." % [response_code, result]
		)
		return

	if not _is_valid_glb_file(MODEL_DOWNLOAD_TEMP_PATH, MIN_MODEL_BYTES):
		var received_size := 0
		var temp_file := FileAccess.open(MODEL_DOWNLOAD_TEMP_PATH, FileAccess.READ)
		if temp_file != null:
			received_size = temp_file.get_length()
			temp_file.close()
		_remove_cached_file(MODEL_DOWNLOAD_TEMP_PATH)
		_retry_or_fail(
			"Grab3D sent an incomplete or malformed GLB (%d bytes received)." % received_size
		)
		return

	_remove_cached_file(MODEL_CACHE_PATH)
	var rename_error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(MODEL_DOWNLOAD_TEMP_PATH),
		ProjectSettings.globalize_path(MODEL_CACHE_PATH)
	)
	if rename_error != OK:
		_remove_cached_file(MODEL_DOWNLOAD_TEMP_PATH)
		_retry_or_fail("The verified worker file could not be moved into the local cache.")
		return

	status_changed.emit("IMPORTING THE VERIFIED RIGGED WORKER")
	_assemble_worker_scene()


func _retry_or_fail(reason: String) -> void:
	if _download_attempts < MAX_DOWNLOAD_ATTEMPTS:
		status_changed.emit("INCOMPLETE WORKER DOWNLOAD · RETRYING")
		call_deferred("_start_worker_download")
		return
	load_failed.emit(
		"Grab3D worker download failed after %d attempts: %s" % [
			_download_attempts, reason
		]
	)


func _assemble_worker_scene() -> void:
	if _loaded:
		return
	if not _cached_model_is_valid():
		_remove_cached_file(MODEL_CACHE_PATH)
		_retry_or_fail("The cached worker GLB failed its structural integrity check.")
		return
	var worker_scene := _load_gltf_scene(MODEL_CACHE_PATH)
	if worker_scene == null:
		_remove_cached_file(MODEL_CACHE_PATH)
		_retry_or_fail("Godot rejected the structurally verified Grab3D GLB during import.")
		return

	var skeleton := _find_first_skeleton(worker_scene)
	if skeleton == null or skeleton.get_bone_count() < 20:
		worker_scene.queue_free()
		load_failed.emit("The Grab3D file did not contain a usable humanoid skeleton.")
		return
	var render_mesh_count := _count_renderable_meshes(worker_scene)
	if render_mesh_count == 0:
		worker_scene.queue_free()
		load_failed.emit("The Grab3D file loaded, but it contains no renderable worker meshes.")
		return

	_base_worker_scene = worker_scene
	_base_worker_scene.name = "Grab3D_Rigged_Construction_Worker"
	_base_worker_scene.visible = false
	_runtime_lod_surface_count = _generate_runtime_lods(_base_worker_scene)
	_apply_mobile_render_budget(_base_worker_scene)
	_loaded = true

	var file := FileAccess.open(MODEL_CACHE_PATH, FileAccess.READ)
	var file_size := file.get_length() if file != null else 0
	set_meta("asset_source", MODEL_URL)
	set_meta("asset_license", "CC0-1.0")
	set_meta("asset_cached_locally", true)
	set_meta("asset_file_bytes", file_size)
	set_meta("runtime_lod_surface_count", _runtime_lod_surface_count)
	set_meta("render_mesh_count", render_mesh_count)
	set_meta("integrated_hardhat", true)
	set_meta("worker_asset_loaded", true)

	status_changed.emit("GRAB3D WORKER READY · RIG AND BUILT-IN HARD HAT")
	load_completed.emit()


## Returns a new worker root with its own Skeleton3D and AnimationPlayer.
## Mesh resources are explicitly shared between copies; only per-worker
## material overrides and skeletal state are independent.
func create_variant(profile: Dictionary) -> Node3D:
	if not _loaded or not is_instance_valid(_base_worker_scene):
		return null

	var variant := _base_worker_scene.duplicate() as Node3D
	if variant == null:
		return null
	variant.name = str(profile.get("node_name", "Grab3D_Worker"))
	variant.visible = true
	_share_mesh_resources(_base_worker_scene, variant)
	_set_worker_renderables_visible(variant)
	var tinted_surfaces := _apply_skin_tint(variant, Color(str(profile.get("skin_tint", "#8A5B40"))))
	_apply_mobile_render_budget(variant)

	variant.set_meta("worker_asset_name", "Grab3D Construction Worker")
	variant.set_meta("worker_asset_license", "CC0-1.0")
	variant.set_meta("integrated_head_protection", true)
	variant.set_meta("complete_construction_uniform", true)
	variant.set_meta("worker_skin_tint_requested", str(profile.get("skin_tint", "")))
	variant.set_meta("worker_skin_tint_applied_surface_count", tinted_surfaces)
	variant.set_meta("worker_runtime_lods", _runtime_lod_surface_count)
	variant.set_meta("worker_render_mesh_count", _count_renderable_meshes(variant))
	return variant


func _count_renderable_meshes(root_node: Node) -> int:
	var count := 0
	if root_node is MeshInstance3D and (root_node as MeshInstance3D).mesh != null:
		count += 1
	for child in root_node.get_children():
		count += _count_renderable_meshes(child)
	return count


func _set_worker_renderables_visible(root_node: Node) -> void:
	if root_node is GeometryInstance3D:
		var geometry := root_node as GeometryInstance3D
		geometry.visible = true
		geometry.layers = 1
	for child in root_node.get_children():
		_set_worker_renderables_visible(child)


func is_loaded() -> bool:
	return _loaded


func _generate_runtime_lods(root_node: Node) -> int:
	var generated_surface_count := 0
	for child in root_node.get_children():
		generated_surface_count += _generate_runtime_lods(child)

	if not root_node is MeshInstance3D:
		return generated_surface_count

	var mesh_instance := root_node as MeshInstance3D
	if not mesh_instance.mesh is ArrayMesh:
		return generated_surface_count

	var source_mesh := mesh_instance.mesh as ArrayMesh
	var vertex_count := 0
	for surface_index in range(source_mesh.get_surface_count()):
		var arrays := source_mesh.surface_get_arrays(surface_index)
		if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			vertex_count += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if vertex_count < LOD_MIN_VERTEX_COUNT:
		return generated_surface_count

	# Runtime GLTFDocument imports do not pass through Godot's editor scene
	# importer, so create the same distance LOD data explicitly for dense meshes.
	# The original full-detail surface remains the near-camera representation.
	var importer_mesh := ImporterMesh.from_mesh(source_mesh)
	if importer_mesh == null:
		return generated_surface_count
	importer_mesh.generate_lods(25.0, 60.0, [])
	var optimized_mesh := importer_mesh.get_mesh()
	if optimized_mesh != null:
		mesh_instance.mesh = optimized_mesh
		generated_surface_count += source_mesh.get_surface_count()
	return generated_surface_count


func _apply_skin_tint(root_node: Node, tint: Color) -> int:
	var tinted_surface_count := 0
	for child in root_node.get_children():
		tinted_surface_count += _apply_skin_tint(child, tint)

	if not root_node is MeshInstance3D:
		return tinted_surface_count

	var mesh_instance := root_node as MeshInstance3D
	if mesh_instance.mesh == null:
		return tinted_surface_count
	var mesh_label := mesh_instance.name.to_lower()
	for surface_index in range(mesh_instance.mesh.get_surface_count()):
		var source_material := mesh_instance.get_active_material(surface_index)
		if not source_material is BaseMaterial3D:
			continue
		var material_label := (source_material as Resource).resource_name.to_lower()
		var combined_label := mesh_label + " " + material_label
		if not _is_skin_surface(combined_label):
			continue
		var skin_material := (source_material as BaseMaterial3D).duplicate() as BaseMaterial3D
		skin_material.albedo_color = tint
		skin_material.metallic = 0.0
		skin_material.roughness = maxf(skin_material.roughness, 0.68)
		mesh_instance.set_surface_override_material(surface_index, skin_material)
		tinted_surface_count += 1
	if tinted_surface_count > 0:
		mesh_instance.set_meta("skin_tint_surface_count", tinted_surface_count)
	return tinted_surface_count


func _is_skin_surface(label: String) -> bool:
	for excluded in ["helmet", "hardhat", "vest", "shirt", "trouser", "pants", "boot", "shoe", "hair", "beard", "eye", "brow", "tool"]:
		if label.contains(excluded):
			return false
	for included in ["skin", "flesh", "body", "face", "head", "arm", "hand", "leg"]:
		if label.contains(included):
			return true
	return false


func _share_mesh_resources(source: Node, duplicate_node: Node) -> void:
	if source is MeshInstance3D and duplicate_node is MeshInstance3D:
		(duplicate_node as MeshInstance3D).mesh = (source as MeshInstance3D).mesh

	var source_children := source.get_children()
	var duplicate_children := duplicate_node.get_children()
	for child_index in range(mini(source_children.size(), duplicate_children.size())):
		_share_mesh_resources(source_children[child_index], duplicate_children[child_index])


func _apply_mobile_render_budget(root_node: Node) -> void:
	if root_node is GeometryInstance3D:
		var geometry := root_node as GeometryInstance3D
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for child in root_node.get_children():
		_apply_mobile_render_budget(child)


func _find_first_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_first_skeleton(child)
		if found != null:
			return found
	return null


func _register_quantization_support() -> void:
	if is_instance_valid(_quantization_extension):
		return
	var extension_script := load("res://scripts/gltf_mesh_quantization_extension.gd")
	if extension_script != null:
		_quantization_extension = extension_script.new()
		GLTFDocument.register_gltf_document_extension(_quantization_extension, true)


func _load_gltf_scene(path: String) -> Node3D:
	_register_quantization_support()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var parse_error := document.append_from_file(path, state)
	if parse_error != OK:
		push_error(
			"[Grab3DWorker] Could not parse %s: %s" % [path, error_string(parse_error)]
		)
		return null

	var generated_scene := document.generate_scene(state)
	if generated_scene == null or not generated_scene is Node3D:
		push_error("[Grab3DWorker] GLTFDocument returned an invalid worker scene.")
		if is_instance_valid(generated_scene):
			generated_scene.free()
		return null
	return generated_scene as Node3D
