extends MarginContainer

const AUTH = "https://ep-small-glitter-aznvrcpt.neonauth.c-3.ap-southeast-1.aws.neon.tech/neondb/auth"
const CLIENT = "nWGkoMAYBcsoeQeZXrJhpJjfggxyErrl"
const API = "https://safety-first-api.michaelconstantino.dev"
const REDIRECT = "https://safety-first.michaelconstantino.dev/mobile/callback"
const Handoff = preload("res://systems/account/browser_handoff.gd")
const SPLIT_WIDTH := 680.0
const TRANSIENT_ACCOUNT_STATUSES := [0, 500, 502, 503, 504]
var flow := Handoff.new()
var current_screen: Control
var feedback: PanelContainer
var feedback_text: Label
var organizations: Array = []
var keyboard_height := -1
var student_view := false
var account_tab_active := false
var student_profile: Dictionary = {}
var session: Dictionary = {}
var native_store
var callback_class
var activity
var busy := false:
	set(value):
		busy = value
		if is_node_ready():
			for path in ["%Login/Authenticate", "%Login/Recover", "%BrowserHandoff/Authenticate", "%BrowserHandoff/Back"]:
				var button := auth_flow.get_node(path) as Button
				button.disabled = value
var next_check := 0
@onready var workspace: PanelContainer = %Workspace
@onready var body_padding: MarginContainer = workspace.get_node("%BodyPadding")
@onready var auth_flow: VBoxContainer = workspace.get_node("%AuthFlow")
@onready var panel: VBoxContainer = workspace.get_node("%Form")
@onready var welcome: Control = workspace.get_node("%Welcome")
@onready var scroll: ScrollContainer = workspace.get_node("%Scroll")
@onready var center: CenterContainer = workspace.get_node("%Center")
@onready var portrait_layout: VBoxContainer = %PortraitLayout
@onready var landscape_layout: HBoxContainer = %LandscapeLayout
@onready var brand_pane: PanelContainer = %LandscapeLayout/BrandPane
@onready var compact_brand: PanelContainer = %PortraitLayout/CompactBrand
@onready var student_app_bar: PanelContainer = workspace.get_node("%StudentAppBar")
@onready var student_avatar: MenuButton = workspace.get_node("%StudentAvatar")
@onready var student_nav: PanelContainer = workspace.get_node("%StudentNav")
@onready var classes_tab: Button = workspace.get_node("%ClassesTab")
@onready var account_tab: Button = workspace.get_node("%AccountTab")

@onready var class_code: LineEdit = workspace.get_node("%Classes/Code/Input")
@onready var enrollment_status: Label = workspace.get_node("%Classes/EnrollmentStatus")
@onready var enrollments: RichTextLabel = workspace.get_node("%Classes/Enrollments")
@onready var profile_name: LineEdit = workspace.get_node("%AccountSettings/DisplayName/Input")
@onready var onboarding_name: LineEdit = workspace.get_node("%Organization/DisplayName/Input")
@onready var org_picker: OptionButton = workspace.get_node("%Organization/Picker/Input")

func _ready() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	configure_scale()
	get_window().size_changed.connect(configure_scale)
	var account_menu := student_avatar.get_popup()
	account_menu.id_pressed.connect(func(id: int):
		if id == 0 and not student_profile.is_empty() and not busy:
			show_account_settings()
		elif id == 1:
			request_sign_out())
	classes_tab.pressed.connect(func():
		if busy:
			update_student_tabs()
			return
		busy = true
		await show_classes()
		busy = false)
	account_tab.pressed.connect(func():
		if not busy: show_account_settings()
		else: update_student_tabs())
	connect_screen_actions()
	RenderingServer.set_default_clear_color(Color("#F9FAFC"))
	scroll.resized.connect(resize_column, Object.CONNECT_DEFERRED)
	scroll.get_v_scroll_bar().visibility_changed.connect(resize_column, Object.CONNECT_DEFERRED)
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
	if session.get("refresh_token", "").is_empty():
		show_welcome()
	else:
		await resume_session()

