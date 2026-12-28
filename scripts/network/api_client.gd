extends Node

signal career_save_failed(message: String)

const API_BASE_URL := "https://api-godot.go.altare.global/api"
const API_HEALTH_URL := "https://api-godot.go.altare.global/health"
const AUTH_SESSION_PATH := "user://digitalworld_auth.cfg"
const REQUEST_TIMEOUT_SECONDS := 25.0
const SESSION_RESTORE_TIMEOUT_SECONDS := 90.0
const SESSION_RESTORE_ATTEMPTS := 2
const SESSION_RESTORE_RETRY_DELAY_SECONDS := 1.5
const GOOGLE_AUTH_TIMEOUT_SECONDS := 180.0
const SESSION_MAX_AGE_SECONDS := 7 * 24 * 60 * 60
const CAREER_SAVE_TIMEOUT_SECONDS := 120.0
const CAREER_SAVE_ATTEMPTS := 4
const CAREER_SAVE_RETRY_DELAYS_SECONDS: Array[float] = [5.0, 15.0, 30.0]
const CAREER_SAVE_OFFLINE_RETRY_SECONDS := 30.0
const PUBLIC_INTERNET_CHECK_URL := "https://www.google.com/generate_204"
const NETWORK_DIAGNOSTIC_HISTORY_LIMIT := 12

var access_token := ""
var refresh_token := ""
var user_id := ""
var user_email := ""
var career_id := ""
var session_started_at := 0
var last_restore_transient_failure := false
var career_cache_read_only := false
var offline_session_available := false
var last_public_internet_check: Dictionary = {"state": "NOT TESTED", "ok": false}
var last_service_connection_check: Dictionary = {"state": "NOT TESTED", "ok": false}
var last_session_refresh_diagnostic: Dictionary = {"state": "NOT TESTED", "ok": false}
var last_career_fetch_diagnostic: Dictionary = {"state": "NOT TESTED", "ok": false}
var recent_network_diagnostics: Array[Dictionary] = []

var _save_worker_running := false
var _save_pending := false
var _pending_career_snapshot: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_authenticated() -> bool:
	return not access_token.is_empty() and not user_id.is_empty()


func has_saved_session() -> bool:
	var config := ConfigFile.new()
	if config.load(AUTH_SESSION_PATH) != OK:
		return false
	return not str(config.get_value("auth", "refresh_token", "")).is_empty()


func check_service_connection(timeout_seconds: float = 60.0) -> Dictionary:
	# This checks the Digital World API specifically, not whether the device
	# can reach the wider Internet. The separate public probe makes that clear.
	var started_at_ms := Time.get_ticks_msec()
	var request := HTTPRequest.new()
	request.timeout = clampf(timeout_seconds, 1.0, 75.0)
	request.body_size_limit = 32 * 1024
	add_child(request)
	var request_error := request.request(
		API_HEALTH_URL,
		PackedStringArray(["Accept: application/json"]),
		HTTPClient.METHOD_GET
	)
	if request_error != OK:
		request.queue_free()
		var start_failure := {
			"state": "FAILED",
			"ok": false,
			"status": 0,
			"network_result": -1,
			"request_start_error": request_error,
			"duration_ms": maxi(0, Time.get_ticks_msec() - started_at_ms),
			"error": "The Digital World server health check could not be started (Godot error %d)." % request_error
		}
		last_service_connection_check = start_failure
		_record_network_diagnostic("/health", "GET", false, 0, -1, int(start_failure["duration_ms"]), str(start_failure["error"]))
		push_warning("[DigitalWorld] Health check could not start (Godot error %d)." % request_error)
		return last_service_connection_check.duplicate(true)

	var completed: Array = await request.request_completed
	request.queue_free()
	var result_code := int(completed[0])
	var response_code := int(completed[1])
	var duration_ms := maxi(0, Time.get_ticks_msec() - started_at_ms)
	var is_ok := result_code == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300
	last_service_connection_check = {
		"state": "PASS" if is_ok else "FAILED",
		"ok": is_ok,
		"status": response_code,
		"network_result": result_code,
		"duration_ms": duration_ms,
		"error": "" if is_ok else "The Digital World health endpoint did not respond successfully."
	}
	_record_network_diagnostic("/health", "GET", is_ok, response_code, result_code, duration_ms, str(last_service_connection_check["error"]))
	if not is_ok:
		push_warning("[DigitalWorld] Health check failed (network result %d, HTTP %d)." % [result_code, response_code])
		return last_service_connection_check.duplicate(true)
	print("[DigitalWorld] Health check succeeded (HTTP %d)." % response_code)
	return last_service_connection_check.duplicate(true)


