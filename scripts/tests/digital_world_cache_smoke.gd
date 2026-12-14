extends SceneTree

const CacheScript = preload("res://scripts/core/digital_world_cache.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var cache = root.get_node_or_null("SmartCache")
	if cache == null:
		cache = CacheScript.new()
		cache.name = "SmartCache_Smoke"
		root.add_child(cache)

	var user_key := "digital-world-cache-smoke-user"
	var career_key := "digital-world-cache-smoke-career"
	var snapshot := {
		"company_name": "Cache Smoke Company",
		"balance": 987654.0,
		"research_component_levels": {"RAM": 2, "L1 Cache": 1}
	}
	if not cache.store_career_snapshot(user_key, career_key, snapshot, "2026-12-14T00:00:00"):
		_fail("Career snapshot did not persist.")
		return
	var stored: Dictionary = cache.load_career_snapshot(user_key)
	if str(stored.get("career_id", "")) != career_key:
		_fail("Career snapshot did not restore for the same account.")
		return
	if float(stored.get("snapshot", {}).get("balance", 0.0)) != 987654.0:
		_fail("Career values changed during persistence.")
		return
	var original_saved_at := int(stored.get("saved_at", 0))
	if not cache.store_career_snapshot(user_key, career_key, snapshot, "2026-12-14T00:00:00"):
		_fail("An unchanged career snapshot could not be reused.")
		return
	var unchanged_stored: Dictionary = cache.load_career_snapshot(user_key)
	if int(unchanged_stored.get("saved_at", -1)) != original_saved_at:
		_fail("An unchanged career snapshot was unnecessarily rewritten.")
		return

	if not cache.store_pending_career_save(user_key, career_key, snapshot):
		_fail("Durable career outbox did not persist.")
		return
	var pending: Dictionary = cache.load_pending_career_save(user_key, career_key)
	if pending.is_empty() or str(pending.get("snapshot", {}).get("company_name", "")) != "Cache Smoke Company":
		_fail("Durable career outbox did not restore.")
		return
	cache.clear_pending_career_save(user_key, career_key)
	if not cache.load_pending_career_save(user_key, career_key).is_empty():
		_fail("Durable career outbox did not clear.")
		return

	var asset_key := "digital-world-cache-smoke-asset"
	var asset_bytes := "persistent asset cache test".to_utf8_buffer()
	var asset_saved: Dictionary = cache.store_downloaded_asset(asset_key, asset_bytes)
	if not bool(asset_saved.get("ok", false)):
		_fail("Downloaded asset did not persist.")
		return
	var asset_restored: Dictionary = cache.read_cached_asset(asset_key, str(asset_saved.get("sha256", "")))
	if not bool(asset_restored.get("ok", false)) or asset_restored.get("bytes", PackedByteArray()) != asset_bytes:
		_fail("Downloaded asset failed its restore or integrity check.")
		return
	var reused_asset: Dictionary = cache.store_downloaded_asset(asset_key, asset_bytes)
	if not bool(reused_asset.get("ok", false)) or not bool(reused_asset.get("from_cache", false)):
		_fail("An unchanged verified asset was rewritten instead of reused.")
		return
	cache.remove_cached_asset(asset_key)

	var scope := "smoke.cache.signature"
	if not cache.needs_runtime_refresh(scope, snapshot):
		_fail("A new refresh signature was incorrectly considered current.")
		return
	cache.mark_runtime_refreshed(scope, snapshot)
	if cache.needs_runtime_refresh(scope, snapshot):
		_fail("Unchanged career values triggered an unnecessary refresh.")
		return
	if not cache.needs_runtime_refresh(scope, {"balance": 1}):
		_fail("Changed career values did not trigger a refresh.")
		return

	var campus_scene: PackedScene = cache.load_packed_scene("res://scenes/company_campus.tscn")
	if campus_scene == null:
		_fail("The shared PackedScene cache could not load the campus scene.")
		return

	# Generated scenes must survive a fresh cache manager, not just the current
	# process's in-memory ResourceLoader references.
	var generated_root := Node3D.new()
	generated_root.name = "GeneratedSnapshotSmoke"
	var generated_mesh := MeshInstance3D.new()
	generated_mesh.name = "PersistedGeometry"
	var generated_box := BoxMesh.new()
	generated_box.size = Vector3(3.0, 4.0, 5.0)
	generated_mesh.mesh = generated_box
	generated_root.add_child(generated_mesh)
	var generated_values := {"layout_version": 7, "plot_count": 32, "fence_level": 2}
	var generated_key := "digital-world-cache-smoke-generated-scene"
	if not cache.save_generated_scene_snapshot(generated_key, generated_root, generated_values, 3):
		_fail("The generated scene snapshot could not be written to persistent storage.")
		generated_root.free()
		return
	generated_root.free()

	var restarted_cache = CacheScript.new()
	restarted_cache.name = "SmartCache_Restart_Smoke"
	root.add_child(restarted_cache)
	var persisted_scene: PackedScene = restarted_cache.load_generated_scene_snapshot(generated_key, generated_values, 3)
	if persisted_scene == null:
		_fail("The generated scene snapshot did not restore through a fresh cache manager.")
		return
	if restarted_cache.needs_runtime_refresh(scope, snapshot):
		_fail("Unchanged refresh signatures did not survive a fresh cache manager.")
		return
	if not restarted_cache.needs_runtime_refresh(scope, {"balance": 1}):
		_fail("Changed values were not detected after a fresh cache manager.")
		return

	var restored_root := persisted_scene.instantiate() as Node3D
	if restored_root == null:
		_fail("The persisted generated scene could not be instantiated.")
		return
	var restored_mesh := restored_root.get_node_or_null("PersistedGeometry") as MeshInstance3D
	var restored_box := restored_mesh.mesh as BoxMesh if restored_mesh != null else null
	if restored_box == null or restored_box.size != Vector3(3.0, 4.0, 5.0):
		_fail("The persisted generated geometry did not retain its mesh and dimensions.")
		restored_root.free()
		return
	restored_root.free()
	if restarted_cache.load_generated_scene_snapshot(generated_key, {"layout_version": 8}, 3) != null:
		_fail("Changed generated-scene inputs incorrectly reused a stale snapshot.")
		return
	if restarted_cache.load_generated_scene_snapshot(generated_key, generated_values, 4) != null:
		_fail("A mismatched generated-scene cache version incorrectly reused an old snapshot.")
		return

	# Old releases tied generated-scene signatures to live values. Migrate those
	# snapshots to the current structural signature without regenerating geometry.
	var structural_values := {"layout_version": 7, "plot_count": 16}
	if restarted_cache.load_generated_scene_snapshot(generated_key, structural_values, 3, true) == null:
		_fail("A same-version legacy snapshot could not migrate to its structural signature.")
		return
	if restarted_cache.load_generated_scene_snapshot(generated_key, structural_values, 3) == null:
		_fail("A migrated structural snapshot did not retain its new signature.")
		return
	if restarted_cache.load_generated_scene_snapshot(generated_key, generated_values, 3) != null:
		_fail("Legacy dynamic values remained valid after structural signature migration.")
		return
	restarted_cache.remove_generated_scene_snapshot(generated_key)

	# A damaged generated-scene file must recover from its own backup instead of
	# invalidating the whole cache or forcing the entire world to regenerate.
	var recovery_key := "digital-world-cache-smoke-scene-recovery"
	var recovery_values := {"layout_version": 1, "scope": "isolated-recovery"}
	var first_root := Node3D.new()
	first_root.name = "RecoverySnapshotV1"
	var first_mesh := MeshInstance3D.new()
	first_mesh.name = "RecoveryGeometry"
	var first_box := BoxMesh.new()
	first_box.size = Vector3.ONE
	first_mesh.mesh = first_box
	first_root.add_child(first_mesh)
	if not restarted_cache.save_generated_scene_snapshot(recovery_key, first_root, recovery_values, 1):
		_fail("The first recovery snapshot could not be saved.")
		first_root.free()
		return
	first_root.free()
	var second_root := Node3D.new()
	second_root.name = "RecoverySnapshotV2"
	var second_mesh := MeshInstance3D.new()
	second_mesh.name = "RecoveryGeometry"
	var second_box := BoxMesh.new()
	second_box.size = Vector3.ONE * 2.0
	second_mesh.mesh = second_box
	second_root.add_child(second_mesh)
	if not restarted_cache.save_generated_scene_snapshot(recovery_key, second_root, recovery_values, 1):
		_fail("The replacement recovery snapshot could not be saved.")
		second_root.free()
		return
	second_root.free()
	var recovery_index: Dictionary = restarted_cache.get("_generated_scene_index")
	var recovery_record: Dictionary = recovery_index.get(restarted_cache.call("_hash_text", recovery_key), {})
	var recovery_path := str(recovery_record.get("path", ""))
	if recovery_path.is_empty():
		_fail("The recovery snapshot path was not indexed.")
		return
	var damaged_file := FileAccess.open(recovery_path, FileAccess.WRITE)
	if damaged_file == null:
		_fail("The active recovery snapshot could not be opened for corruption testing.")
		return
	damaged_file.store_string("deliberately damaged generated scene")
	damaged_file.close()
	var recovered_scene: PackedScene = restarted_cache.load_generated_scene_snapshot(recovery_key, recovery_values, 1)
	if recovered_scene == null:
		_fail("A damaged generated scene did not recover from its own backup.")
		return
	var recovered_root := recovered_scene.instantiate() as Node3D
	var recovered_mesh := recovered_root.get_node_or_null("RecoveryGeometry") as MeshInstance3D if recovered_root != null else null
	var recovered_box := recovered_mesh.mesh as BoxMesh if recovered_mesh != null else null
	if recovered_box == null or recovered_box.size != Vector3.ONE:
		_fail("Targeted recovery did not restore the last-known-good scene snapshot.")
		if recovered_root != null:
			recovered_root.free()
		return
	recovered_root.free()
	restarted_cache.remove_generated_scene_snapshot(recovery_key)
	restarted_cache.queue_free()

	restarted_cache.clear_runtime_refresh_signatures()
	cache.clear_account_cache(user_key)
	print("DIGITAL_WORLD_CACHE_SMOKE_TEST: PASS")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	print("DIGITAL_WORLD_CACHE_SMOKE_TEST: FAIL: " + message)
	quit(1)
