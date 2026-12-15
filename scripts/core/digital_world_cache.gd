extends Node

# Device-persistent data and runtime reuse for Digital World.
# Authentication tokens remain in the API client's private session file.
const SCHEMA_VERSION := 2
const CACHE_ROOT := "user://digitalworld_cache"
const CAREER_MAX_AGE_SECONDS := 30 * 24 * 60 * 60
const MAX_ASSET_BYTES := 24 * 1024 * 1024
const MAX_RUNTIME_RESOURCES := 12
const MAX_TOTAL_ASSET_BYTES := 96 * 1024 * 1024
const ASSET_INDEX_PATH := CACHE_ROOT + "/assets/index.json"
const GENERATED_SCENE_ROOT := CACHE_ROOT + "/generated"
const GENERATED_SCENE_INDEX_PATH := GENERATED_SCENE_ROOT + "/index.json"
const REFRESH_SIGNATURES_PATH := CACHE_ROOT + "/refresh_signatures.json"
const REFRESH_SIGNATURE_SCHEMA := 1
const MAX_GENERATED_SCENE_CACHE_BYTES := 256 * 1024 * 1024

var _resources: Dictionary = {}
var _resource_last_used: Dictionary = {}
var _resource_use_sequence := 0
var _refresh_signatures: Dictionary = {}
var _asset_index: Dictionary = {}
var _generated_scene_index: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for folder in [CACHE_ROOT, CACHE_ROOT + "/career", CACHE_ROOT + "/outbox", CACHE_ROOT + "/assets", GENERATED_SCENE_ROOT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_load_asset_index()
	_load_generated_scene_index()
	_load_refresh_signatures()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_asset_index()
		_save_refresh_signatures()

func load_resource(path: String) -> Resource:
	if path.is_empty():
		return null
	# Authored TSCN files are load-only resources, never members of SmartCache's
	# runtime LRU. Keep this guard even though scene callers use _load_feature_scene.
	if path.get_extension().to_lower() == "tscn":
		return ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
	var cached: Resource = _resources.get(path) as Resource
	if is_instance_valid(cached):
		_touch_runtime_resource(path)
		return cached
	# Authored and packed scenes are source assets, not runtime cache entries.
	# Ignore the scene and its dependencies so navigation always loads the
	# authored project resource instead of retaining a second scene cache.
	var is_scene_resource := path.get_extension().to_lower() in ["tscn", "scn"]
	var cache_mode := ResourceLoader.CACHE_MODE_IGNORE_DEEP if is_scene_resource else ResourceLoader.CACHE_MODE_REUSE
	var loaded: Resource = ResourceLoader.load(path, "", cache_mode)
	if is_instance_valid(loaded) and not is_scene_resource and not loaded is PackedScene:
		_remember_runtime_resource(path, loaded)
	return loaded


func release_resource(path: String) -> void:
	_resources.erase(path)
	_resource_last_used.erase(path)


func _remember_runtime_resource(path: String, resource: Resource) -> void:
	_resources[path] = resource
	_touch_runtime_resource(path)
	while _resources.size() > MAX_RUNTIME_RESOURCES:
		var oldest_path := ""
		var oldest_sequence := 9223372036854775807
		for cached_path in _resource_last_used.keys():
			var used_sequence := int(_resource_last_used[cached_path])
			if used_sequence < oldest_sequence:
				oldest_sequence = used_sequence
				oldest_path = str(cached_path)
		if oldest_path.is_empty():
			break
		_resources.erase(oldest_path)
		_resource_last_used.erase(oldest_path)


func _touch_runtime_resource(path: String) -> void:
	_resource_use_sequence += 1
	_resource_last_used[path] = _resource_use_sequence


# Runtime signatures are not persisted. A new Node tree must be initialized.
func needs_runtime_refresh(scope: String, values: Variant) -> bool:
	return scope.is_empty() or str(_refresh_signatures.get(scope, "")) != _signature(values)

func mark_runtime_refreshed(scope: String, values: Variant) -> void:
	if scope.is_empty():
		return
	_refresh_signatures[scope] = _signature(values)
	_save_refresh_signatures()

func invalidate_runtime_refresh(scope: String) -> void:
	if scope.is_empty():
		return
	_refresh_signatures.erase(scope)
	_save_refresh_signatures()

func clear_runtime_refresh_signatures() -> void:
	_refresh_signatures.clear()
	_save_refresh_signatures()

func _encode_generated_scene_node_references(value: Variant, root: Node) -> Dictionary:
	if value is Node:
		var target := value as Node
		if target == root or root.is_ancestor_of(target):
			var relative_path := _generated_scene_relative_node_path(root, target)
			if not relative_path.is_empty():
				return {"encoded": {"__digital_world_node_path__": relative_path}, "contains_nodes": true}
		return {"encoded": null, "contains_nodes": true}
	if value is Array:
		var encoded_array: Array = []
		var contains_array_nodes := false
		for item in value:
			var encoded_item := _encode_generated_scene_node_references(item, root)
			encoded_array.append(encoded_item["encoded"])
			contains_array_nodes = contains_array_nodes or bool(encoded_item["contains_nodes"])
		return {"encoded": encoded_array, "contains_nodes": contains_array_nodes}
	if value is Dictionary:
		var encoded_dictionary: Dictionary = {}
		var contains_dictionary_nodes := false
		for key in value.keys():
			var encoded_item := _encode_generated_scene_node_references(value[key], root)
			encoded_dictionary[key] = encoded_item["encoded"]
			contains_dictionary_nodes = contains_dictionary_nodes or bool(encoded_item["contains_nodes"])
		return {"encoded": encoded_dictionary, "contains_nodes": contains_dictionary_nodes}
	return {"encoded": value, "contains_nodes": false}


func _decode_generated_scene_node_references(value: Variant, root: Node) -> Variant:
	if value is Dictionary:
		if value.size() == 1 and value.has("__digital_world_node_path__"):
			var path := NodePath(str(value["__digital_world_node_path__"]))
			return root.get_node_or_null(path)
		var decoded_dictionary: Dictionary = {}
		for key in value.keys():
			decoded_dictionary[key] = _decode_generated_scene_node_references(value[key], root)
		return decoded_dictionary
	if value is Array:
		var decoded_array: Array = []
		for item in value:
			decoded_array.append(_decode_generated_scene_node_references(item, root))
		return decoded_array
	return value


func _generated_scene_relative_node_path(scene_root: Node, target: Node) -> String:
	if target == scene_root:
		return "."
	var relative_path := ""
	var cursor: Node = target
	while cursor != null and cursor != scene_root:
		if relative_path.is_empty():
			relative_path = str(cursor.name)
		else:
			relative_path = str(cursor.name) + "/" + relative_path
		cursor = cursor.get_parent()
	if cursor != scene_root:
		return ""
	return relative_path


func _capture_node_script_references(target: Node, scene_root: Node) -> Dictionary:
	var captured: Dictionary = {}
	for property_info in target.get_property_list():
		var property_name := str(property_info.get("name", ""))
		var property_type := int(property_info.get("type", TYPE_NIL))
		if property_name.is_empty() or property_name in ["script", "owner", "multiplayer", "process_thread_group"]:
			continue
		if property_type not in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]:
			continue
		var encoded := _encode_generated_scene_node_references(target.get(property_name), scene_root)
		if bool(encoded["contains_nodes"]):
			captured[property_name] = encoded["encoded"]
	return captured