func check_public_internet_connection(timeout_seconds: float = 10.0) -> Dictionary:
	# This independent HTTPS probe helps distinguish general Internet access
	# from an unavailable Digital World API. It never changes account state.
	var started_at_ms := Time.get_ticks_msec()
	var request := HTTPRequest.new()
	request.timeout = clampf(timeout_seconds, 1.0, 20.0)
	request.body_size_limit = 1024
	add_child(request)
	var request_error := request.request(
		PUBLIC_INTERNET_CHECK_URL,
		PackedStringArray(["Accept: */*"]),
		HTTPClient.METHOD_GET
	)
	if request_error != OK:
		request.queue_free()
		last_public_internet_check = {
			"state": "FAILED",
			"ok": false,
			"status": 0,
			"network_result": -1,
			"duration_ms": maxi(0, Time.get_ticks_msec() - started_at_ms),
			"error": "The public Internet probe could not start (Godot error %d)." % request_error
		}
		_record_network_diagnostic("google.com/generate_204", "GET", false, 0, -1, int(last_public_internet_check["duration_ms"]), str(last_public_internet_check["error"]))
		return last_public_internet_check.duplicate(true)

	var completed: Array = await request.request_completed
	request.queue_free()
	var result_code := int(completed[0])
	var response_code := int(completed[1])
	var duration_ms := maxi(0, Time.get_ticks_msec() - started_at_ms)
	var is_ok := result_code == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300
	last_public_internet_check = {
		"state": "PASS" if is_ok else "FAILED",
		"ok": is_ok,
		"status": response_code,
		"network_result": result_code,
		"duration_ms": duration_ms,
		"error": "" if is_ok else "The independent public HTTPS probe did not complete successfully."
	}
	_record_network_diagnostic("google.com/generate_204", "GET", is_ok, response_code, result_code, duration_ms, str(last_public_internet_check["error"]))
	return last_public_internet_check.duplicate(true)


func get_network_diagnostics() -> Dictionary:
	return {
		"public_internet": last_public_internet_check.duplicate(true),
		"digital_world_api": last_service_connection_check.duplicate(true),
		"session_refresh": last_session_refresh_diagnostic.duplicate(true),
		"career_fetch": last_career_fetch_diagnostic.duplicate(true),
		"recent_requests": recent_network_diagnostics.duplicate(true),
		"api_host": "api-godot.go.altare.global"
	}


func _http_method_name(method: int) -> String:
	match method:
		HTTPClient.METHOD_GET:
			return "GET"
		HTTPClient.METHOD_POST:
			return "POST"
		HTTPClient.METHOD_PUT:
			return "PUT"
		HTTPClient.METHOD_DELETE:
			return "DELETE"
		_:
			return str(method)


func _record_network_diagnostic(
	endpoint: String,
	method: String,
	ok: bool,
	http_status: int,
	network_result: int,
	duration_ms: int,
	error_text: String
) -> void:
	var record := {
		"time": Time.get_datetime_string_from_system(),
		"endpoint": endpoint,
		"method": method,
		"ok": ok,
		"http_status": http_status,
		"network_result": network_result,
		"duration_ms": duration_ms,
		"error": error_text.substr(0, 360)
	}
	recent_network_diagnostics.append(record)
	while recent_network_diagnostics.size() > NETWORK_DIAGNOSTIC_HISTORY_LIMIT:
		recent_network_diagnostics.pop_front()
	print("[DigitalWorld][Network] %s %s | HTTP %d | network %d | %d ms%s" % [
		method, endpoint, http_status, network_result, duration_ms,
		(" | " + error_text.substr(0, 180)) if not error_text.is_empty() else ""
	])


