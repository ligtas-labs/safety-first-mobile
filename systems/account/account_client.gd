extends Node

const Handoff = preload("res://systems/account/browser_handoff.gd")
const AccountCache = preload("res://systems/account/account_cache.gd")
const CLASS_RESOURCES := ["classes", "classes?archived=true"]
enum Result { OKAY, OFFLINE, SIGN_IN, STORAGE_ERROR }
var cache := AccountCache.new()
var flow := Handoff.new()
var config: Dictionary = {}
var session: Dictionary = {}
var native_store
var callback_class
var activity

func _ready() -> void:
	if Engine.has_singleton("AndroidRuntime"):
		activity = Engine.get_singleton("AndroidRuntime").getActivity()
		var java = Engine.get_singleton("JavaClassWrapper")
		native_store = java.wrap("dev.ligtas.safetyfirst.auth.SessionStorage")
		callback_class = java.wrap("dev.ligtas.safetyfirst.auth.CallbackActivity")
		if not callback_class or not native_store:
			return
		var settings = JSON.parse_string(callback_class.configuration())
		if not settings is Dictionary:
			return
		config = settings
		var stored: String = native_store.load(activity)
		var saved = null if stored.is_empty() else JSON.parse_string(stored)
		if saved is Dictionary and saved.get("environment") == config:
			session = saved

func has_saved_session() -> bool:
	return not session.get("refresh_token", "").is_empty()

func has_verified_student() -> bool:
	return session.has("student_id")

func remember_student(student_id: String) -> bool:
	if session.get("student_id") != student_id:
		cache.clear(cache_scope())
	session.student_id = student_id
	return persist()

func cache_scope() -> String:
	if config.is_empty() or not has_saved_session() or not has_verified_student(): return ""
	return JSON.stringify([config, session.student_id]).sha256_text()

func cache_profile(profile: Dictionary) -> void:
	if profile.get("id") == session.get("student_id") and profile.get("role") == "student" and profile.get("status") == "active":
		cache.write(cache_scope(), "account", profile)

func cached(resource: String) -> Variant:
	return cache.read(cache_scope(), resource)

func forget_verified_student() -> bool:
	cache.clear(cache_scope())
	if not has_verified_student(): return true
	session.erase("student_id")
	return persist()

func clear_cached_classes() -> void:
	cache.clear(cache_scope(), true)

func cache_classes(resource: String, payload: Array) -> void:
	if resource in CLASS_RESOURCES:
		cache.write(cache_scope(), resource, payload)

func cancel_login() -> void:
	flow.cancel()

func open_recovery() -> bool:
	return not config.is_empty() and OS.shell_open(config.web_origin + "/recover") == OK

func begin_login() -> bool:
	if config.is_empty(): return false
	var params := flow.begin()
	var original_session := session.duplicate(true)
	params.merge({"client_id": config.client_id, "redirect_uri": (config.web_origin + "/mobile/callback"), "response_type": "code",
		"scope": "openid profile email offline_access", "resource": config.api_origin})
	if OS.shell_open(config.auth_url + "/oauth2/authorize?" + HTTPClient.new().query_string_from_dict(params)) != OK:
		flow.cancel()
		return false
	return true

func take_callback() -> String:
	return callback_class.takeCallback() if callback_class and not config.is_empty() else ""

func exchange_callback(link: String) -> int:
	if link.get_slice("?", 0) != (config.web_origin + "/mobile/callback"): return Result.SIGN_IN
	var query := {}
	for part in link.get_slice("?", 1).split("&"):
		var pair := part.split("=", true, 1)
		if pair.size() == 2: query[pair[0]] = pair[1].uri_decode()
	var request := flow.exchange(query.get("state",""), query.get("code",""))
	if request.is_empty():
		return Result.SIGN_IN
	request.merge({"grant_type":"authorization_code", "redirect_uri":(config.web_origin + "/mobile/callback")})
	return await tokens(request, true)

func refresh() -> int:
	if not has_saved_session(): return Result.SIGN_IN
	return await tokens({"grant_type":"refresh_token", "refresh_token":session.refresh_token}, false)

func send(url: String, headers: PackedStringArray, method: HTTPClient.Method, body := "") -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 12
	http.max_redirects = 0
	if http.request(url, headers, method, body) != OK:
		http.queue_free()
		return {"status":0, "data":null}
	var reply: Array = await http.request_completed
	http.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS: return {"status":0,"data":null}
	var json := JSON.new()
	var response_body: String = reply[3].get_string_from_utf8()
	var data: Variant = json.data if json.parse(response_body) == OK else null
	var retry_after := 0
	for header: String in reply[2]:
		if header.to_lower().begins_with("retry-after:"):
			var value := header.split(":", true, 1)[1].strip_edges()
			if value.is_valid_int():
				retry_after = maxi(0, value.to_int())
	return {"status": reply[1], "data": data, "retry_after": retry_after}

func persist() -> bool:
	var saved := session.duplicate()
	saved.environment = config
	saved.erase("access_token")
	return native_store != null and native_store.save(activity, JSON.stringify(saved))

func tokens(params: Dictionary, new_login: bool) -> int:
	var original_session := session.duplicate(true)
	params.merge({"client_id":config.client_id, "resource":config.api_origin})
	var reply := await send(config.auth_url + "/oauth2/token", ["Content-Type: application/x-www-form-urlencoded"],
		HTTPClient.METHOD_POST, HTTPClient.new().query_string_from_dict(params))
	if not new_login and session != original_session:
		return Result.SIGN_IN
	if reply.status != 200 or not reply.data is Dictionary or not reply.data.has("access_token"):
		if not new_login and reply.status in [0, 500, 502, 503, 504] and has_verified_student():
			return Result.OFFLINE
		return Result.SIGN_IN
	if new_login:
		cache.clear(cache_scope())
		session.clear()
	session.access_token = reply.data.access_token
	if reply.data.has("refresh_token"): session.refresh_token = reply.data.refresh_token
	if not persist():
		session.clear()
		return Result.STORAGE_ERROR
	return Result.OKAY

func api(path: String, method := HTTPClient.METHOD_GET, data := {}) -> Dictionary:
	return await send(config.api_origin + "/api/" + path, ["Authorization: Bearer " + str(session.get("access_token","")),
		"Content-Type: application/json"], method, "" if data.is_empty() else JSON.stringify(data))

func clear_session(revoke_remote := true) -> bool:
	flow.cancel()
	if native_store and not native_store.clear(activity):
		return false
	var refresh_token: String = session.get("refresh_token", "")
	cache.clear(cache_scope())
	session.clear()
	if revoke_remote and not refresh_token.is_empty():
		revoke(refresh_token)
	return true

func revoke(refresh_token: String) -> void:
	await send(config.auth_url + "/oauth2/revoke", ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, HTTPClient.new().query_string_from_dict({"token":refresh_token,"client_id":config.client_id,"token_type_hint":"refresh_token"}))
