extends MarginContainer

const AUTH = "https://ep-small-glitter-aznvrcpt.neonauth.c-3.ap-southeast-1.aws.neon.tech/neondb/auth"
const CLIENT = "nWGkoMAYBcsoeQeZXrJhpJjfggxyErrl"
const API = "https://safety-first-api.michaelconstantino.dev"
const REDIRECT = "https://safety-first.michaelconstantino.dev/mobile/callback"
const AccountTheme = preload("res://scripts/student_account_theme.gd")
const Handoff = preload("res://scripts/browser_handoff.gd")
const SPLIT_WIDTH := 680.0
const TRANSIENT_ACCOUNT_STATUSES := [0, 502, 503, 504]
var flow := Handoff.new()
var feedback: PanelContainer
var feedback_text: Label
var keyboard_height := -1
var show_launch_art := false
var student_view := false
var account_tab_active := false
var student_profile: Dictionary = {}
var session: Dictionary = {}
var native_store
var callback_class
var activity
var busy := false
var next_check := 0
@onready var panel: VBoxContainer = %Form
@onready var scroll: ScrollContainer = %Scroll
@onready var workspace: PanelContainer = %Workspace
@onready var center: CenterContainer = %Center
@onready var brand_pane: PanelContainer = %BrandPane
@onready var compact_brand: PanelContainer = %CompactBrand
@onready var compact_artwork: TextureRect = %CompactArtwork
@onready var student_app_bar: PanelContainer = %StudentAppBar
@onready var student_avatar: MenuButton = %StudentAvatar
@onready var student_nav: PanelContainer = %StudentNav
@onready var classes_tab: Button = %ClassesTab
@onready var account_tab: Button = %AccountTab

func _ready() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	configure_scale()
	get_window().size_changed.connect(configure_scale)
	theme = AccountTheme.make()
	var account_menu := student_avatar.get_popup()
	account_menu.add_item("Account settings", 0)
	account_menu.add_item("Sign out", 1)
	account_menu.id_pressed.connect(func(id: int):
		if id == 0 and not student_profile.is_empty() and not busy:
			show_account_settings()
		elif id == 1:
			sign_out())
	classes_tab.pressed.connect(func():
		if not busy: await show_classes()
		else: update_student_tabs())
	account_tab.pressed.connect(func():
		if not busy: show_account_settings()
		else: update_student_tabs())
	RenderingServer.set_default_clear_color(AccountTheme.PAPER)
	scroll.resized.connect(resize_column, Object.CONNECT_DEFERRED)
	get_viewport().size_changed.connect(resize_account, Object.CONNECT_DEFERRED)
	resize_account.call_deferred()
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

func configure_scale() -> void:
	var window := get_window()
	var display := DisplayServer.screen_get_size() if OS.has_feature("android") else window.size
	var base := Vector2i(640, 360) if display.x > display.y else Vector2i(360, 640)
	if window.content_scale_size != base:
		window.content_scale_size = base

func resize_account() -> void:
	var side := 0
	var top := 0
	var bottom := 0
	if OS.has_feature("android"):
		var display_size := DisplayServer.screen_get_size()
		var safe := DisplayServer.get_display_safe_area()
		var window_size := get_window().size
		var ratio := size.y / float(maxi(window_size.y, 1))
		side += roundi(maxi(safe.position.x, display_size.x - safe.end.x) * ratio)
		top += roundi(maxi(safe.position.y, 0) * ratio)
		var covered := maxi(keyboard_height - maxi(display_size.y - window_size.y, 0), 0)
		bottom += roundi(maxi(covered, display_size.y - safe.end.y) * ratio)
	set_inset("margin_left", side)
	set_inset("margin_right", side)
	set_inset("margin_bottom", bottom)
	var editing := keyboard_height > 0
	var split := not student_view and size.x - side * 2 >= SPLIT_WIDTH and not editing
	var header_inset := OS.has_feature("android") and size.y >= size.x and not split and not editing
	set_inset("margin_top", 0 if header_inset else top)
	set_header_inset(compact_brand, "AccountMasthead", top if header_inset else 0)
	set_header_inset(student_app_bar, "StudentAppBar", top if header_inset else 0)
	brand_pane.visible = split
	compact_brand.visible = not student_view and not split and not editing
	compact_artwork.visible = show_launch_art
	student_app_bar.visible = student_view and not editing
	student_nav.visible = student_view and not editing
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL if split else Control.SIZE_FILL
	workspace.theme_type_variation = "AccountWorkspaceCompact" if header_inset else "AccountWorkspace"
	resize_column()