func connect_screen_actions() -> void:
	welcome.get_node("Layout/GetStarted").pressed.connect(launch_browser)
	welcome.get_node("Layout/SignIn").pressed.connect(show_login.bind(""))
	auth_flow.get_node("%Login/Authenticate").pressed.connect(launch_browser)
	auth_flow.get_node("%Login/Recover").pressed.connect(func():
		OS.shell_open("https://safety-first.michaelconstantino.dev/recover"))
	auth_flow.get_node("%BrowserHandoff/Authenticate").pressed.connect(launch_browser)
	auth_flow.get_node("%BrowserHandoff/Back").pressed.connect(func():
		flow.cancel()
		show_login())
	auth_flow.get_node("%AccountRetry/Retry").pressed.connect(retry_account_check)
	auth_flow.get_node("%AccountRetry/SignOut").pressed.connect(request_sign_out)
	workspace.get_node("%Classes/Refresh").pressed.connect(refresh_classes)
	workspace.get_node("%Classes/Join").pressed.connect(request_enrollment)
	class_code.text_submitted.connect(func(_text): request_enrollment())
	workspace.get_node("%AccountSettings/Save").pressed.connect(save_profile)
	var setup := workspace.get_node("%Organization")
	setup.get_node("Continue").pressed.connect(continue_setup)
	onboarding_name.text_submitted.connect(func(_text): continue_setup())
	setup.get_node("Back").pressed.connect(func(): show_setup_step(false))
	setup.get_node("Reload").pressed.connect(func():
		if busy: return
		busy = true
		await choose_org()
		busy = false)
	workspace.get_node("%Organization/Join").pressed.connect(join_organization)
	workspace.get_node("%Organization/SignOut").pressed.connect(request_sign_out)
	workspace.get_node("%Offline/Reconnect").pressed.connect(resume_session)
	workspace.get_node("%SignOutRetry/Retry").pressed.connect(request_sign_out)
	org_picker.item_selected.connect(select_organization)
	for field in [class_code, profile_name, onboarding_name]:
		field.text_changed.connect(func(_text): set_field_error(field, ""))

func configure_scale() -> void:
	var window := get_window()
	var display := DisplayServer.screen_get_size() if OS.has_feature("android") else window.size
	var base := Vector2i(640, 360) if display.x > display.y else Vector2i(360, 640)
	if window.content_scale_size != base:
		window.content_scale_size = base

func resize_account() -> void:
	var left := 0
	var right := 0
	var top := 0
	var bottom := 0
	if OS.has_feature("android"):
		var display_size := DisplayServer.screen_get_size()
		var safe := DisplayServer.get_display_safe_area()
		var window_size := get_window().size
		var ratio := size.y / float(maxi(window_size.y, 1))
		left = roundi(maxi(safe.position.x, 0) * ratio)
		right = roundi(maxi(display_size.x - safe.end.x, 0) * ratio)
		top += roundi(maxi(safe.position.y, 0) * ratio)
		var covered := maxi(keyboard_height - maxi(display_size.y - window_size.y, 0), 0)
		bottom += roundi(maxi(covered, display_size.y - safe.end.y) * ratio)
	set_inset("margin_left", left)
	set_inset("margin_right", right)
	set_inset("margin_bottom", bottom)
	var editing := keyboard_height > 0
	var viewport_size := get_viewport_rect().size
	var landscape := viewport_size.x > viewport_size.y
	var split := landscape and not welcome.visible and not student_view and viewport_size.x - left - right >= SPLIT_WIDTH and not editing
	var use_split_layout := split or (landscape and student_view)
	use_landscape_layout(use_split_layout)
	var header_inset := OS.has_feature("android") and not landscape and not split and not editing
	set_inset("margin_top", 0 if header_inset else top)
	set_header_inset(compact_brand, "AccountMasthead", top if header_inset else 0)
	set_header_inset(student_app_bar, "StudentAppBar", top if header_inset else 0)
	brand_pane.visible = split
	compact_brand.visible = not welcome.visible and not use_split_layout and not student_view and not editing
	student_app_bar.visible = student_view and not editing
	student_nav.visible = student_view and current_screen != workspace.get_node("%Offline") and not editing
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL if not student_view and not editing else Control.SIZE_FILL
	workspace.theme_type_variation = "AccountWorkspaceCompact" if header_inset else "AccountWorkspace"
	resize_column()