func restore_session() -> bool:
	last_restore_transient_failure = false
	offline_session_available = false
	career_cache_read_only = false
	last_session_refresh_diagnostic = {"state": "CHECKING SAVED SESSION", "ok": false, "status": 0, "error": ""}
	var config := ConfigFile.new()
	if config.load(AUTH_SESSION_PATH) != OK:
		last_session_refresh_diagnostic = {"state": "NO SAVED SESSION FILE", "ok": false, "status": 0, "error": "No saved authentication session file was found."}
		return false
	refresh_token = str(config.get_value("auth", "refresh_token", ""))
	if refresh_token.is_empty():
		last_session_refresh_diagnostic = {"state": "NO SAVED REFRESH TOKEN", "ok": false, "status": 0, "error": "The local session file contains no refresh token."}
		return false
	session_started_at = int(config.get_value("auth", "session_started_at", 0))
	if session_started_at <= 0:
		# Existing installations created before the seven-day policy get a fresh window.
		session_started_at = int(Time.get_unix_time_from_system())
		config.set_value("auth", "session_started_at", session_started_at)
		var migration_save_error := config.save(AUTH_SESSION_PATH)
		if migration_save_error != OK:
			push_warning("The existing saved login expiry could not be updated on this device.")
	if int(Time.get_unix_time_from_system()) - session_started_at >= SESSION_MAX_AGE_SECONDS:
		last_session_refresh_diagnostic = {"state": "SESSION EXPIRED LOCALLY", "ok": false, "status": 0, "error": "This saved device session exceeded its seven-day lifetime."}
		_clear_session()
		return false

	# Render free services can sleep while idle. Give the first refresh enough time
	# to wake the API, then retry transient network/server failures without deleting
	# the device's saved refresh token. Only a rejected/expired token clears it.
	for attempt in range(SESSION_RESTORE_ATTEMPTS):
		var response: Dictionary = await _request_json(
			"/auth/refresh",
			HTTPClient.METHOD_POST,
			{"refresh_token": refresh_token},
			false,
			SESSION_RESTORE_TIMEOUT_SECONDS
		)
		var refresh_ok := bool(response.get("ok", false))
		last_session_refresh_diagnostic = {
			"state": "REFRESH RESPONSE RECEIVED" if refresh_ok else "REFRESH FAILED",
			"ok": refresh_ok,
			"status": int(response.get("status", 0)),
			"network_result": int(response.get("network_result", -1)),
			"attempt": attempt + 1,
			"error": str(response.get("error", ""))
		}
		if refresh_ok:
			_store_session(response.get("data", {}))
			if is_authenticated():
				last_session_refresh_diagnostic["state"] = "AUTHENTICATED"
				last_session_refresh_diagnostic["ok"] = true
				return true
			last_session_refresh_diagnostic["state"] = "INVALID SESSION RESPONSE"
			last_session_refresh_diagnostic["ok"] = false
			last_session_refresh_diagnostic["error"] = "The API responded, but did not provide a complete authenticated session."
			return false

		var status := int(response.get("status", 0))
		if _is_transient_api_failure(response):
			last_restore_transient_failure = true
		if status == 400 or status == 401 or status == 403:
			last_session_refresh_diagnostic["state"] = "SESSION REJECTED"
			_clear_session()
			return false
		if attempt + 1 < SESSION_RESTORE_ATTEMPTS and (status == 0 or status == 408 or status == 429 or status >= 500):
			await get_tree().create_timer(SESSION_RESTORE_RETRY_DELAY_SECONDS).timeout
			continue
		push_warning("Saved login is still on this device, but the API could not refresh it. No credentials were cleared.")
		return false
	push_warning("Saved login could not be refreshed after the retry limit. It remains stored on this device.")
	return false



func sign_up(email: String, password: String, full_name: String) -> Dictionary:
	var response: Dictionary = await _request_json(
		"/auth/signup",
		HTTPClient.METHOD_POST,
		{"email": email.strip_edges(), "password": password, "full_name": full_name.strip_edges()},
		false
	)
	if not bool(response.get("ok", false)):
		return response
	var payload: Dictionary = response.get("data", {})
	if payload.has("access_token") and payload.has("refresh_token"):
		_store_session(payload)
	else:
		response["confirmation_required"] = true
	return response


func sign_in(email: String, password: String) -> Dictionary:
	var response: Dictionary = await _request_json(
		"/auth/signin",
		HTTPClient.METHOD_POST,
		{"email": email.strip_edges(), "password": password},
		false
	)
	if bool(response.get("ok", false)):
		_store_session(response.get("data", {}))
		if not is_authenticated():
			return {"ok": false, "error": "Supabase did not return a valid sign-in session."}
	return response


func sign_out() -> void:
	if not access_token.is_empty():
		await _request_json("/auth/signout", HTTPClient.METHOD_POST, {}, true)
	_clear_session()


