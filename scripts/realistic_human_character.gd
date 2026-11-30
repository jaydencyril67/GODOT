extends Node3D
## Reusable CC0 rigged human assembly shared by campus workers and future NPCs.
## Body, hair and construction workwear are cached after download; shorts are bundled locally.
## Each variant shares the imported mesh resources but owns an independent rig.

signal status_changed(message: String)
signal load_completed
signal load_failed(message: String)

const BODY_URL := "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/base_body_anim.glb"
const HAIR_URL := "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/hair_short04.glb"
const SHORTS_PATH := "res://assets/characters/realistic/shorts.glb"
const CACHE_DIRECTORY := "user://character_asset_cache"
const BODY_CACHE_PATH := CACHE_DIRECTORY + "/base_body_anim.glb"
const HAIR_CACHE_PATH := CACHE_DIRECTORY + "/hair_short04.glb"
const WORKWEAR_ASSET_CONFIG := {
	"top": {
		"url": "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/clothing_hoodie.glb",
		"path": CACHE_DIRECTORY + "/clothing_hoodie.glb",
		"minimum": 600000,
		"node_name": "Workwear_Top"
	},
	"bottom": {
		"url": "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/clothing_jeans.glb",
		"path": CACHE_DIRECTORY + "/clothing_jeans.glb",
		"minimum": 380000,
		"node_name": "Workwear_Bottom"
	},
	"boots": {
		"url": "https://raw.githubusercontent.com/kblood/CharacterCreator/852e48f316b90a0937234886630e4fb4cdfd1f78/output/clothing_boots.glb",
		"path": CACHE_DIRECTORY + "/clothing_boots.glb",
		"minimum": 650000,
		"node_name": "Workwear_Boots"
	}
}
const LEGACY_CACHE_DIRECTORY := "user://human_factory_cache"
const LEGACY_BODY_CACHE_PATH := LEGACY_CACHE_DIRECTORY + "/base_body_anim.glb"
const LEGACY_HAIR_CACHE_PATH := LEGACY_CACHE_DIRECTORY + "/hair_short04.glb"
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
var _body_scene_root: Node3D
var _shorts_scene_root: Node3D
var _hair_scene_root: Node3D
var _workwear_asset_roots: Dictionary = {}
var _linked_skeletons: Array[Skeleton3D] = []
var _bone_links: Array[Dictionary] = []
var _profile_name := "BASE"


func _ready() -> void:
	set_process_priority(100)
	add_to_group("realistic_human_character")
	if start_on_ready:
		begin_loading()


func _process(_delta: float) -> void:
	_sync_linked_skeletons()


func begin_loading() -> void:
	if _loaded or not _requests.is_empty() or not _pending_assets.is_empty():
		return
	_download_errors.clear()
	_migrate_legacy_cached_asset(LEGACY_BODY_CACHE_PATH, BODY_CACHE_PATH)
	_migrate_legacy_cached_asset(LEGACY_HAIR_CACHE_PATH, HAIR_CACHE_PATH)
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
	for asset_key in WORKWEAR_ASSET_CONFIG.keys():
		_pending_assets[str(asset_key)] = (WORKWEAR_ASSET_CONFIG[asset_key] as Dictionary).duplicate(true)
	for asset_key in _pending_assets.keys():
		var asset: Dictionary = _pending_assets[asset_key]
		var path := str(asset["path"])
		if _cached_file_is_valid(path, int(asset["minimum"])):
			_pending_assets.erase(asset_key)
		else:
			_start_asset_download(str(asset_key), str(asset["url"]), path)

	if _pending_assets.is_empty() and _requests.is_empty():
		_assemble_character()


func _migrate_legacy_cached_asset(legacy_path: String, current_path: String) -> void:
	if FileAccess.file_exists(current_path) or not FileAccess.file_exists(legacy_path):
		return
	var directory_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIRECTORY))
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		return
	var copy_error := DirAccess.copy_absolute(
		ProjectSettings.globalize_path(legacy_path),
		ProjectSettings.globalize_path(current_path)
	)
	if copy_error != OK:
		push_warning("A previously cached character asset could not be moved into the shared character cache.")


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
	elif asset_key == "hair":
		status_changed.emit("DOWNLOADING HAIR AND HEAD DETAILS")
	else:
		status_changed.emit("DOWNLOADING RIGGED CONSTRUCTION WORKWEAR")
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
	var minimum_bytes := _minimum_asset_bytes(asset_key)
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not _cached_file_is_valid(cache_path, minimum_bytes):
		_download_errors[asset_key] = "The %s asset download failed (HTTP %d)." % [asset_key, response_code]
	_pending_assets.erase(asset_key)
	_finish_download_phase()