func use_landscape_layout(landscape: bool) -> void:
	var layout: Container = landscape_layout if landscape else portrait_layout
	var mount := layout.get_node("Mount")
	if workspace.get_parent() == mount:
		return
	var focused := get_viewport().gui_get_focus_owner()
	panel.custom_minimum_size.x = 0
	portrait_layout.visible = not landscape
	landscape_layout.visible = landscape
	workspace.reparent(mount, false)
	if is_instance_valid(focused) and workspace.is_ancestor_of(focused):
		focused.grab_focus.call_deferred()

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
	var scrollbar := scroll.get_v_scroll_bar()
	var scrollbar_width := scrollbar.get_combined_minimum_size().x if scrollbar.visible else 0.0
	var viewport_width := get_viewport_rect().size.x - get_theme_constant("margin_left") - get_theme_constant("margin_right")
	var padding := body_padding.get_theme_constant("margin_left") + body_padding.get_theme_constant("margin_right")
	var available_width := minf(scroll.size.x, viewport_width) - scrollbar_width - padding
	panel.custom_minimum_size.x = clampf(available_width, 0.0, column_limit)

func page(screen: Control, signed_in := false) -> void:
	welcome.hide()
	scroll.show()
	if current_screen:
		current_screen.hide()
	auth_flow.visible = screen.get_parent() == auth_flow
	current_screen = screen
	screen.show()
	scroll.scroll_vertical = 0
	student_view = signed_in
	feedback = screen.get_node("Feedback")
	feedback_text = feedback.get_node("Message")
	feedback.hide()
	resize_account()

func notice(message: String, error := false) -> void:
	feedback.theme_type_variation = "AccountError" if error else "AccountNotice"
	feedback_text.theme_type_variation = "AccountErrorText" if error else ""
	feedback_text.text = message
	feedback.show()

func set_field_error(field: Control, message: String) -> void:
	var error := field.get_parent().get_node("FieldError") as Label
	error.text = message
	error.visible = not message.is_empty()
	field.theme_type_variation = "" if message.is_empty() else "AccountInvalid" + field.get_class()

func show_welcome() -> void:
	if current_screen:
		current_screen.hide()
	current_screen = null
	student_view = false
	scroll.hide()
	welcome.show()
	resize_account()

func show_login(message := "") -> void:
	page(auth_flow.get_node("%Login"))
	if not message.is_empty():
		notice(message, true)

func show_browser_handoff() -> void:
	page(auth_flow.get_node("%BrowserHandoff"))

func show_session_check(title: String, message: String) -> void:
	auth_flow.get_node("%SessionCheck/Title").text = title
	auth_flow.get_node("%SessionCheck/Description").text = message
	page(auth_flow.get_node("%SessionCheck"))

func retry_account_check() -> void:
	if busy: return
	busy = true
	show_session_check("Connecting your account", "Loading your student profile.")
	await profile()
	busy = false