func _capture_generated_scene_node_references(scene_root: Node) -> Dictionary:
	var captured_nodes: Dictionary = {}
	var pending_nodes: Array[Node] = [scene_root]
	while not pending_nodes.is_empty():
		var current: Node = pending_nodes.pop_back() as Node
		var node_path := _generated_scene_relative_node_path(scene_root, current)
		if node_path.is_empty():
			continue
		var node_references := _capture_node_script_references(current, scene_root)
		if not node_references.is_empty():
			captured_nodes[node_path] = node_references
		for child in current.get_children():
			pending_nodes.append(child)
	return captured_nodes


func _restore_node_script_references(target: Node, captured: Dictionary, scene_root: Node) -> int:
	var restored_count := 0
	for property_name in captured.keys():
		var captured_property_name := str(property_name)
		var property_exists := false
		for property_info in target.get_property_list():
			if str(property_info.get("name", "")) == captured_property_name:
				property_exists = true
				break
		if not property_exists:
			continue
		var decoded: Variant = _decode_generated_scene_node_references(captured[captured_property_name], scene_root)
		var existing: Variant = target.get(captured_property_name)
		if existing is Array and decoded is Array:
			var existing_array: Array = existing
			existing_array.clear()
			for item in decoded:
				existing_array.append(item)
			target.set(captured_property_name, existing_array)
		elif existing is Dictionary and decoded is Dictionary:
			var existing_dictionary: Dictionary = existing
			existing_dictionary.clear()
			for key in decoded.keys():
				existing_dictionary[key] = decoded[key]
			target.set(captured_property_name, existing_dictionary)
		else:
			target.set(captured_property_name, decoded)
		restored_count += 1
	return restored_count


