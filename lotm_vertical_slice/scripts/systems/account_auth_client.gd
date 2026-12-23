class_name AccountAuthClient
extends Node

## Godot 4.6 Player Account & Cloud Save Client Bridge for Vercel Auth Backend.
## Connects to https://taro-model.vercel.app/api/auth/* and /api/saves using
## Bearer tokens stored locally in user://account_session.json.
## Remains 100% offline-safe when unauthenticated or without internet.

signal auth_succeeded(user: Dictionary)
signal auth_failed(error_message: String)
signal signed_out
signal device_code_ready(code: String, verification_url: String)
signal cloud_save_synced(slot: int, updated_at: String)
signal cloud_save_loaded(slot: int, save_record: Dictionary)

const DEFAULT_API_BASE := "https://taro-model.vercel.app"
const SESSION_FILE_PATH := "user://account_session.json"

var api_base_url: String = DEFAULT_API_BASE
var session_token: String = ""
var current_user: Dictionary = {}
var active_device_code: String = ""
var _http: HTTPRequest = null
var _poll_timer: Timer = null
var _pending_op: String = ""
var _pending_slot: int = 1


func _ready() -> void:
	load_local_session()


func is_signed_in() -> bool:
	return not session_token.is_empty() and not current_user.is_empty()


func get_display_name() -> String:
	return String(current_user.get("username", "Offline Adventurer"))


func get_auth_headers() -> PackedStringArray:
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not session_token.is_empty():
		headers.append("Authorization: Bearer " + session_token)
	return headers


func _ensure_http() -> HTTPRequest:
	if _http == null or not is_instance_valid(_http):
		_http = HTTPRequest.new()
		_http.name = "AccountHTTPRequest"
		_http.timeout = 12.0
		_http.request_completed.connect(_on_request_completed)
		add_child(_http)
	return _http


func _ensure_poll_timer() -> Timer:
	if _poll_timer == null or not is_instance_valid(_poll_timer):
		_poll_timer = Timer.new()
		_poll_timer.name = "DevicePollTimer"
		_poll_timer.wait_time = 3.0
		_poll_timer.one_shot = false
		_poll_timer.timeout.connect(_poll_device_status)
		add_child(_poll_timer)
	return _poll_timer


func begin_device_sign_in() -> Error:
	cancel_device_sign_in()
	_pending_op = "device_start"
	return _ensure_http().request(api_base_url + "/api/auth/device/start", get_auth_headers(), HTTPClient.METHOD_POST, "{}")


func cancel_device_sign_in() -> void:
	active_device_code = ""
	if _poll_timer != null and is_instance_valid(_poll_timer):
		_poll_timer.stop()


func _poll_device_status() -> void:
	if active_device_code.is_empty():
		cancel_device_sign_in()
		return
	if _http != null and _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_pending_op = "device_poll"
	_ensure_http().request(
		"%s/api/auth/device/poll?code=%s" % [api_base_url, active_device_code.uri_encode()],
		get_auth_headers(),
		HTTPClient.METHOD_GET
	)


func register_account(username: String, email: String, password: String) -> Error:
	var body := JSON.stringify({"username": username.strip_edges(), "email": email.strip_edges(), "password": password})
	_pending_op = "register"
	return _ensure_http().request(api_base_url + "/api/auth/register", get_auth_headers(), HTTPClient.METHOD_POST, body)


func sign_in(email: String, password: String) -> Error:
	var body := JSON.stringify({"email": email.strip_edges(), "password": password})
	_pending_op = "login"
	return _ensure_http().request(api_base_url + "/api/auth/login", get_auth_headers(), HTTPClient.METHOD_POST, body)


func upload_cloud_save(slot: int, save_data: Dictionary, summary: Dictionary = {}) -> Error:
	if not is_signed_in():
		auth_failed.emit("Sign in required before uploading cloud saves.")
		return ERR_UNAUTHORIZED
	var clamped_slot: int = clampi(slot, 1, 3)
	_pending_op = "save_upload"
	_pending_slot = clamped_slot
	var body := JSON.stringify({
		"slot": clamped_slot,
		"gameVersion": String(ProjectSettings.get_setting("application/config/version", "1.8.1")),
		"summary": summary,
		"data": save_data,
	})
	return _ensure_http().request(api_base_url + "/api/saves", get_auth_headers(), HTTPClient.METHOD_POST, body)