func launch_browser() -> void:
	if busy: return
	if welcome.visible:
		show_login()
	if not native_store or not callback_class:
		notice("This build needs Android secure storage and App Link support.", true)
		return
	busy = true
	var params := flow.begin()
	params.merge({"client_id": CLIENT, "redirect_uri": REDIRECT, "response_type": "code",
		"scope": "openid profile email offline_access", "resource": API})
	if OS.shell_open(AUTH + "/oauth2/authorize?" + HTTPClient.new().query_string_from_dict(params)) != OK:
		flow.cancel()
		notice("Unable to open the browser. Try again.", true)
	else:
		show_browser_handoff()
	busy = false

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
	var json := JSON.new()
	var response_body: String = reply[3].get_string_from_utf8()
	var data: Variant = json.data if json.parse(response_body) == OK else null
	return {"status": reply[1], "data": data}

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
		page(auth_flow.get_node("%AccountRetry"))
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
	class_code.clear()
	set_field_error(class_code, "")
	enrollments.clear()
	enrollments.hide()
	enrollment_status.text = "Loading your classes…"
	enrollment_status.show()
	page(workspace.get_node("%Classes"), true)
	await load_enrollments()

func refresh_classes() -> void:
	if busy: return
	busy = true
	await load_enrollments()
	busy = false

func show_account_settings() -> void:
	account_tab_active = true
	update_student_tabs()
	var email := str(student_profile.get("email", ""))
	workspace.get_node("%AccountSettings/Description").text = email
	workspace.get_node("%AccountSettings/Description").visible = not email.is_empty()
	page(workspace.get_node("%AccountSettings"), true)
	workspace.get_node("%AccountSettings/Organization").text = str(student_profile.organization.name)
	profile_name.text = str(student_profile.displayName)
	set_field_error(profile_name, "")

func save_profile() -> void:
	if busy: return
	var display_name := profile_name.text.strip_edges()
	if display_name.is_empty():
		set_field_error(profile_name, "Enter your display name.")
		profile_name.grab_focus()
		return
	busy = true
	var result := await api("account", HTTPClient.METHOD_PATCH, {"displayName": display_name})
	busy = false
	if current_screen != workspace.get_node("%AccountSettings"): return
	if result.status == 200 and result.data is Dictionary:
		set_student_profile(result.data)
		notice("Profile saved.")
	else:
		notice("Could not save your profile. Try again.", true)

func load_enrollments() -> void:
	var result := await api("classes")
	if current_screen != workspace.get_node("%Classes"): return
	enrollments.clear()
	enrollments.hide()
	enrollment_status.show()
	enrollment_status.theme_type_variation = "AccountDescription"
	if result.status != 200 or not result.data is Array:
		enrollment_status.text = "Could not load classes. Try refreshing."
		enrollment_status.theme_type_variation = "AccountErrorText"
		return
	if result.data.is_empty():
		enrollment_status.text = "Your enrollment requests will appear here."
		return
	enrollment_status.hide()
	enrollments.show()
	for index in range(result.data.size()):
		var classroom: Dictionary = result.data[index]
		if index > 0:
			enrollments.add_text("\n\n")
		enrollments.push_bold()
		enrollments.add_text(str(classroom.name))
		enrollments.pop()
		enrollments.add_text("\n" + str(classroom.term) + " · " + str(classroom.status).capitalize())

func request_enrollment() -> void:
	if busy: return
	var value := class_code.text.strip_edges()
	if value.is_empty():
		set_field_error(class_code, "Enter the class code from your teacher.")
		class_code.grab_focus()
		return
	busy = true
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	notice("Sending your request…")
	var reply := await api("classes/join", HTTPClient.METHOD_POST, {"code": value})
	if current_screen != workspace.get_node("%Classes"):
		busy = false
		return
	if reply.status == 200 and reply.data is Dictionary:
		var status := str(reply.data.get("status", ""))
		match status:
			"pending": notice("Request sent. Your teacher will review it.")
			"approved": notice("Approved. You have access to this class.")
			_: notice("Enrollment status: " + status.capitalize())
		class_code.clear()
		await load_enrollments()
	elif reply.status == 400:
		feedback.hide()
		set_field_error(class_code, "This class code is invalid or expired.")
	else:
		notice("Could not join. Check your connection and try again.", true)
	busy = false