func set_header_inset(header: PanelContainer, variation: StringName, pixels: int) -> void:
	var base := theme.get_stylebox("panel", variation)
	var top := base.content_margin_top + pixels
	if header.get_theme_stylebox("panel").content_margin_top == top:
		return
	if pixels == 0:
		header.remove_theme_stylebox_override("panel")
		return
	var surface := base.duplicate() as StyleBox
	surface.content_margin_top = top
	header.add_theme_stylebox_override("panel", surface)

func set_inset(margin: StringName, pixels: int) -> void:
	if not has_theme_constant_override(margin) or get_theme_constant(margin) != pixels:
		add_theme_constant_override(margin, pixels)

func resize_column() -> void:
	# Leave room for the scrollbar when a focused field or long page needs it.
	var column_limit := 760.0 if student_view else 420.0
	panel.custom_minimum_size.x = clampf(scroll.size.x - 12.0, 0.0, column_limit)

func label(text: String, variation := "", parent: Control = null) -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = variation
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parent if parent else panel).add_child(result)
	return result

func page(title: String, message: String, with_art := false, signed_in := false) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	student_view = signed_in
	show_launch_art = with_art
	resize_account()
	label(title, "AccountHeading")
	if not message.is_empty():
		label(message, "AccountDescription")
	feedback = PanelContainer.new()
	feedback.hide()
	feedback_text = Label.new()
	feedback_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_child(feedback_text)
	panel.add_child(feedback)

func notice(message: String, error := false) -> void:
	feedback.theme_type_variation = "AccountError" if error else "AccountNotice"
	feedback_text.theme_type_variation = "AccountErrorText" if error else ""
	feedback_text.text = message
	feedback.show()

func button(title: String, action: Callable, variant := "") -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 48 if variant == "AccountLink" else 54
	item.theme_type_variation = variant
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.pressed.connect(action)
	panel.add_child(item)
	return item

func field_group(title: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 6)
	panel.add_child(group)
	label(title, "AccountFieldLabel", group)
	return group