func google_authenticate(link_existing_account: bool = false) -> Dictionary:
	var start_path := "/auth/google/start"
	if link_existing_account:
		start_path = "/auth/google/link/start"
	var start_response: Dictionary = await _request_json(
		start_path,
		HTTPClient.METHOD_POST,
		{},
		link_existing_account
	)
	if not bool(start_response.get("ok", false)):
		return start_response

	var start_data: Dictionary = start_response.get("data", {})
	var flow_id := str(start_data.get("flow_id", ""))
	var authorization_url := str(start_data.get("authorization_url", ""))
	if flow_id.is_empty() or authorization_url.is_empty():
		return {"ok": false, "error": "The server returned an incomplete Google authorization request."}

	var open_error := OS.shell_open(authorization_url)
	if open_error != OK:
		return {"ok": false, "error": "The Google sign-in page could not be opened on this device."}

	var deadline := Time.get_ticks_msec() + int(GOOGLE_AUTH_TIMEOUT_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(1.0).timeout
		var poll_response: Dictionary = await _request_json(
			"/auth/google/result/" + flow_id.uri_encode(),
			HTTPClient.METHOD_GET,
			{},
			false
		)
		if not bool(poll_response.get("ok", false)):
			return poll_response
		var result_data: Dictionary = poll_response.get("data", {})
		if str(result_data.get("status", "")) == "pending":
			continue
		if not bool(result_data.get("success", false)):
			return {"ok": false, "error": str(result_data.get("error", "Google authentication failed."))}
		if link_existing_account:
			return {"ok": true, "linked": bool(result_data.get("linked", false)), "data": result_data}
		_store_session(result_data)
		if not is_authenticated():
			return {"ok": false, "error": "Google completed, but the server did not return a valid account session."}
		return {"ok": true, "data": result_data}

	return {"ok": false, "error": "Google sign-in timed out. Please try again."}


func load_career() -> Dictionary:
	if not is_authenticated():
		last_career_fetch_diagnostic = {"state": "NOT AUTHENTICATED", "ok": false, "source": "none", "status": 0, "error": "Sign in before loading a career."}
		return {"ok": false, "error": "Sign in before loading a career."}

	var requested_user_id := user_id
	career_cache_read_only = false
	last_career_fetch_diagnostic = {"state": "FETCHING CLOUD CAREER", "ok": false, "source": "cloud", "status": 0, "error": ""}
	var cache := get_node_or_null("/root/SmartCache")
	var response: Dictionary = await _request_json("/careers/me", HTTPClient.METHOD_GET, {}, true)
	if not is_authenticated() or user_id != requested_user_id:
		last_career_fetch_diagnostic = {"state": "SESSION CHANGED DURING CAREER FETCH", "ok": false, "source": "cloud", "status": int(response.get("status", 0)), "error": "The authenticated account changed while the cloud career was loading."}
		return {"ok": false, "error": str(last_career_fetch_diagnostic["error"])}

	if not bool(response.get("ok", false)):
		return _load_cached_career_fallback(str(response.get("error", "The cloud career request failed.")), int(response.get("status", 0)), int(response.get("network_result", -1)))

	var wrapper_value: Variant = response.get("data", {})
	if not (wrapper_value is Dictionary):
		return _load_cached_career_fallback("The cloud career endpoint returned an invalid response envelope.", int(response.get("status", 0)), int(response.get("network_result", -1)))
	var wrapper: Dictionary = wrapper_value
	var rows_value: Variant = wrapper.get("data", null)
	if not (rows_value is Array):
		return _load_cached_career_fallback("The cloud career endpoint did not return a career row list.", int(response.get("status", 0)), int(response.get("network_result", -1)))
	var rows: Array = rows_value
	if rows.is_empty():
		career_id = ""
		if cache != null:
			cache.clear_account_cache(requested_user_id)
		last_career_fetch_diagnostic = {
			"state": "CLOUD REACHABLE — NO CAREER RECORD",
			"ok": true,
			"source": "cloud",
			"status": int(response.get("status", 0)),
			"error": "The API responded successfully but returned no career row for this account."
		}
		return response
	if rows.size() != 1 or not (rows[0] is Dictionary):
		return _load_cached_career_fallback("The cloud career endpoint returned an ambiguous career record.", int(response.get("status", 0)), int(response.get("network_result", -1)))

	var row: Dictionary = rows[0]
	if not _career_row_matches_session(row, requested_user_id):
		return _load_cached_career_fallback("The cloud career record did not match the authenticated account.", int(response.get("status", 0)), int(response.get("network_result", -1)))

	var fetched_career_id := str(row.get("id", "")).strip_edges()
	var remote_value: Variant = row.get("career_data", null)
	if fetched_career_id.is_empty() or not (remote_value is Dictionary) or remote_value.is_empty():
		return _load_cached_career_fallback("The cloud career record is missing its identifier or career data.", int(response.get("status", 0)), int(response.get("network_result", -1)))

	career_id = fetched_career_id
	var remote_updated_at := str(row.get("updated_at", ""))
	var cloud_snapshot := _build_cloud_career_snapshot(row, career_id)
	var chosen_snapshot := cloud_snapshot.duplicate(true)
	var read_only_reason := ""

	if cache != null:
		var pending: Dictionary = cache.load_pending_career_save(requested_user_id, career_id)
		if not pending.is_empty():
			var pending_value: Variant = pending.get("snapshot", {})
			var base_updated_at := str(pending.get("base_remote_updated_at", ""))
			if not (pending_value is Dictionary) or pending_value.is_empty():
				career_cache_read_only = true
				read_only_reason = "A queued local save is incomplete and has been preserved for recovery."
			elif remote_updated_at.is_empty() or base_updated_at.is_empty():
				career_cache_read_only = true
				read_only_reason = "Cloud version metadata is unavailable; the queued local save has been preserved."
				chosen_snapshot = pending_value.duplicate(true)
			else:
				var timestamp_order := _compare_cloud_timestamps(remote_updated_at, base_updated_at)
				if timestamp_order > 0:
					# The cloud changed after this local save was queued: cloud wins.
					cache.clear_pending_career_save(requested_user_id, career_id)
				elif timestamp_order < 0:
					# Do not overwrite a newer queued base with an older cloud read.
					career_cache_read_only = true
					read_only_reason = "The cloud record is older than the queued save's base version; synchronization is not yet confirmed."
					chosen_snapshot = pending_value.duplicate(true)
				elif pending_value == cloud_snapshot:
					# The cloud save completed before the outbox could be cleared.
					cache.clear_pending_career_save(requested_user_id, career_id)
				else:
					# The cloud row still matches the precise base version for this
					# outbox item. Replay once, then verify with a fresh GET.
					var replay_result: Dictionary = await _replay_pending_career_save(requested_user_id, career_id, pending_value)
					if bool(replay_result.get("ok", false)):
						row = replay_result["row"]
						cloud_snapshot = replay_result["snapshot"]
						chosen_snapshot = cloud_snapshot.duplicate(true)
						remote_updated_at = str(row.get("updated_at", ""))
						cache.clear_pending_career_save(requested_user_id, career_id)
						career_cache_read_only = false
					else:
						career_cache_read_only = true
						read_only_reason = str(replay_result.get("error", "The queued save could not be verified on the cloud."))
						chosen_snapshot = pending_value.duplicate(true)

		cache.store_career_snapshot(requested_user_id, career_id, chosen_snapshot, remote_updated_at)
		row["career_data"] = chosen_snapshot.duplicate(true)
		rows[0] = row
		wrapper["data"] = rows
		response["data"] = wrapper

	last_career_fetch_diagnostic = {
		"state": "CLOUD CAREER LOADED READ-ONLY" if career_cache_read_only else "CLOUD CAREER VERIFIED",
		"ok": true,
		"source": "cloud",
		"read_only": career_cache_read_only,
		"status": int(response.get("status", 0)),
		"error": read_only_reason
	}
	return response


func _career_row_matches_session(row: Dictionary, expected_user_id: String) -> bool:
	if expected_user_id.is_empty():
		return false
	for owner_field in ["user_id", "owner_id"]:
		if row.has(owner_field) and str(row.get(owner_field, "")).strip_edges() != expected_user_id:
			return false
	# The request uses the authenticated bearer token against /careers/me.
	# If the server omits owner metadata from its projection, that route is
	# the ownership boundary; any explicit owner value must match this user.
	return true


func _build_cloud_career_snapshot(row: Dictionary, requested_career_id: String) -> Dictionary:
	var remote_value: Variant = row.get("career_data", {})
	if not (remote_value is Dictionary):
		return {}
	var snapshot: Dictionary = remote_value.duplicate(true)
	snapshot["full_name"] = str(row.get("founder_name", snapshot.get("full_name", "")))
	snapshot["company_name"] = str(row.get("company_name", snapshot.get("company_name", "")))
	snapshot["logo_id"] = int(row.get("insignia_id", snapshot.get("logo_id", 1)))
	snapshot["career_id"] = requested_career_id
	return snapshot


func _load_cached_career_fallback(cloud_error: String, status: int, network_result: int) -> Dictionary:
	var cached_response := load_cached_career_snapshot()
	if bool(cached_response.get("ok", false)):
		cached_response["cloud_fallback_reason"] = cloud_error
		cached_response["cloud_http_status"] = status
		cached_response["cloud_network_result"] = network_result
		last_career_fetch_diagnostic = {
			"state": "DEVICE CACHE FALLBACK",
			"ok": false,
			"source": "device cache",
			"read_only": true,
			"status": status,
			"network_result": network_result,
			"error": cloud_error
		}
		return cached_response
	last_career_fetch_diagnostic = {
		"state": "CLOUD CAREER UNAVAILABLE",
		"ok": false,
		"source": "cloud",
		"status": status,
		"network_result": network_result,
		"error": cloud_error
	}
	return {"ok": false, "status": status, "network_result": network_result, "error": cloud_error}


func _replay_pending_career_save(expected_user_id: String, expected_career_id: String, snapshot: Dictionary) -> Dictionary:
	if not is_authenticated() or user_id != expected_user_id or snapshot.is_empty():
		return {"ok": false, "error": "The authenticated session changed before the queued save could be synchronized."}
	var save_response: Dictionary = await _request_json(
		"/careers/me",
		HTTPClient.METHOD_PUT,
		{
			"founder_name": str(snapshot.get("full_name", "")),
			"company_name": str(snapshot.get("company_name", "")),
			"insignia_id": int(snapshot.get("logo_id", 1)),
			"career_data": snapshot
		},
		true,
		CAREER_SAVE_TIMEOUT_SECONDS
	)
	if not bool(save_response.get("ok", false)):
		return {"ok": false, "error": str(save_response.get("error", "The queued career save could not be uploaded."))}
	if not is_authenticated() or user_id != expected_user_id:
		return {"ok": false, "error": "The authenticated session changed while the queued career save was uploading."}

	var verify_response: Dictionary = await _request_json("/careers/me", HTTPClient.METHOD_GET, {}, true)
	if not bool(verify_response.get("ok", false)):
		return {"ok": false, "error": "The queued save was sent, but its cloud result could not be verified yet."}
	if not is_authenticated() or user_id != expected_user_id:
		return {"ok": false, "error": "The authenticated session changed while the queued save was being verified."}
	var verify_wrapper_value: Variant = verify_response.get("data", {})
	if not (verify_wrapper_value is Dictionary):
		return {"ok": false, "error": "The queued save verification returned an invalid response."}
	var verify_rows_value: Variant = verify_wrapper_value.get("data", [])
	if not (verify_rows_value is Array) or verify_rows_value.size() != 1 or not (verify_rows_value[0] is Dictionary):
		return {"ok": false, "error": "The queued save verification did not return one career record."}
	var verified_row: Dictionary = verify_rows_value[0]
	if not _career_row_matches_session(verified_row, expected_user_id) or str(verified_row.get("id", "")) != expected_career_id:
		return {"ok": false, "error": "The verified cloud career does not match this account and career."}
	var verified_snapshot := _build_cloud_career_snapshot(verified_row, expected_career_id)
	if verified_snapshot != snapshot:
		return {"ok": false, "error": "The cloud response did not confirm the queued career data exactly."}
	return {"ok": true, "row": verified_row, "snapshot": verified_snapshot}


func _compare_cloud_timestamps(left: String, right: String) -> int:
	if left.is_empty() or right.is_empty():
		return 0
	var left_seconds := _parse_cloud_timestamp(left)
	var right_seconds := _parse_cloud_timestamp(right)
	if left_seconds != right_seconds:
		return 1 if left_seconds > right_seconds else -1
	var left_fraction := _parse_cloud_timestamp_fraction(left)
	var right_fraction := _parse_cloud_timestamp_fraction(right)
	if left_fraction == right_fraction:
		return 0
	return 1 if left_fraction > right_fraction else -1


func _parse_cloud_timestamp_fraction(value: String) -> int:
	var decimal_index := value.find(".", 19)
	if decimal_index < 0:
		return 0
	var suffix_index := value.length()
	for marker in ["Z", "+", "-"]:
		var marker_index := value.find(marker, decimal_index + 1)
		if marker_index >= 0:
			suffix_index = mini(suffix_index, marker_index)
	var fraction := value.substr(decimal_index + 1, suffix_index - decimal_index - 1).left(6)
	if fraction.is_empty() or not fraction.is_valid_int():
		return 0
	while fraction.length() < 6:
		fraction += "0"
	return int(fraction)


func restore_offline_identity() -> bool:
	# Restore local identity metadata only; never fabricate an access token.
	var config := ConfigFile.new()
	if config.load(AUTH_SESSION_PATH) != OK:
		return false
	var saved_refresh_token := str(config.get_value("auth", "refresh_token", ""))
	var saved_user_id := str(config.get_value("auth", "user_id", ""))
	if saved_refresh_token.is_empty() or saved_user_id.is_empty():
		return false
	var saved_started_at := int(config.get_value("auth", "session_started_at", 0))
	if saved_started_at <= 0 or int(Time.get_unix_time_from_system()) - saved_started_at >= SESSION_MAX_AGE_SECONDS:
		_clear_session()
		return false
	access_token = ""
	refresh_token = saved_refresh_token
	user_id = saved_user_id
	user_email = str(config.get_value("auth", "email", ""))
	session_started_at = saved_started_at
	offline_session_available = true
	career_cache_read_only = true
	return true


func _parse_cloud_timestamp(value: String) -> int:
	# Cloud timestamps are UTC ISO strings (with either Z or +00:00). Parsing
	# only the date-time portion avoids Godot rejecting the timezone suffix.
	if value.length() < 19:
		return 0
	return int(Time.get_unix_time_from_datetime_string(value.substr(0, 19)))


func load_cached_career_snapshot() -> Dictionary:
	var cache := get_node_or_null("/root/SmartCache")
	if cache == null or user_id.is_empty():
		return {"ok": false, "error": "No local career cache is available."}
	var cached: Dictionary = cache.load_career_snapshot(user_id)
	var cached_id := str(cached.get("career_id", ""))
	var snapshot_value: Variant = cached.get("snapshot", {})
	if cached_id.is_empty() or not (snapshot_value is Dictionary):
		return {"ok": false, "error": "No recent verified career snapshot is available."}
	var pending: Dictionary = cache.load_pending_career_save(user_id, cached_id)
	if not pending.is_empty() and pending.get("snapshot", {}) is Dictionary:
		snapshot_value = pending["snapshot"]
	career_id = cached_id
	career_cache_read_only = true
	last_career_fetch_diagnostic = {
		"state": "DEVICE CACHE LOADED — NOT CLOUD VERIFIED",
		"ok": false,
		"source": "device cache",
		"read_only": true,
		"status": 0,
		"error": "A saved local snapshot was opened because no successful cloud career response was confirmed in this session."
	}
	return {
		"ok": true,
		"from_cache": true,
		"warning": "Recent verified career recovered read-only until cloud synchronization returns.",
		"data": {"data": [{
			"id": cached_id,
			"founder_name": str(snapshot_value.get("full_name", "")),
			"company_name": str(snapshot_value.get("company_name", "")),
			"insignia_id": int(snapshot_value.get("logo_id", 1)),
			"career_data": snapshot_value.duplicate(true)
		}]}
	}


func create_career(snapshot: Dictionary) -> Dictionary:
	if not is_authenticated():
		return {"ok": false, "error": "Sign in before creating a career."}
	career_cache_read_only = false
	var founder_name := str(snapshot.get("full_name", "")).strip_edges()
	var company_name := str(snapshot.get("company_name", "")).strip_edges()
	var insignia_id := int(snapshot.get("logo_id", 1))
	var response: Dictionary = await _request_json(
		"/careers",
		HTTPClient.METHOD_POST,
		{"founder_name": founder_name, "company_name": company_name, "insignia_id": insignia_id, "career_data": snapshot},
		true
	)
	if bool(response.get("ok", false)):
		var wrapper: Dictionary = response.get("data", {})
		var rows: Variant = wrapper.get("data", [])
		var remote_updated_at := ""
		if rows is Array and not rows.is_empty() and rows[0] is Dictionary:
			career_id = str(rows[0].get("id", ""))
			remote_updated_at = str(rows[0].get("updated_at", ""))
		if career_id.is_empty():
			return {"ok": false, "error": "The server saved no career record. Please try again."}
		var cache := get_node_or_null("/root/SmartCache")
		if cache != null:
			cache.store_career_snapshot(user_id, career_id, snapshot, remote_updated_at)
	return response


func delete_career() -> Dictionary:
	if not is_authenticated():
		return {"ok": false, "error": "Sign in before deleting a career."}
	var response: Dictionary = await _request_json("/careers/me", HTTPClient.METHOD_DELETE, {}, true)
	if bool(response.get("ok", false)):
		var cache := get_node_or_null("/root/SmartCache")
		if cache != null:
			cache.clear_account_cache(user_id)
		career_id = ""
		career_cache_read_only = false
		_pending_career_snapshot.clear()
		_save_pending = false
	return response


func queue_career_save(snapshot: Dictionary) -> bool:
	if not is_authenticated() or career_id.is_empty() or career_cache_read_only:
		return false
	var cache := get_node_or_null("/root/SmartCache")
	if cache == null:
		return false
	var cached_career: Dictionary = cache.load_career_snapshot(user_id)
	var base_remote_updated_at := str(cached_career.get("remote_updated_at", ""))
	if not bool(cache.store_pending_career_save(user_id, career_id, snapshot, base_remote_updated_at)):
		push_warning("[DigitalWorld] Career save was not queued because the durable local outbox could not be written.")
		return false
	_pending_career_snapshot = snapshot.duplicate(true)
	_save_pending = true
	cache.store_career_snapshot(user_id, career_id, snapshot, base_remote_updated_at)
	if not _save_worker_running:
		_save_worker_running = true
		_flush_career_saves()
	return true


func _flush_career_saves() -> void:
	while _save_pending:
		_save_pending = false
		var snapshot := _pending_career_snapshot.duplicate(true)
		var response: Dictionary = {}
		var saved := false
		var superseded := false
		for attempt in range(CAREER_SAVE_ATTEMPTS):
			response = await _request_json(
				"/careers/me",
				HTTPClient.METHOD_PUT,
				{
					"founder_name": str(snapshot.get("full_name", "")),
					"company_name": str(snapshot.get("company_name", "")),
					"insignia_id": int(snapshot.get("logo_id", 1)),
					"career_data": snapshot
				},
				true,
				CAREER_SAVE_TIMEOUT_SECONDS
			)
			if bool(response.get("ok", false)):
				saved = true
				break
			# A newer complete snapshot always takes priority over the failed one.
			if _save_pending:
				superseded = true
				break
			if not _is_transient_api_failure(response):
				break
			push_warning("[DigitalWorld] Cloud save attempt %d/%d failed (HTTP %d, network result %d); retrying with a longer backoff." % [
				attempt + 1,
				CAREER_SAVE_ATTEMPTS,
				int(response.get("status", 0)),
				int(response.get("network_result", -1))
			])
			if attempt + 1 < CAREER_SAVE_ATTEMPTS:
				var delay_index := mini(attempt, CAREER_SAVE_RETRY_DELAYS_SECONDS.size() - 1)
				await get_tree().create_timer(CAREER_SAVE_RETRY_DELAYS_SECONDS[delay_index]).timeout
				if _save_pending:
					superseded = true
					break

		if saved and not _save_pending:
			var cache := get_node_or_null("/root/SmartCache")
			if cache != null:
				var saved_updated_at := ""
				var wrapper: Variant = response.get("data", {})
				if wrapper is Dictionary:
					var rows: Variant = wrapper.get("data", [])
					if rows is Array and not rows.is_empty() and rows[0] is Dictionary:
						saved_updated_at = str(rows[0].get("updated_at", ""))
				cache.clear_pending_career_save(user_id, career_id)
				cache.store_career_snapshot(user_id, career_id, snapshot, saved_updated_at)
		if saved or superseded or _save_pending:
			continue

		if _is_transient_api_failure(response):
			# Keep retrying the exact latest snapshot while offline/asleep. This
			# prevents a temporary Render cold start from dropping the only queued
			# cloud save. A newer snapshot can replace it during this wait.
			career_save_failed.emit(
				"The server is temporarily unreachable. Your latest career changes are queued and will retry automatically."
			)
			await get_tree().create_timer(CAREER_SAVE_OFFLINE_RETRY_SECONDS).timeout
			_save_pending = true
			continue

		career_save_failed.emit(str(response.get("error", "Cloud career save failed.")))
	_save_worker_running = false
	if _save_pending:
		_save_worker_running = true
		_flush_career_saves()


func _is_transient_api_failure(response: Dictionary) -> bool:
	var status := int(response.get("status", 0))
	return status == 0 or status == 408 or status == 425 or status == 429 or status >= 500


func _store_session(payload_value: Variant) -> void:
	if not (payload_value is Dictionary):
		return
	var payload: Dictionary = payload_value
	access_token = str(payload.get("access_token", access_token))
	refresh_token = str(payload.get("refresh_token", refresh_token))
	offline_session_available = false
	career_cache_read_only = false
	var user_value: Variant = payload.get("user", {})
	if user_value is Dictionary:
		user_id = str(user_value.get("id", user_id))
		user_email = str(user_value.get("email", user_email))
	if access_token.is_empty() or refresh_token.is_empty() or user_id.is_empty():
		return
	if session_started_at <= 0:
		session_started_at = int(Time.get_unix_time_from_system())
	var config := ConfigFile.new()
	config.set_value("auth", "refresh_token", refresh_token)
	config.set_value("auth", "session_started_at", session_started_at)
	config.set_value("auth", "user_id", user_id)
	config.set_value("auth", "email", user_email)
	var save_error := config.save(AUTH_SESSION_PATH)
	if save_error != OK:
		push_warning("The sign-in refresh token could not be saved on this device.")


func _clear_session() -> void:
	access_token = ""
	refresh_token = ""
	offline_session_available = false
	career_cache_read_only = false
	user_id = ""
	user_email = ""
	career_id = ""
	session_started_at = 0
	_save_pending = false
	_pending_career_snapshot.clear()
	if FileAccess.file_exists(AUTH_SESSION_PATH):
		var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTH_SESSION_PATH))
		if remove_error != OK:
			push_warning("The local authentication session could not be removed.")