func restore_generated_scene_node_references(scene_root: Node) -> int:
	if not is_instance_valid(scene_root) or not scene_root.has_meta("digital_world_cached_node_references"):
		return 0
	var captured_nodes: Variant = scene_root.get_meta("digital_world_cached_node_references")
	if not captured_nodes is Dictionary:
		return 0
	var restored_count := 0
	for node_path_value in captured_nodes.keys():
		var node_path := NodePath(str(node_path_value))
		var target := scene_root.get_node_or_null(node_path)
		if not is_instance_valid(target):
			continue
		var captured_properties: Variant = captured_nodes[node_path_value]
		if captured_properties is Dictionary:
			restored_count += _restore_node_script_references(target, captured_properties, scene_root)
	print("[DigitalWorld Cache] Restored %d generated-scene node references across %d nodes for %s." % [restored_count, captured_nodes.size(), scene_root.name])
	return restored_count


func save_generated_scene_snapshot(key: String, root: Node, values: Variant, cache_version: int = 1) -> bool:
	if key.is_empty() or not is_instance_valid(root) or cache_version < 1:
		return false

	var previous_metadata: Variant = root.get_meta("digital_world_cached_node_references") if root.has_meta("digital_world_cached_node_references") else null
	var captured_node_references := _capture_generated_scene_node_references(root)
	root.set_meta("digital_world_cached_node_references", captured_node_references)

	var packed_scene := PackedScene.new()
	var previous_owners: Dictionary = {}
	var pending_nodes: Array[Node] = [root]
	while not pending_nodes.is_empty():
		var current: Node = pending_nodes.pop_back() as Node
		previous_owners[current] = current.owner
		if current != root:
			current.owner = root
			# Keep imported/instanced PackedScenes as nested scene instances.
			# Reassigning their internal node owners to the outer campus root
			# flattens the subscene boundary and leaves its imported nodes
			# orphaned when the cached campus instance is released.
			if not current.scene_file_path.is_empty():
				continue
		for child in current.get_children():
			pending_nodes.append(child)

	var pack_error := packed_scene.pack(root)
	if previous_metadata == null:
		root.remove_meta("digital_world_cached_node_references")
	else:
		root.set_meta("digital_world_cached_node_references", previous_metadata)
	for owner_node in previous_owners.keys():
		var owner_value: Variant = previous_owners[owner_node]
		(owner_node as Node).owner = owner_value as Node if owner_value is Node else null
	if pack_error != OK:
		push_warning("[DigitalWorld Cache] Generated scene pack failed for %s (Godot error %d)." % [key, pack_error])
		return false

	var index_key := _hash_text(key)
	var path := GENERATED_SCENE_ROOT + "/" + index_key + ".scn"
	var temporary := path + ".tmp.scn"
	var backup := path + ".bak.scn"
	_remove_file(temporary)
	_remove_file(backup)
	var save_error := ResourceSaver.save(packed_scene, temporary, ResourceSaver.FLAG_COMPRESS)
	if save_error != OK:
		push_warning("[DigitalWorld Cache] Generated scene save failed for %s (Godot error %d)." % [key, save_error])
		_remove_file(temporary)
		return false

	var absolute_path := ProjectSettings.globalize_path(path)
	var absolute_temporary := ProjectSettings.globalize_path(temporary)
	var absolute_backup := ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(absolute_path, absolute_backup) != OK:
			_remove_file(temporary)
			push_warning("[DigitalWorld Cache] Existing generated scene could not be moved safely for %s." % key)
			return false
	var rename_error := DirAccess.rename_absolute(absolute_temporary, absolute_path)
	if rename_error != OK:
		if FileAccess.file_exists(backup):
			DirAccess.rename_absolute(absolute_backup, absolute_path)
		_remove_file(temporary)
		push_warning("[DigitalWorld Cache] Generated scene could not be committed for %s (Godot error %d)." % [key, rename_error])
		return false

	# Retain one last-known-good copy per generated scene. If the active file is
	# damaged on device storage, only this scene is restored from its own backup.
	var saved_file := FileAccess.open(path, FileAccess.READ)
	var file_size := saved_file.get_length() if saved_file != null else 0
	if saved_file != null:
		saved_file.close()
	var backup_file := FileAccess.open(backup, FileAccess.READ)
	var backup_size := backup_file.get_length() if backup_file != null else 0
	if backup_file != null:
		backup_file.close()
	_generated_scene_index[index_key] = {
		"path": path,
		"backup_path": backup if backup_size > 0 else "",
		"signature": _signature(values),
		"cache_version": cache_version,
		"size": file_size,
		"backup_size": backup_size,
		"last_used": int(Time.get_unix_time_from_system())
	}
	_save_generated_scene_index()
	_prune_generated_scene_snapshots()
	print("[DigitalWorld Cache] Saved generated scene snapshot: %s (%d bytes)." % [key, file_size])
	return true