func download_cloud_save(slot: int = 1) -> Error:
	if not is_signed_in():
		auth_failed.emit("Sign in required before downloading cloud saves.")
		return ERR_UNAUTHORIZED
	var clamped_slot: int = clampi(slot, 1, 3)
	_pending_op = "save_download"
	_pending_slot = clamped_slot
	return _ensure_http().request(
		"%s/api/saves?slot=%d" % [api_base_url, clamped_slot],
		get_auth_headers(),
		HTTPClient.METHOD_GET
	)


func sign_out_local() -> void:
	cancel_device_sign_in()
	session_token = ""
	current_user = {}
	if FileAccess.file_exists(SESSION_FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_FILE_PATH))
	signed_out.emit()


func save_local_session() -> bool:
	var f := FileAccess.open(SESSION_FILE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"token": session_token, "user": current_user}))
	f.close()
	return true


func load_local_session() -> bool:
	if not FileAccess.file_exists(SESSION_FILE_PATH):
		return false
	var f := FileAccess.open(SESSION_FILE_PATH, FileAccess.READ)
	if f == null:
		return false
	var raw := f.get_as_text()
	f.close()
	var parser := JSON.new()
	if parser.parse(raw) != OK or not (parser.data is Dictionary):
		return false
	var d: Dictionary = parser.data as Dictionary
	session_token = String(d.get("token", ""))
	if d.get("user") is Dictionary:
		current_user = (d["user"] as Dictionary).duplicate(true)
	return is_signed_in()


func apply_auth_response(status_code: int, payload: Dictionary) -> bool:
	if status_code >= 200 and status_code < 300 and payload.has("token") and payload.get("user") is Dictionary:
		cancel_device_sign_in()
		session_token = String(payload["token"])
		current_user = (payload["user"] as Dictionary).duplicate(true)
		save_local_session()
		auth_succeeded.emit(current_user)
		return true
	auth_failed.emit(String(payload.get("error", "Authentication failed (%d)" % status_code)))
	return false


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		auth_failed.emit("Network request failed (offline mode active).")
		return
	var text := body.get_string_from_utf8()
	var parser := JSON.new()
	var payload: Dictionary = {}
	if parser.parse(text) == OK and parser.data is Dictionary:
		payload = parser.data as Dictionary
	match _pending_op:
		"device_start":
			var code := String(payload.get("code", ""))
			var vurl := String(payload.get("verificationUrl", api_base_url + "/account"))
			if response_code >= 200 and response_code < 300 and not code.is_empty():
				active_device_code = code
				device_code_ready.emit(code, vurl)
				if DisplayServer.get_name() != "headless":
					OS.shell_open(vurl)
				_ensure_poll_timer().start()
			else:
				auth_failed.emit(String(payload.get("error", "Unable to start Google Sign-In.")))
		"device_poll":
			var st := String(payload.get("status", "pending"))
			if st == "approved":
				apply_auth_response(200, payload)
			elif st in ["expired", "not_found", "consumed"]:
				cancel_device_sign_in()
				auth_failed.emit("Sign-in code expired. Click Sign in with Google again.")
		"register", "login":
			apply_auth_response(response_code, payload)
		"save_upload":
			if response_code >= 200 and response_code < 300:
				cloud_save_synced.emit(_pending_slot, String(payload.get("updatedAt", "")))
			else:
				auth_failed.emit(String(payload.get("error", "Cloud save upload failed.")))
		"save_download":
			if response_code >= 200 and response_code < 300 and bool(payload.get("found", false)):
				cloud_save_loaded.emit(_pending_slot, payload.get("save", {}) as Dictionary)
			else:
				auth_failed.emit(String(payload.get("error", "No cloud save found for slot %d." % _pending_slot)))