func _minimum_asset_bytes(asset_key: String) -> int:
	if asset_key == "body":
		return MIN_BODY_BYTES
	if asset_key == "hair":
		return MIN_HAIR_BYTES
	var config: Dictionary = WORKWEAR_ASSET_CONFIG.get(asset_key, {})
	return int(config.get("minimum", 0))


func _finish_download_phase() -> void:
	if not _pending_assets.is_empty() or not _requests.is_empty():
		return
	if _download_errors.has("body"):
		load_failed.emit(str(_download_errors["body"]) + " Check the internet connection and retry.")
		return
	for required_asset in WORKWEAR_ASSET_CONFIG.keys():
		if _download_errors.has(required_asset):
			load_failed.emit("The rigged construction workwear asset '%s' could not be downloaded. Check the connection and retry." % str(required_asset))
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
	_body_scene_root = body_scene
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
	_shorts_scene_root = shorts_scene
	_soften_character_materials(shorts_scene)
	_register_linked_skeleton(shorts_scene)

	if _cached_file_is_valid(HAIR_CACHE_PATH, MIN_HAIR_BYTES):
		var hair_scene := _load_gltf_scene(HAIR_CACHE_PATH)
		if hair_scene != null:
			hair_scene.name = "Short_Hair"
			add_child(hair_scene)
			_hair_scene_root = hair_scene
			_soften_character_materials(hair_scene)
			_register_linked_skeleton(hair_scene)

	_workwear_asset_roots.clear()
	for asset_key_value in WORKWEAR_ASSET_CONFIG.keys():
		var asset_key := str(asset_key_value)
		var asset_config: Dictionary = WORKWEAR_ASSET_CONFIG[asset_key]
		var workwear_scene := _load_gltf_scene(str(asset_config.get("path", "")))
		if workwear_scene == null:
			load_failed.emit("The rigged workwear mesh '%s' could not be imported." % asset_key)
			return
		workwear_scene.name = str(asset_config.get("node_name", "Workwear_" + asset_key.capitalize()))
		workwear_scene.visible = false
		add_child(workwear_scene)
		_workwear_asset_roots[asset_key] = workwear_scene
		_soften_character_materials(workwear_scene)
		_register_linked_skeleton(workwear_scene)

	_loaded = true
	_sync_linked_skeletons()
	add_to_group("realistic_human_character_loaded")
	if _download_errors.has("hair"):
		status_changed.emit("BODY AND SHORTS READY · HAIR DOWNLOAD FAILED")
	else:
		status_changed.emit("REALISTIC HUMAN READY · PBR SKIN · 53-BONE RIG · SHORTS")
	load_completed.emit()



## Build another person from the already-loaded shared asset set.
## Mesh resources stay shared; each person receives independent skeleton nodes,
## blend-shape weights and material overrides.
func create_variant(profile: Dictionary) -> Node3D:
	if not _loaded or not is_instance_valid(_body_scene_root):
		return null
	var variant := Node3D.new()
	variant.name = str(profile.get("node_name", "HumanVariant"))
	variant.set_script(get_script())
	variant.set("start_on_ready", false)

	var body_copy := _duplicate_character_asset(_body_scene_root)
	var is_construction_worker := bool(profile.get("is_construction_worker", false))
	# Construction workers do not carry the original shorts asset at all.
	var shorts_copy: Node3D = null
	if not is_construction_worker:
		shorts_copy = _duplicate_character_asset(_shorts_scene_root)
	var hair_copy := _duplicate_character_asset(_hair_scene_root)
	var workwear_copies: Dictionary = {}
	for asset_key in _workwear_asset_roots.keys():
		var source_asset := _workwear_asset_roots[asset_key] as Node3D
		var asset_copy := _duplicate_character_asset(source_asset)
		if asset_copy != null:
			workwear_copies[asset_key] = asset_copy
	if body_copy == null or workwear_copies.size() != WORKWEAR_ASSET_CONFIG.size():
		variant.free()
		for asset_copy in workwear_copies.values():
			if is_instance_valid(asset_copy):
				asset_copy.free()
		return null
	variant.call("initialize_variant_assets", body_copy, shorts_copy, hair_copy, profile, workwear_copies)
	return variant