func _request_json(
	path: String,
	method: int,
	payload: Dictionary = {},
	authenticated: bool = true,
	timeout_seconds: float = REQUEST_TIMEOUT_SECONDS
) -> Dictionary:
	var started_at_ms := Time.get_ticks_msec()
	var method_name := _http_method_name(method)
	var request := HTTPRequest.new()
	request.timeout = maxf(timeout_seconds, 1.0)
	request.body_size_limit = 8 * 1024 * 1024
	add_child(request)

	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if authenticated:
		if access_token.is_empty():
			request.queue_free()
			var missing_token := {"ok": false, "status": 0, "error": "Your session has expired. Please sign in again."}
			_record_network_diagnostic(path, method_name, false, 0, -1, maxi(0, Time.get_ticks_msec() - started_at_ms), str(missing_token["error"]))
			return missing_token
		headers.append("Authorization: Bearer " + access_token)

	var body := "" if method == HTTPClient.METHOD_GET or method == HTTPClient.METHOD_DELETE else JSON.stringify(payload)
	var request_error := request.request(API_BASE_URL + path, headers, method, body)
	if request_error != OK:
		request.queue_free()
		var start_failure := {
			"ok": false,
			"status": 0,
			"network_result": -1,
			"request_start_error": request_error,
			"error": "The request could not be started (Godot error %d). Check your internet connection." % request_error
		}
		_record_network_diagnostic(path, method_name, false, 0, -1, maxi(0, Time.get_ticks_msec() - started_at_ms), str(start_failure["error"]))
		return start_failure

	var completed: Array = await request.request_completed
	request.queue_free()
	var result_code := int(completed[0])
	var response_code := int(completed[1])
	var response_body: PackedByteArray = completed[3]
	var response_text := response_body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(response_text) if not response_text.is_empty() else {}
	var data: Dictionary = parsed if parsed is Dictionary else {"raw": response_text}
	var duration_ms := maxi(0, Time.get_ticks_msec() - started_at_ms)
	if result_code != HTTPRequest.RESULT_SUCCESS:
		var network_failure := {
			"ok": false,
			"status": response_code,
			"network_result": result_code,
			"error": "Could not reach the Digital World server (network result %d, HTTP %d). Check your connection and try again." % [result_code, response_code]
		}
		_record_network_diagnostic(path, method_name, false, response_code, result_code, duration_ms, str(network_failure["error"]))
		return network_failure
	if response_code < 200 or response_code >= 300:
		var message := str(data.get("message", data.get("error_description", "The server rejected the request.")))
		if data.get("message") is Array:
			message = "; ".join(PackedStringArray(data.get("message")))
		var http_failure := {
			"ok": false,
			"status": response_code,
			"network_result": result_code,
			"duration_ms": duration_ms,
			"error": message,
			"data": data
		}
		_record_network_diagnostic(path, method_name, false, response_code, result_code, duration_ms, message)
		return http_failure
	_record_network_diagnostic(path, method_name, true, response_code, result_code, duration_ms, "")
	return {"ok": true, "status": response_code, "network_result": result_code, "duration_ms": duration_ms, "data": data}

