extends SceneTree

const APIClientScript = preload("res://scripts/network/api_client.gd")
const AUTH_SESSION_PATH := "user://digitalworld_auth.cfg"

var _had_previous_session := false
var _previous_session_bytes := PackedByteArray()


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	_backup_existing_session()

	var client := APIClientScript.new()
	var client_script: Script = client.get_script()
	var constants: Dictionary = client_script.get_script_constant_map()
	if int(constants.get("SESSION_MAX_AGE_SECONDS", 0)) != 7 * 24 * 60 * 60:
		_fail("The saved device session must expire after exactly seven days.")
		return
	if float(constants.get("SESSION_RESTORE_TIMEOUT_SECONDS", 0.0)) < 60.0:
		_fail("Session restoration does not allow enough time for a sleeping API to wake.")
		return
	if int(constants.get("SESSION_RESTORE_ATTEMPTS", 0)) < 2:
		_fail("Session restoration must retry transient server/network failures.")
		return
	if float(constants.get("CAREER_SAVE_TIMEOUT_SECONDS", 0.0)) < 60.0:
		_fail("Cloud career saves must allow enough time for a sleeping API to wake.")
		return
	if int(constants.get("CAREER_SAVE_ATTEMPTS", 0)) < 2:
		_fail("Cloud career saves must retry transient network/server failures.")
		return

	client.name = "SessionPersistenceSmokeClient"
	root.add_child(client)

	# Regression checks for career ownership and sub-second version ordering.
	if not bool(client.call("_career_row_matches_session", {"user_id": "smoke-user-id"}, "smoke-user-id")):
		_fail("A career row owned by the authenticated user was rejected.")
		return
	if bool(client.call("_career_row_matches_session", {"user_id": "different-user-id"}, "smoke-user-id")):
		_fail("A career row owned by another account was accepted.")
		return
	if int(client.call("_compare_cloud_timestamps", "2026-12-14T00:00:00.200000Z", "2026-12-14T00:00:00.100000Z")) <= 0:
		_fail("Cloud timestamp comparison ignored sub-second ordering.")
		return
	if int(client.call("_compare_cloud_timestamps", "2026-12-14T00:00:00.100000Z", "2026-12-14T00:00:00.100000Z")) != 0:
		_fail("Identical cloud timestamps were not treated as equal.")
		return

	client._store_session({
		"access_token": "smoke-access-token",
		"refresh_token": "smoke-refresh-token",
		"user": {
			"id": "smoke-user-id",
			"email": "session-smoke@example.invalid"
		}
	})

	if not bool(client.call("is_authenticated")) or not bool(client.call("has_saved_session")):
		_fail("A successful sign-in did not persist a reusable device session.")
		return

	var saved_config := ConfigFile.new()
	if saved_config.load(AUTH_SESSION_PATH) != OK:
		_fail("The local authentication session file could not be reopened.")
		return
	if str(saved_config.get_value("auth", "refresh_token", "")) != "smoke-refresh-token":
		_fail("The refresh token was not written to the private device session file.")
		return
	if int(saved_config.get_value("auth", "session_started_at", 0)) <= 0:
		_fail("The seven-day device-session expiry timestamp was not saved.")
		return
	if str(saved_config.get_value("auth", "user_id", "")) != "smoke-user-id":
		_fail("The saved account identity metadata was not persisted.")
		return

	client.call("_clear_session")
	if bool(client.call("is_authenticated")) or bool(client.call("has_saved_session")):
		_fail("Signing out did not clear both the in-memory session and local saved token.")
		return

	_restore_existing_session()
	print("API_CLIENT_SESSION_SMOKE_TEST: PASS")
	client.queue_free()
	await process_frame
	quit()


func _backup_existing_session() -> void:
	_had_previous_session = FileAccess.file_exists(AUTH_SESSION_PATH)
	if not _had_previous_session:
		return
	var file := FileAccess.open(AUTH_SESSION_PATH, FileAccess.READ)
	if file == null:
		_had_previous_session = false
		return
	_previous_session_bytes = file.get_buffer(file.get_length())
	file.close()


func _restore_existing_session() -> void:
	if _had_previous_session:
		var file := FileAccess.open(AUTH_SESSION_PATH, FileAccess.WRITE)
		if file == null:
			push_error("The pre-existing device session backup could not be restored after the smoke test.")
			return
		file.store_buffer(_previous_session_bytes)
		file.flush()
		file.close()
	elif FileAccess.file_exists(AUTH_SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTH_SESSION_PATH))


func _fail(message: String) -> void:
	_restore_existing_session()
	push_error(message)
	print("API_CLIENT_SESSION_SMOKE_TEST: FAIL: " + message)
	quit(1)