func initialize_variant_assets(
	body_root: Node3D,
	shorts_root: Node3D,
	hair_root: Node3D,
	profile: Dictionary,
	workwear_roots: Dictionary = {}
) -> void:
	_body_scene_root = body_root
	_shorts_scene_root = shorts_root
	_hair_scene_root = hair_root
	_workwear_asset_roots = workwear_roots
	add_child(_body_scene_root)
	if is_instance_valid(_shorts_scene_root):
		add_child(_shorts_scene_root)
	if is_instance_valid(_hair_scene_root):
		add_child(_hair_scene_root)
	for asset_root_value in _workwear_asset_roots.values():
		var asset_root := asset_root_value as Node3D
		if is_instance_valid(asset_root):
			add_child(asset_root)
	_loaded = true
	configure_variant(profile)


## Apply a named appearance preset using the imported model's actual morph targets.
func configure_variant(profile: Dictionary) -> void:
	if not _loaded or not is_instance_valid(_body_scene_root):
		return
	_profile_name = str(profile.get("label", "CUSTOM"))
	_body_skeleton = _find_first_skeleton(_body_scene_root)
	_body_animation_player = _find_first_animation_player(_body_scene_root)
	_linked_skeletons.clear()
	_bone_links.clear()
	if is_instance_valid(_shorts_scene_root):
		_register_linked_skeleton(_shorts_scene_root)
	if is_instance_valid(_hair_scene_root):
		_register_linked_skeleton(_hair_scene_root)
	var is_construction_worker := bool(profile.get("is_construction_worker", false))
	if is_instance_valid(_shorts_scene_root):
		_shorts_scene_root.visible = not is_construction_worker
	for asset_key in _workwear_asset_roots.keys():
		var workwear_root := _workwear_asset_roots[asset_key] as Node3D
		if is_instance_valid(workwear_root):
			workwear_root.visible = is_construction_worker
			_register_linked_skeleton(workwear_root)
	var raw_morph_profile: Dictionary = profile.get("morphs", {})
	var morph_profile := _complete_morph_profile(raw_morph_profile)
	_apply_morph_profile(morph_profile)
	_apply_profile_materials(profile)
	set_meta("has_rigged_construction_workwear", is_construction_worker and _workwear_asset_roots.size() == WORKWEAR_ASSET_CONFIG.size())
	set_meta("construction_shorts_hidden", is_construction_worker and (not is_instance_valid(_shorts_scene_root) or not _shorts_scene_root.visible))
	set_meta("construction_workwear_asset_names", ["Workwear_Top", "Workwear_Bottom", "Workwear_Boots"])
	_sync_linked_skeletons()
	_play_default_idle()


func _complete_morph_profile(source_profile: Dictionary) -> Dictionary:
	var completed := source_profile.duplicate()
	# MakeHuman's combined weight/muscle shapes use corrective targets so the
	# combined silhouette matches the source character system instead of a
	# simple linear sum of two independent extremes.
	var corrective_pairs := [
		["weight_min", "muscle_min"],
		["weight_min", "muscle_max"],
		["weight_max", "muscle_min"],
		["weight_max", "muscle_max"]
	]
	for pair in corrective_pairs:
		var first_name := str(pair[0])
		var second_name := str(pair[1])
		var first_weight := float(completed.get(first_name, 0.0))
		var second_weight := float(completed.get(second_name, 0.0))
		if first_weight > 0.0 and second_weight > 0.0:
			var corrective_name := "corr_%s__%s" % [first_name, second_name]
			completed[corrective_name] = first_weight * second_weight
	return completed


func _duplicate_character_asset(source: Node3D) -> Node3D:
	if not is_instance_valid(source):
		return null
	var duplicate_root := source.duplicate() as Node3D
	if not is_instance_valid(duplicate_root):
		return null
	_share_mesh_resources(source, duplicate_root)
	# The imported mesh geometry is shared, but each character gets its own
	# softened/tinted material instances.
	_soften_character_materials(duplicate_root)
	return duplicate_root


func _share_mesh_resources(source: Node, duplicate_node: Node) -> void:
	if source is MeshInstance3D and duplicate_node is MeshInstance3D:
		(duplicate_node as MeshInstance3D).mesh = (source as MeshInstance3D).mesh
	var source_children := source.get_children()
	var duplicate_children := duplicate_node.get_children()
	for child_index in range(mini(source_children.size(), duplicate_children.size())):
		_share_mesh_resources(source_children[child_index], duplicate_children[child_index])


func _apply_morph_profile(morph_profile: Dictionary) -> void:
	for asset_root in [_body_scene_root, _shorts_scene_root, _hair_scene_root]:
		if is_instance_valid(asset_root):
			_apply_morphs_recursive(asset_root, morph_profile)
	for workwear_root_value in _workwear_asset_roots.values():
		var workwear_root := workwear_root_value as Node3D
		if is_instance_valid(workwear_root):
			_apply_morphs_recursive(workwear_root, morph_profile)


