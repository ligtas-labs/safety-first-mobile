extends MarginContainer

const AUTH = "https://ep-small-glitter-aznvrcpt.neonauth.c-3.ap-southeast-1.aws.neon.tech/neondb/auth"
const CLIENT = "nWGkoMAYBcsoeQeZXrJhpJjfggxyErrl"
const API = "https://safety-first-api.michaelconstantino.dev"
const REDIRECT = "https://safety-first.michaelconstantino.dev/mobile/callback"
const Handoff = preload("res://scripts/browser_handoff.gd")
var flow := Handoff.new()
var panel := VBoxContainer.new()
var info: Label
var session: Dictionary = {}
var native_store
var callback_class
var activity
var busy := false
var next_check := 0

func _ready() -> void:
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.add_child(panel)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 16)
	if Engine.has_singleton("AndroidRuntime"):
		activity = Engine.get_singleton("AndroidRuntime").getActivity()
		var java = Engine.get_singleton("JavaClassWrapper")
		native_store = java.wrap("dev.ligtas.safetyfirst.auth.SessionStorage")
		callback_class = java.wrap("dev.ligtas.safetyfirst.auth.CallbackActivity")
		if native_store:
			var stored: String = native_store.load(activity)
			var saved = null if stored.is_empty() else JSON.parse_string(stored)
			if saved is Dictionary:
				session = saved
	show_login()
	if not session.get("refresh_token", "").is_empty():
		await resume_session()

func page(title: String, message: String) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 34)
	panel.add_child(heading)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = message
	panel.add_child(info)

func button(title: String, action: Callable) -> void:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 56
	item.pressed.connect(action)
	panel.add_child(item)

func show_login(message := "Create an account or sign in to continue.") -> void:
	page("Safety First", message)
	button("Create account or sign in", launch_browser)
	button("Recover account", func(): OS.shell_open("https://safety-first.michaelconstantino.dev/recover"))

func launch_browser() -> void:
	if busy: return
	if not native_store or not callback_class:
		info.text = "This build needs Android secure storage and App Link support."
		return
	var params := flow.begin()
	params.merge({"client_id": CLIENT, "redirect_uri": REDIRECT, "response_type": "code",
		"scope": "openid profile email offline_access", "resource": API})
	if OS.shell_open(AUTH + "/oauth2/authorize?" + HTTPClient.new().query_string_from_dict(params)) != OK:
		flow.cancel()
		info.text = "Unable to open the browser."
	else:
		info.text = "Complete sign-in in your browser, then return to Safety First."

func _process(_delta: float) -> void:
	if busy or not callback_class or Time.get_ticks_msec() < next_check: return
	next_check = Time.get_ticks_msec() + 400
	var link: String = callback_class.takeCallback()
	if link.is_empty(): return
	if link.get_slice("?", 0) != REDIRECT: return
	var query := {}
	for part in link.get_slice("?", 1).split("&"):
		var pair := part.split("=", true, 1)
		if pair.size() == 2: query[pair[0]] = pair[1].uri_decode()
	var request := flow.exchange(query.get("state",""), query.get("code",""))
	if request.is_empty():
		info.text = "Sign-in was canceled or expired. Start again."
		return
	request.merge({"grant_type":"authorization_code", "redirect_uri":REDIRECT})
	busy = true
	if await tokens(request, true): await profile()
	busy = false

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
	return {"status":reply[1], "data":JSON.parse_string(reply[3].get_string_from_utf8())}

func persist() -> bool:
	var saved := session.duplicate()
	saved.erase("access_token")
	return native_store != null and native_store.save(activity, JSON.stringify(saved))