func choose_org() -> void:
	show_session_check("Loading organizations", "Getting the organizations you can join.")
	var result := await api("account/organizations")
	if result.status != 200 or not result.data is Array:
		show_login("Unable to load organizations. Reconnect and sign in again.")
		return
	organizations = result.data
	onboarding_name.clear()
	set_field_error(onboarding_name, "")
	set_field_error(org_picker, "")
	org_picker.clear()
	org_picker.add_item("Select organization")
	org_picker.set_item_disabled(0, true)
	org_picker.select(0)
	for org in organizations:
		var org_name := str(org.name)
		org_picker.add_item(org_name if org_name.length() <= 36 else org_name.left(35) + "…")
	workspace.get_node("%Organization/SelectedOrganization").hide()
	workspace.get_node("%Organization/Join").disabled = organizations.is_empty()
	page(workspace.get_node("%Organization"))
	show_setup_step(organizations.is_empty())
	if organizations.is_empty():
		notice("No organizations are available. Ask your teacher for help.")

func continue_setup() -> void:
	if onboarding_name.text.strip_edges().is_empty():
		set_field_error(onboarding_name, "Enter your display name.")
		onboarding_name.grab_focus()
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	show_setup_step(true)
	org_picker.grab_focus()

func show_setup_step(choosing: bool) -> void:
	var setup := workspace.get_node("%Organization")
	setup.get_node("Progress").text = "Step 2 of 2" if choosing else "Step 1 of 2"
	setup.get_node("Title").text = "Choose your organization" if choosing else "What should we call you?"
	setup.get_node("Description").visible = choosing
	setup.get_node("DisplayName").visible = not choosing
	setup.get_node("Continue").visible = not choosing
	setup.get_node("Picker").visible = choosing and not organizations.is_empty()
	setup.get_node("SelectedOrganization").visible = choosing and org_picker.selected > 0
	setup.get_node("Join").visible = choosing and not organizations.is_empty()
	setup.get_node("Back").visible = choosing and not organizations.is_empty()
	setup.get_node("Reload").visible = organizations.is_empty()
	if not choosing:
		setup.get_node("Continue").grab_focus()

func select_organization(index: int) -> void:
	set_field_error(org_picker, "")
	var selected: Dictionary = organizations[index - 1]
	workspace.get_node("%Organization/SelectedOrganization").text = str(selected.name) + "\n" + str(selected.description)
	workspace.get_node("%Organization/SelectedOrganization").show()

func join_organization() -> void:
	if busy: return
	var display_name := onboarding_name.text.strip_edges()
	var name_missing := display_name.is_empty()
	var organization_missing := org_picker.selected < 1
	if name_missing or organization_missing:
		set_field_error(onboarding_name, "Enter your display name." if name_missing else "")
		set_field_error(org_picker, "Select your organization." if organization_missing else "")
		if name_missing:
			onboarding_name.grab_focus()
		else:
			org_picker.grab_focus()
		return
	busy = true
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	var setup := workspace.get_node("%Organization")
	setup.get_node("Join").disabled = true
	setup.get_node("Join").text = "Joining..."
	setup.get_node("Back").disabled = true
	org_picker.disabled = true
	notice("Joining your organization…")
	var org: Dictionary = organizations[org_picker.selected - 1]
	var reply := await api("account/student", HTTPClient.METHOD_POST, {"organizationId": org.id, "displayName": display_name})
	setup.get_node("Join").disabled = false
	setup.get_node("Join").text = "Join organization"
	setup.get_node("Back").disabled = false
	org_picker.disabled = false
	if reply.status == 200:
		await profile()
	elif current_screen == workspace.get_node("%Organization"):
		notice("Unable to complete onboarding. Check your connection and retry.", true)
	busy = false

func offline() -> void:
	student_avatar.get_popup().set_item_disabled(0, true)
	page(workspace.get_node("%Offline"), true)
	notice("No downloaded cases are available.")

func show_sign_out_retry() -> void:
	page(workspace.get_node("%SignOutRetry"))
	notice("Secure storage could not be cleared. Try signing out again.", true)

func request_sign_out() -> void:
	if not busy:
		sign_out()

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