func _apply_morphs_recursive(root_node: Node, morph_profile: Dictionary) -> void:
	if root_node is MeshInstance3D:
		var mesh_instance := root_node as MeshInstance3D
		if mesh_instance.mesh != null:
			for blend_index in range(mesh_instance.mesh.get_blend_shape_count()):
				mesh_instance.set_blend_shape_value(blend_index, 0.0)
				var blend_name := str(mesh_instance.mesh.get_blend_shape_name(blend_index))
				if morph_profile.has(blend_name):
					var blend_weight := clampf(float(morph_profile[blend_name]), 0.0, 1.0)
					mesh_instance.set_blend_shape_value(blend_index, blend_weight)
	for child in root_node.get_children():
		_apply_morphs_recursive(child, morph_profile)


func _apply_profile_materials(profile: Dictionary) -> void:
	var skin_tint := Color(str(profile.get("skin_tint", "#9A6748")))
	var hair_tint := Color(str(profile.get("hair_tint", "#21170F")))
	if is_instance_valid(_body_scene_root):
		_tint_materials_recursive(_body_scene_root, skin_tint, true)
	if is_instance_valid(_hair_scene_root):
		_tint_materials_recursive(_hair_scene_root, hair_tint, false)
	if bool(profile.get("is_construction_worker", false)):
		_tint_rigged_garment(_workwear_asset_roots.get("top") as Node3D, Color(str(profile.get("uniform_color", "#D97825"))))
		_tint_rigged_garment(_workwear_asset_roots.get("bottom") as Node3D, Color(str(profile.get("trouser_color", "#26323B"))))
		_tint_rigged_garment(_workwear_asset_roots.get("boots") as Node3D, Color(str(profile.get("boot_color", "#252B30"))))


func _tint_rigged_garment(garment_root: Node3D, color: Color) -> void:
	if not is_instance_valid(garment_root):
		return
	# The source garments use a neutralised texture and a 2x glTF tint gain.
	# Apply the crew colour to that real skinned surface, not to substitute shapes.
	var linear_tint := color.srgb_to_linear() * 2.0
	_tint_rigged_garment_recursive(garment_root, linear_tint)


func _tint_rigged_garment_recursive(root_node: Node, linear_tint: Color) -> void:
	if root_node is MeshInstance3D:
		var mesh_instance := root_node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var source_material := mesh_instance.get_active_material(surface_index)
				if source_material is BaseMaterial3D:
					var tinted := (source_material as BaseMaterial3D).duplicate() as BaseMaterial3D
					tinted.albedo_color = linear_tint
					tinted.roughness = maxf(tinted.roughness, 0.82)
					tinted.metallic = 0.0
					mesh_instance.set_surface_override_material(surface_index, tinted)
	for child in root_node.get_children():
		_tint_rigged_garment_recursive(child, linear_tint)


func _tint_materials_recursive(root_node: Node, tint: Color, skin_only: bool) -> void:
	if root_node is MeshInstance3D:
		var mesh_instance := root_node as MeshInstance3D
		var mesh_name := mesh_instance.name.to_lower()
		if mesh_instance.mesh != null:
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var source_material := mesh_instance.get_active_material(surface_index)
				if not source_material is BaseMaterial3D:
					continue
				var material_name := (source_material as Resource).resource_name.to_lower()
				var is_skin_surface := material_name.contains("skin") or mesh_name.contains("skin") or mesh_name.contains("body")
				if skin_only and not is_skin_surface:
					continue
				var tinted := (source_material as BaseMaterial3D).duplicate() as BaseMaterial3D
				tinted.albedo_color = tint
				mesh_instance.set_surface_override_material(surface_index, tinted)
	for child in root_node.get_children():
		_tint_materials_recursive(child, tint, skin_only)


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
						softened.metallic_specular = minf(softened.metallic_specular, 0.28)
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
				softened_override.metallic_specular = minf(softened_override.metallic_specular, 0.28)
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
		push_error("Character asset importer could not parse %s: %s" % [path, error_string(parse_error)])
		return null
	var generated_scene := document.generate_scene(state)
	if generated_scene == null or not generated_scene is Node3D:
		push_error("Character asset importer generated an invalid 3D scene from %s." % path)
		if is_instance_valid(generated_scene):
			generated_scene.free()
		return null
	return generated_scene as Node3D