func _has_valid_generated_scene_file_header(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var header := file.get_buffer(4).get_string_from_ascii()
	var file_size := file.get_length()
	file.close()
	# Godot 4 binary resources use RSRC (plain) or RSCC (compressed).
	# Reject obviously truncated/corrupt cache files before ResourceLoader sees
	# them, so targeted recovery does not emit a fatal engine load error.
	return file_size >= 4 and header in ["RSRC", "RSCC"]


func load_generated_scene_snapshot(
	key: String,
	values: Variant,
	cache_version: int = 1,
	allow_signature_migration: bool = false,
	cache_mode: int = ResourceLoader.CACHE_MODE_REUSE
) -> PackedScene:
	if key.is_empty() or cache_version < 1:
		return null
	var index_key := _hash_text(key)
	if not _generated_scene_index.has(index_key):
		return null
	var record: Dictionary = _generated_scene_index[index_key]
	var path := str(record.get("path", ""))
	var backup_path := str(record.get("backup_path", path + ".bak.scn"))
	if path.is_empty() or (not FileAccess.file_exists(path) and not FileAccess.file_exists(backup_path)):
		_generated_scene_index.erase(index_key)
		_save_generated_scene_index()
		return null

	# Cache versions describe generated structure. A same-version signature
	# mismatch can be migrated when old releases mixed live career data into
	# the signature; callers must still refresh those live values separately.
	if int(record.get("cache_version", 0)) != cache_version:
		return null
	var expected_signature := _signature(values)
	var signature_mismatch := str(record.get("signature", "")) != expected_signature
	if signature_mismatch and not allow_signature_migration:
		return null

	var cached: PackedScene = null
	if _has_valid_generated_scene_file_header(path):
		cached = ResourceLoader.load(path, "PackedScene", cache_mode) as PackedScene
	var recovered_from_backup := false
	if cached == null and _has_valid_generated_scene_file_header(backup_path):
		cached = ResourceLoader.load(backup_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		recovered_from_backup = cached != null
	if cached == null:
		_generated_scene_index.erase(index_key)
		_remove_file(path)
		_remove_file(backup_path)
		_save_generated_scene_index()
		push_warning("[DigitalWorld Cache] Generated scene snapshot and its local recovery copy could not be loaded: " + key)
		return null
	if recovered_from_backup:
		var repair_error := DirAccess.copy_absolute(
			ProjectSettings.globalize_path(backup_path),
			ProjectSettings.globalize_path(path)
		)
		if repair_error == OK:
			record["size"] = int(record.get("backup_size", 0))
			print("[DigitalWorld Cache] Recovered only the damaged generated scene from its last-known-good copy: " + key)
		else:
			push_warning("[DigitalWorld Cache] Recovered scene is usable, but the damaged primary cache file could not be rewritten: " + key)

	if signature_mismatch:
		record["signature"] = expected_signature
		record["signature_migrated_at"] = int(Time.get_unix_time_from_system())
		print("[DigitalWorld Cache] Migrated legacy snapshot signature without rebuilding: " + key)
	record["last_used"] = int(Time.get_unix_time_from_system())
	_generated_scene_index[index_key] = record
	_save_generated_scene_index()
	print("[DigitalWorld Cache] Restored generated scene snapshot: " + key)
	return cached

func remove_generated_scene_snapshot(key: String) -> void:
	if key.is_empty():
		return
	var index_key := _hash_text(key)
	if not _generated_scene_index.has(index_key):
		return
	var record: Dictionary = _generated_scene_index[index_key]
	_remove_file(str(record.get("path", "")))
	_remove_file(str(record.get("backup_path", str(record.get("path", "")) + ".bak.scn")))
	_generated_scene_index.erase(index_key)
	_save_generated_scene_index()


func _load_generated_scene_index() -> void:
	var data := _read_json(GENERATED_SCENE_INDEX_PATH)
	if int(data.get("schema", 0)) == SCHEMA_VERSION:
		var values: Variant = data.get("scenes", {})
		if values is Dictionary:
			_generated_scene_index = values


func _save_generated_scene_index() -> void:
	_write_json(GENERATED_SCENE_INDEX_PATH, {"schema": SCHEMA_VERSION, "scenes": _generated_scene_index})


func _prune_generated_scene_snapshots() -> void:
	var total_bytes := 0
	for value in _generated_scene_index.values():
		if value is Dictionary:
			total_bytes += int(value.get("size", 0)) + int(value.get("backup_size", 0))
	while total_bytes > MAX_GENERATED_SCENE_CACHE_BYTES and not _generated_scene_index.is_empty():
		var oldest_key := ""
		var oldest_time := 9223372036854775807
		for key in _generated_scene_index.keys():
			var record: Dictionary = _generated_scene_index[key]
			var used := int(record.get("last_used", 0))
			if used < oldest_time:
				oldest_time = used
				oldest_key = str(key)
		if oldest_key.is_empty():
			break
		var old_record: Dictionary = _generated_scene_index[oldest_key]
		_remove_file(str(old_record.get("path", "")))
		_remove_file(str(old_record.get("backup_path", str(old_record.get("path", "")) + ".bak.scn")))
		total_bytes -= int(old_record.get("size", 0)) + int(old_record.get("backup_size", 0))
		_generated_scene_index.erase(oldest_key)
	_save_generated_scene_index()


func store_career_snapshot(user_id: String, career_id: String, snapshot: Dictionary, remote_updated_at: String = "") -> bool:
	if user_id.is_empty() or career_id.is_empty() or snapshot.is_empty():
		return false
	var previous := _read_json(_career_path(user_id))
	var timestamp := remote_updated_at
	var same_career := str(previous.get("career_id", "")) == career_id
	if timestamp.is_empty() and same_career:
		timestamp = str(previous.get("remote_updated_at", ""))
	var previous_snapshot: Variant = previous.get("snapshot", {})
	# Do not rewrite the device snapshot when the server version and all career
	# values are unchanged. This keeps startup/save cycles from causing needless
	# flash writes while preserving the original saved_at freshness timestamp.
	if (
		same_career
		and int(previous.get("schema", 0)) == SCHEMA_VERSION
		and str(previous.get("user_key", "")) == _hash_text(user_id)
		and str(previous.get("remote_updated_at", "")) == timestamp
		and previous_snapshot is Dictionary
		and previous_snapshot == snapshot
	):
		return true
	return _write_json(_career_path(user_id), {
		"schema": SCHEMA_VERSION,
		"user_key": _hash_text(user_id),
		"career_id": career_id,
		"saved_at": int(Time.get_unix_time_from_system()),
		"remote_updated_at": timestamp,
		"snapshot": snapshot.duplicate(true)
	})


func load_career_snapshot(user_id: String) -> Dictionary:
	if user_id.is_empty():
		return {}
	var data := _read_json(_career_path(user_id))
	if int(data.get("schema", 0)) != SCHEMA_VERSION or str(data.get("user_key", "")) != _hash_text(user_id):
		return {}
	var saved_at := int(data.get("saved_at", 0))
	if saved_at <= 0 or int(Time.get_unix_time_from_system()) - saved_at > CAREER_MAX_AGE_SECONDS:
		return {}
	var snapshot: Variant = data.get("snapshot", {})
	if not (snapshot is Dictionary) or snapshot.is_empty():
		return {}
	return {
		"career_id": str(data.get("career_id", "")),
		"saved_at": saved_at,
		"remote_updated_at": str(data.get("remote_updated_at", "")),
		"snapshot": snapshot.duplicate(true)
	}


func clear_career_snapshot(user_id: String) -> void:
	if not user_id.is_empty():
		_remove_file(_career_path(user_id))


func store_pending_career_save(user_id: String, career_id: String, snapshot: Dictionary, base_remote_updated_at: String = "") -> bool:
	if user_id.is_empty() or career_id.is_empty() or snapshot.is_empty():
		return false
	return _write_json(_outbox_path(user_id, career_id), {
		"schema": SCHEMA_VERSION,
		"user_key": _hash_text(user_id),
		"career_id": career_id,
		"queued_at": int(Time.get_unix_time_from_system()),
		"base_remote_updated_at": base_remote_updated_at,
		"snapshot": snapshot.duplicate(true)
	})


func load_pending_career_save(user_id: String, career_id: String) -> Dictionary:
	if user_id.is_empty() or career_id.is_empty():
		return {}
	var data := _read_json(_outbox_path(user_id, career_id))
	if int(data.get("schema", 0)) != SCHEMA_VERSION:
		return {}
	if str(data.get("user_key", "")) != _hash_text(user_id) or str(data.get("career_id", "")) != career_id:
		return {}
	var snapshot: Variant = data.get("snapshot", {})
	if not (snapshot is Dictionary) or snapshot.is_empty():
		return {}
	return {
		"queued_at": int(data.get("queued_at", 0)),
		"base_remote_updated_at": str(data.get("base_remote_updated_at", "")),
		"snapshot": snapshot.duplicate(true)
	}


func clear_pending_career_save(user_id: String, career_id: String) -> void:
	if not user_id.is_empty() and not career_id.is_empty():
		_remove_file(_outbox_path(user_id, career_id))


func clear_account_cache(user_id: String) -> void:
	if user_id.is_empty():
		return
	clear_career_snapshot(user_id)
	var directory := DirAccess.open(CACHE_ROOT + "/outbox")
	if directory == null:
		return
	var prefix := _hash_text(user_id) + "_"
	directory.list_dir_begin()
	var filename := directory.get_next()
	while not filename.is_empty():
		if not directory.current_is_dir() and filename.begins_with(prefix):
			_remove_file(CACHE_ROOT + "/outbox/" + filename)
		filename = directory.get_next()
	directory.list_dir_end()


# Downloaded assets use a caller-supplied stable key/version and optional SHA.
# Bundled res:// resources are already in the APK and are not duplicated here.
func read_cached_asset(key: String, expected_sha256: String = "") -> Dictionary:
	if key.is_empty():
		return {"ok": false, "error": "A cache key is required."}
	var index_key := _hash_text(key)
	if not _asset_index.has(index_key):
		return {"ok": false, "error": "Asset is not cached."}
	var record: Dictionary = _asset_index[index_key]
	var path := str(record.get("path", ""))
	if path.is_empty() or not FileAccess.file_exists(path):
		_asset_index.erase(index_key)
		_save_asset_index()
		return {"ok": false, "error": "Cached asset file is missing."}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Cached asset cannot be opened."}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var digest := _hash_bytes(bytes)
	if digest != str(record.get("sha256", "")):
		remove_cached_asset(key)
		return {"ok": false, "error": "Cached asset integrity check failed."}
	if not expected_sha256.is_empty() and digest.to_lower() != expected_sha256.to_lower():
		return {"ok": false, "error": "Cached asset version does not match."}
	record["last_used"] = int(Time.get_unix_time_from_system())
	_asset_index[index_key] = record
	_save_asset_index()
	return {"ok": true, "bytes": bytes, "path": path, "sha256": digest, "from_cache": true}


func store_downloaded_asset(key: String, bytes: PackedByteArray, expected_sha256: String = "") -> Dictionary:
	if key.is_empty() or bytes.is_empty():
		return {"ok": false, "error": "A cache key and non-empty asset are required."}
	if bytes.size() > MAX_ASSET_BYTES:
		return {"ok": false, "error": "Asset exceeds the mobile cache size limit."}
	var digest := _hash_bytes(bytes)
	if not expected_sha256.is_empty() and digest.to_lower() != expected_sha256.to_lower():
		return {"ok": false, "error": "Downloaded asset SHA-256 does not match."}
	# Reuse an already verified byte-identical download instead of rewriting it.
	# read_cached_asset also verifies the on-disk checksum, so a damaged file is
	# repaired by the normal write path rather than silently trusted.
	var existing := read_cached_asset(key, digest)
	if bool(existing.get("ok", false)):
		return existing
	var path := CACHE_ROOT + "/assets/" + _hash_text(key) + ".bin"
	if not _write_bytes(path, bytes):
		return {"ok": false, "error": "Asset could not be written to device storage."}
	_asset_index[_hash_text(key)] = {
		"path": path,
		"sha256": digest,
		"size": bytes.size(),
		"last_used": int(Time.get_unix_time_from_system())
	}
	_save_asset_index()
	_prune_assets()
	return {"ok": true, "path": path, "sha256": digest, "size": bytes.size(), "from_cache": false}


func download_and_cache_asset(key: String, url: String, expected_sha256: String = "", max_bytes: int = MAX_ASSET_BYTES) -> Dictionary:
	if not url.begins_with("https://"):
		return {"ok": false, "error": "Only HTTPS downloads are accepted."}
	var cached := read_cached_asset(key, expected_sha256)
	if bool(cached.get("ok", false)):
		return cached
	var limit := clampi(max_bytes, 1, MAX_ASSET_BYTES)
	var request := HTTPRequest.new()
	request.timeout = 75.0
	request.body_size_limit = limit
	add_child(request)
	var start_error := request.request(url, PackedStringArray(["Accept: */*"]))
	if start_error != OK:
		request.queue_free()
		return {"ok": false, "error": "Download could not start (Godot error %d)." % start_error}
	var result: Array = await request.request_completed
	request.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS or int(result[1]) < 200 or int(result[1]) >= 300:
		return {"ok": false, "status": int(result[1]), "network_result": int(result[0]), "error": "Asset download failed; existing cache was preserved."}
	var bytes: PackedByteArray = result[3]
	if bytes.is_empty() or bytes.size() > limit:
		return {"ok": false, "error": "Asset download was empty or too large."}
	return store_downloaded_asset(key, bytes, expected_sha256)


func remove_cached_asset(key: String) -> void:
	if key.is_empty():
		return
	var index_key := _hash_text(key)
	if not _asset_index.has(index_key):
		return
	_remove_file(str(_asset_index[index_key].get("path", "")))
	_asset_index.erase(index_key)
	_save_asset_index()


func get_cache_diagnostics() -> Dictionary:
	var total_bytes := 0
	for value in _asset_index.values():
		if value is Dictionary:
			total_bytes += int(value.get("size", 0))
	return {"resource_count": _resources.size(), "resource_limit": MAX_RUNTIME_RESOURCES,
		"refresh_scopes": _refresh_signatures.size(),
		"downloaded_asset_count": _asset_index.size(), "downloaded_asset_bytes": total_bytes,
		"generated_scene_count": _generated_scene_index.size(), "generated_scene_bytes": _get_generated_scene_cache_bytes()}


func _get_generated_scene_cache_bytes() -> int:
	var total_bytes := 0
	for value in _generated_scene_index.values():
		if value is Dictionary:
			total_bytes += int(value.get("size", 0)) + int(value.get("backup_size", 0))
	return total_bytes


func _career_path(user_id: String) -> String:
	return CACHE_ROOT + "/career/" + _hash_text(user_id) + ".json"


func _outbox_path(user_id: String, career_id: String) -> String:
	return CACHE_ROOT + "/outbox/" + _hash_text(user_id) + "_" + _hash_text(career_id) + ".json"


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var value: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return value if value is Dictionary else {}


func _write_json(path: String, value: Dictionary) -> bool:
	return _write_bytes(path, JSON.stringify(value).to_utf8_buffer())


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var absolute_path := ProjectSettings.globalize_path(path)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	if mkdir_error != OK and mkdir_error != ERR_ALREADY_EXISTS:
		return false
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.flush()
	file.close()
	var absolute_temporary := ProjectSettings.globalize_path(temporary)
	var backup := path + ".bak"
	var absolute_backup := ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(path):
		_remove_file(backup)
		if DirAccess.rename_absolute(absolute_path, absolute_backup) != OK:
			_remove_file(temporary)
			return false
	var rename_error := DirAccess.rename_absolute(absolute_temporary, absolute_path)
	if rename_error != OK:
		if FileAccess.file_exists(backup):
			DirAccess.rename_absolute(absolute_backup, absolute_path)
		_remove_file(temporary)
		return false
	_remove_file(backup)
	return true


func _remove_file(path: String) -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if error != OK:
		push_warning("[DigitalWorld Cache] Could not remove " + path)


func _load_refresh_signatures() -> void:
	var data := _read_json(REFRESH_SIGNATURES_PATH)
	if int(data.get("schema", 0)) != REFRESH_SIGNATURE_SCHEMA:
		return
	var scopes: Variant = data.get("scopes", {})
	if scopes is Dictionary:
		_refresh_signatures = scopes.duplicate(true)


func _save_refresh_signatures() -> void:
	_write_json(REFRESH_SIGNATURES_PATH, {
		"schema": REFRESH_SIGNATURE_SCHEMA,
		"scopes": _refresh_signatures
	})


func _load_asset_index() -> void:
	var data := _read_json(ASSET_INDEX_PATH)
	if int(data.get("schema", 0)) == SCHEMA_VERSION:
		var values: Variant = data.get("assets", {})
		if values is Dictionary:
			_asset_index = values


func _save_asset_index() -> void:
	_write_json(ASSET_INDEX_PATH, {"schema": SCHEMA_VERSION, "assets": _asset_index})


func _prune_assets() -> void:
	var total_bytes := 0
	for value in _asset_index.values():
		if value is Dictionary:
			total_bytes += int(value.get("size", 0))
	while total_bytes > MAX_TOTAL_ASSET_BYTES and not _asset_index.is_empty():
		var oldest_key := ""
		var oldest_time := 9223372036854775807
		for key in _asset_index.keys():
			var record: Dictionary = _asset_index[key]
			var used := int(record.get("last_used", 0))
			if used < oldest_time:
				oldest_time = used
				oldest_key = str(key)
		if oldest_key.is_empty():
			break
		var old_record: Dictionary = _asset_index[oldest_key]
		_remove_file(str(old_record.get("path", "")))
		total_bytes -= int(old_record.get("size", 0))
		_asset_index.erase(oldest_key)
	_save_asset_index()


func _signature(value: Variant) -> String:
	return _hash_text(JSON.stringify(_canonicalize(value)))


func _canonicalize(value: Variant) -> Variant:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var result: Dictionary = {}
		for key in keys:
			result[str(key)] = _canonicalize(value[key])
		return result
	if value is Array:
		var result_array: Array = []
		for item in value:
			result_array.append(_canonicalize(item))
		return result_array
	return value


func _hash_text(value: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(value.to_utf8_buffer())
	return context.finish().hex_encode()


func _hash_bytes(value: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(value)
	return context.finish().hex_encode()
