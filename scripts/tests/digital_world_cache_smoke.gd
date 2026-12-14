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

	cache.clear_runtime_refresh_signatures()
	cache.clear_account_cache(user_key)
	print("DIGITAL_WORLD_CACHE_SMOKE_TEST: PASS")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	print("DIGITAL_WORLD_CACHE_SMOKE_TEST: FAIL: " + message)
	quit(1)