func input_field(title: String, placeholder: String, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.accessibility_name = title
	field.max_length = limit
	field.custom_minimum_size.y = 52
	var group := field_group(title)
	group.add_child(field)
	add_field_error(field)
	field.text_changed.connect(func(_value): set_field_error(field, ""))
	return field

func add_field_error(field: Control) -> void:
	var error := label("", "AccountErrorText", field.get_parent())
	error.name = "FieldError"
	error.hide()

func set_field_error(field: Control, message: String) -> void:
	var error := field.get_parent().get_node("FieldError") as Label
	error.text = message
	error.visible = not message.is_empty()
	if message.is_empty():
		field.remove_theme_stylebox_override("normal")
		field.remove_theme_stylebox_override("focus")
	else:
		var border := Color("#BC3434")
		field.add_theme_stylebox_override("normal", AccountTheme.surface(AccountTheme.WHITE, border, 2))
		field.add_theme_stylebox_override("focus", AccountTheme.surface(Color.TRANSPARENT, border, 2))

func show_login(message := "") -> void:
	page("Sign in to Safety First", "Connect to the internet and sign in to join your classes.", message.is_empty())
	if not message.is_empty():
		notice(message, true)
	button("Create account or sign in", launch_browser)
	button("Forgot password?", func(): OS.shell_open("https://safety-first.michaelconstantino.dev/recover"), "AccountLink")

func show_browser_handoff() -> void:
	page("Finish in your browser", "Complete sign-in in your browser. Safety First will open again when you allow it to return.")
	button("Open sign-in again", launch_browser)
	button("Back", func():
		flow.cancel()
		show_login(), "AccountLink")

func show_session_check(title: String, message: String) -> void:
	page(title, message)
	var progress := ProgressBar.new()
	progress.indeterminate = true
	progress.show_percentage = false
	progress.custom_minimum_size.y = 4
	panel.add_child(progress)

func launch_browser() -> void:
	if busy: return
	if not native_store or not callback_class:
		notice("This build needs Android secure storage and App Link support.", true)
		return
	var params := flow.begin()
	params.merge({"client_id": CLIENT, "redirect_uri": REDIRECT, "response_type": "code",
		"scope": "openid profile email offline_access", "resource": API})
	if OS.shell_open(AUTH + "/oauth2/authorize?" + HTTPClient.new().query_string_from_dict(params)) != OK:
		flow.cancel()
		notice("Unable to open the browser. Try again.", true)
	else:
		show_browser_handoff()

func _process(_delta: float) -> void:
	if OS.has_feature("android"):
		var next_height := DisplayServer.virtual_keyboard_get_height()
		if next_height != keyboard_height:
			keyboard_height = next_height
			resize_account()
			var focused := get_viewport().gui_get_focus_owner()
			if focused and scroll.is_ancestor_of(focused):
				scroll.ensure_control_visible.call_deferred(focused)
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
		show_login("Sign-in was canceled or expired. Start again.")
		return
	request.merge({"grant_type":"authorization_code", "redirect_uri":REDIRECT})
	busy = true
	show_session_check("Confirming your sign-in", "We are securely connecting your student account.")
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
	show_session_check("Connecting your account", "Checking your saved sign-in.")
	if await tokens({"grant_type":"refresh_token", "refresh_token":session.refresh_token}, false):
		await profile()
	busy = false

func api(path: String, method := HTTPClient.METHOD_GET, data := {}) -> Dictionary:
	return await send(API + "/api/" + path, ["Authorization: Bearer " + str(session.get("access_token","")),
		"Content-Type: application/json"], method, "" if data.is_empty() else JSON.stringify(data))

func profile() -> void:
	var result := await api("account")
	if result.status in TRANSIENT_ACCOUNT_STATUSES:
		await get_tree().create_timer(0.6).timeout
		result = await api("account")
	if result.status == 0 and session.has("student_id"):
		offline()
		return
	if result.status in TRANSIENT_ACCOUNT_STATUSES:
		page("Could not reach Safety First", "Your sign-in is saved. Check your connection and retry to load your account.")
		button("Retry account check", func():
			if busy: return
			busy = true
			show_session_check("Connecting your account", "Loading your student profile.")
			await profile()
			busy = false)
		button("Sign out", sign_out, "AccountLink")
		return
	if result.status != 200 or not result.data is Dictionary:
		if OS.is_debug_build():
			print("Safety First account check failed. HTTP status: ", result.status)
		show_login("Could not confirm your account. Reconnect and sign in again.")
		return
	var user: Dictionary = result.data
	if user.get("role", "") == "teacher":
		sign_out()
		notice("Teacher accounts use the web dashboard.", true)
	elif user.get("status","") != "active":
		await choose_org()
	elif user.get("role","") == "student":
		session.student_id = user.id
		if not persist():
			sign_out()
			return
		set_student_profile(user)
		await show_classes()

func set_student_profile(user: Dictionary) -> void:
	student_profile = user
	var initials := ""
	for word in str(user.displayName).split(" ", false):
		initials += word.left(1)
		if initials.length() >= 2: break
	student_avatar.text = initials.to_upper() if not initials.is_empty() else "SF"
	student_avatar.get_popup().set_item_disabled(0, false)

func update_student_tabs() -> void:
	classes_tab.set_pressed_no_signal(not account_tab_active)
	account_tab.set_pressed_no_signal(account_tab_active)

func show_classes() -> void:
	account_tab_active = false
	update_student_tabs()
	page("My classes", "", false, true)
	var enrollments := VBoxContainer.new()
	panel.add_child(enrollments)
	var refresh := button("Refresh", func():
		if busy: return
		busy = true
		await load_enrollments(enrollments)
		busy = false, "AccountLink")
	refresh.size_flags_horizontal = Control.SIZE_SHRINK_END
	refresh.custom_minimum_size.x = 104
	refresh.accessibility_name = "Refresh classes"
	panel.add_child(HSeparator.new())
	label("Join a class", "AccountSectionHeading")
	var code := input_field("Class code", "Enter your class code", 64)
	panel.move_child(feedback, -1)
	var request_button := button("Request class access", func(): request_enrollment(code, enrollments))
	code.text_submitted.connect(func(_text): request_button.pressed.emit())
	await load_enrollments(enrollments)

func show_account_settings() -> void:
	account_tab_active = true
	update_student_tabs()
	page("Account settings", str(student_profile.get("email", "")), false, true)
	label(str(student_profile.organization.name), "AccountDescription")
	var name_input := input_field("Display name", "Enter your display name", 120)
	name_input.text = str(student_profile.displayName)
	panel.move_child(feedback, -1)
	button("Save profile", func():
		if busy: return
		var display_name := name_input.text.strip_edges()
		if display_name.is_empty():
			set_field_error(name_input, "Enter your display name.")
			name_input.grab_focus()
			return
		busy = true
		var result := await api("account", HTTPClient.METHOD_PATCH, {"displayName": display_name})
		busy = false
		if not is_instance_valid(name_input) or not name_input.is_inside_tree(): return
		if result.status == 200 and result.data is Dictionary:
			set_student_profile(result.data)
			notice("Profile saved.")
		else:
			notice("Could not save your profile. Try again.", true))

func load_enrollments(list: VBoxContainer) -> void:
	if list.get_child_count() == 0:
		label("Loading your classes…", "AccountDescription", list)
	var result := await api("classes")
	if not is_instance_valid(list) or not list.is_inside_tree():
		return
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if result.status != 200 or not result.data is Array:
		label("Could not load classes. Try refreshing.", "AccountErrorText", list)
		return
	if result.data.is_empty():
		label("Your enrollment requests will appear here.", "AccountDescription", list)
		return
	for classroom in result.data:
		var card := PanelContainer.new()
		card.theme_type_variation = "StudentClassCard"
		list.add_child(card)
		var details := VBoxContainer.new()
		card.add_child(details)
		label(str(classroom.name), "AccountFieldLabel", details)
		label(str(classroom.term) + " · " + str(classroom.status).capitalize(), "AccountDescription", details)

func request_enrollment(code: LineEdit, list: VBoxContainer) -> void:
	if busy: return
	var value := code.text.strip_edges()
	if value.is_empty():
		set_field_error(code, "Enter the class code from your teacher.")
		code.grab_focus()
		return
	busy = true
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	notice("Sending your request…")
	var reply := await api("classes/join", HTTPClient.METHOD_POST, {"code": value})
	if not is_instance_valid(code) or not code.is_inside_tree():
		busy = false
		return
	if reply.status == 200 and reply.data is Dictionary:
		var status := str(reply.data.get("status", ""))
		match status:
			"pending": notice("Request sent. Your teacher will review it.")
			"approved": notice("Approved. You have access to this class.")
			_: notice("Enrollment status: " + status.capitalize())
		code.clear()
		await load_enrollments(list)
	elif reply.status == 400:
		feedback.hide()
		set_field_error(code, "This class code is invalid or expired.")
	else:
		notice("Could not join. Check your connection and try again.", true)
	busy = false

func choose_org() -> void:
	show_session_check("Loading organizations", "Getting the organizations you can join.")
	var result := await api("account/organizations")
	if result.status != 200 or not result.data is Array:
		show_login("Unable to load organizations. Reconnect and sign in again.")
		return
	page("Choose your organization", "Select your school or training organization.")
	var name_input := input_field("Display name", "Enter your display name", 120)
	var picker := OptionButton.new()
	picker.accessibility_name = "Organization"
	picker.fit_to_longest_item = false
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.custom_minimum_size.y = 52
	field_group("Organization").add_child(picker)
	add_field_error(picker)
	picker.add_item("Select organization")
	picker.set_item_disabled(0, true)
	var organizations: Array = result.data
	for org in organizations:
		var org_name := str(org.name)
		picker.add_item(org_name if org_name.length() <= 36 else org_name.left(35) + "…")
	var selected_org := label("", "AccountDescription")
	selected_org.hide()
	picker.item_selected.connect(func(index: int):
		set_field_error(picker, "")
		var selected: Dictionary = organizations[index - 1]
		selected_org.text = str(selected.name) + "\n" + str(selected.description)
		selected_org.show())
	panel.move_child(feedback, -1)
	if organizations.is_empty():
		notice("No organizations are available. Ask your teacher for help.")
	var join := button("Join organization", func():
		if busy: return
		var display_name := name_input.text.strip_edges()
		var name_missing := display_name.is_empty()
		var organization_missing := picker.selected < 1
		if name_missing or organization_missing:
			set_field_error(name_input, "Enter your display name." if name_missing else "")
			set_field_error(picker, "Select your organization." if organization_missing else "")
			if name_missing:
				name_input.grab_focus()
			else:
				picker.grab_focus()
			return
		busy = true
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			DisplayServer.virtual_keyboard_hide()
		notice("Joining your organization…")
		var org: Dictionary = organizations[picker.selected - 1]
		var reply := await api("account/student", HTTPClient.METHOD_POST, {"organizationId": org.id, "displayName": display_name})
		if reply.status == 200: await profile()
		else: notice("Unable to complete onboarding. Check your connection and retry.", true)
		busy = false)
	join.disabled = organizations.is_empty()
	button("Sign out", sign_out, "AccountLink")

func offline() -> void:
	student_avatar.get_popup().set_item_disabled(0, true)
	page("You’re offline", "Your account is available on this device. Uploads are paused until you reconnect.", false, true)
	notice("No downloaded cases are available.")
	button("Reconnect", resume_session)

func show_sign_out_retry() -> void:
	page("Sign-out incomplete", "Your session is still on this device.")
	notice("Secure storage could not be cleared. Try signing out again.", true)
	button("Retry sign-out", sign_out)

func sign_out() -> void:
	flow.cancel()
	if native_store and not native_store.clear(activity):
		show_sign_out_retry()
		return
	var refresh: String = session.get("refresh_token","")
	session.clear()
	student_profile = {}
	student_avatar.text = "SF"
	show_login()
	if not refresh.is_empty():
		await send(AUTH + "/oauth2/revoke", ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, HTTPClient.new().query_string_from_dict({"token":refresh,"client_id":CLIENT,"token_type_hint":"refresh_token"}))