func tokens(params: Dictionary, new_login: bool) -> bool:
	params.merge({"client_id":CLIENT, "resource":API})
	var reply := await send(AUTH + "/oauth2/token", ["Content-Type: application/x-www-form-urlencoded"],
		HTTPClient.METHOD_POST, HTTPClient.new().query_string_from_dict(params))
	if reply.status != 200 or not reply.data is Dictionary or not reply.data.has("access_token"):
		if not new_login and reply.status == 0 and session.has("student_id"):
			offline()
		else:
			show_login("Reconnect and sign in again. Saved attempts stay on this device.")
		return false
	if new_login:
		session.clear()
	session.access_token = reply.data.access_token
	if reply.data.has("refresh_token"): session.refresh_token = reply.data.refresh_token
	if not persist():
		session.clear()
		show_login("Secure storage is unavailable. Please sign in again.")
		return false
	return true

func resume_session() -> void:
	if busy: return
	busy = true
	if await tokens({"grant_type":"refresh_token", "refresh_token":session.refresh_token}, false):
		await profile()
	busy = false

func api(path: String, method := HTTPClient.METHOD_GET, data := {}) -> Dictionary:
	return await send(API + "/api/" + path, ["Authorization: Bearer " + str(session.get("access_token","")),
		"Content-Type: application/json"], method, "" if data.is_empty() else JSON.stringify(data))

func profile() -> void:
	var result := await api("account")
	if result.status == 0 and session.has("student_id"):
		offline()
		return
	if result.status != 200 or not result.data is Dictionary:
		show_login("Could not confirm your account. Reconnect and sign in again.")
		return
	var user: Dictionary = result.data
	if user.get("role", "") == "teacher":
		sign_out()
		info.text = "Teacher accounts use the web dashboard."
	elif user.get("status","") != "active":
		await choose_org()
	elif user.get("role","") == "student":
		session.student_id = user.id
		if not persist():
			sign_out()
			return
		page("Student account", str(user.displayName) + " · " + str(user.organization.name))
		var code := LineEdit.new()
		code.placeholder_text = "Class code"
		panel.add_child(code)
		button("Request class access", func():
			if busy: return
			busy = true
			var reply := await api("classes/join", HTTPClient.METHOD_POST, {"code":code.text})
			info.text = "Enrollment: " + str(reply.data.status) if reply.status == 200 else "Could not join. Check your code and connection."
			busy = false)
		button("Sign out", sign_out)

func choose_org() -> void:
	var result := await api("account/organizations")
	if result.status != 200 or not result.data is Array:
		show_login("Unable to load organizations. Reconnect and sign in again.")
		return
	page("Choose your organization", "Select the organization you belong to.")
	var name_input := LineEdit.new()
	name_input.placeholder_text = "Display name"
	panel.add_child(name_input)
	var picker := OptionButton.new()
	panel.add_child(picker)
	for org in result.data:
		picker.add_item(str(org.name) + " - " + str(org.description))
		picker.set_item_metadata(picker.item_count-1, org.id)
	button("Join organization", func():
		if busy or picker.selected < 0 or name_input.text.strip_edges().is_empty(): return
		busy = true
		var reply := await api("account/student", HTTPClient.METHOD_POST, {"organizationId":picker.get_item_metadata(picker.selected),"displayName":name_input.text})
		if reply.status == 200: await profile()
		else: info.text = "Unable to complete onboarding. Check your connection and retry."
		busy = false)
	button("Sign out", sign_out)

func offline() -> void:
	page("Offline practice", "Your account was confirmed on this device. Uploads are paused. No downloaded cases are available.")
	button("Reconnect", resume_session)
	button("Sign out", sign_out)

func sign_out() -> void:
	flow.cancel()
	if native_store and not native_store.clear(activity):
		page("Sign-out incomplete", "Secure storage could not be cleared.")
		button("Retry sign-out", sign_out)
		return
	var refresh: String = session.get("refresh_token","")
	session.clear()
	show_login()
	if not refresh.is_empty():
		await send(AUTH + "/oauth2/revoke", ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, HTTPClient.new().query_string_from_dict({"token":refresh,"client_id":CLIENT,"token_type_hint":"refresh_token"}))
