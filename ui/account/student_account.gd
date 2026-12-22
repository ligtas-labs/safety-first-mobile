extends MarginContainer

const ClassEntry = preload("res://ui/classes/class_entry.tscn")
const AccountClient = preload("res://systems/account/account_client.gd")
const HotWork = preload("res://content/cases/hot_work/hirac_tutorial.tscn")
const HiracStore = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const HiracSync = preload("res://systems/sync/hirac_attempt_sync.gd")
var client := AccountClient.new()
var _hirac_store := HiracStore.new()
var _hirac_sync := HiracSync.new()
var _tutorial: Node
var _chosen_checkpoint: Dictionary = {}
var _chosen_scope := ""
var _new_attempt_button: Button
const SPLIT_WIDTH := 680.0
const CLASS_REFRESH_MS := 60_000
const PULL_THRESHOLD := 64.0
var classes_loaded_at := -1
var class_loading := false
var class_load_generation := 0
var active_class_rows: Array = []
var archived_class_rows: Array = []
var pull_start := Vector2.ZERO
var pull_index := -1
var join_animation: Tween
var join_drag_pointer := -2
var join_drag_origin := 0.0
const TRANSIENT_ACCOUNT_STATUSES := [0, 500, 502, 503, 504]
var current_screen: Control
var feedback: PanelContainer
var feedback_text: Label
var organizations: Array = []
var keyboard_height := -1
var student_view := false
var using_saved_data := false
var has_cached_classes := false
var student_destination := "Modules"
var module_detail_title := ""
var account_return_screen: Control
var class_details_return_scroll := 0
var student_profile: Dictionary = {}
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
@onready var class_details_screen: VBoxContainer = workspace.get_node("%ClassDetails")
@onready var detail_bar: PanelContainer = workspace.get_node("%DetailBar")
@onready var student_app_bar: PanelContainer = workspace.get_node("%StudentAppBar")
@onready var student_avatar: MenuButton = workspace.get_node("%StudentAvatar")
@onready var student_nav: PanelContainer = workspace.get_node("%StudentNav")
@onready var student_pages: VBoxContainer = workspace.get_node("%StudentPages")

@onready var join_sheet: Control = workspace.get_node("%JoinClassSheet")
@onready var join_layout: VBoxContainer = join_sheet.get_node("Layout")
@onready var join_handle: Control = join_layout.get_node("Sheet/Stack/Handle")
@onready var join_content: VBoxContainer = join_layout.get_node("Sheet/Stack/Scroll/Content")
@onready var class_code: LineEdit = join_content.get_node("Code/Input")
@onready var join_feedback: PanelContainer = join_content.get_node("Feedback")
@onready var pull_hint: Label = workspace.get_node("%Classes/PullHint")
@onready var enrollment_status: Label = workspace.get_node("%Classes/EnrollmentStatus")
@onready var classes_screen: VBoxContainer = workspace.get_node("%Classes")
@onready var profile_name: LineEdit = workspace.get_node("%AccountSettings/Columns/Edit/DisplayName/Input")
@onready var onboarding_name: LineEdit = workspace.get_node("%Organization/NameStep/Body/DisplayName/Input")
@onready var org_picker: OptionButton = workspace.get_node("%Organization/SchoolStep/Body/Picker/Input")

@onready var navigation: MarginContainer = workspace.get_node("%Navigation")
@onready var page_bar: MarginContainer = workspace.get_node("%PageBar")
@onready var offline_chip: Button = workspace.get_node("%OfflineChip")
@onready var join_button: Button = workspace.get_node("%OpenJoin")
@onready var guest_back: Button = workspace.get_node("%GuestBack")
var reconnecting := false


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
			request_sign_out()
		elif id == 2:
			resume_session())
	student_nav.destination_requested.connect(open_student_destination)
	for screen in student_pages.get_children():
		for child in screen.get_children():
			if child is Button:
				child.pressed.connect(open_student_destination.bind(str(child.name)))
	_new_attempt_button = $HotWorkPicker.add_button("Start new", true, "new")
	$HotWorkPicker.confirmed.connect(_open_hot_work.bind(false))
	$DiscardHotWork.confirmed.connect(_open_hot_work.bind(true))
	$DiscardHotWork.close_requested.connect($DiscardHotWork.hide)
	$HotWorkPicker.custom_action.connect(func(action: StringName):
		if action == &"new":
			$HotWorkPicker.hide()
			if _chosen_checkpoint.stage == "complete":
				_open_hot_work(true)
			else:
				$DiscardHotWork.popup_centered()
				$DiscardHotWork.get_cancel_button().grab_focus())
	student_pages.get_node("Progress").sync_requested.connect(_sync_hot_work.bind(true))
	student_pages.get_node("Progress").review_requested.connect(_review_hot_work)
	$HiracSyncTimer.timeout.connect(_sync_hot_work)
	detail_bar.get_node("Row/Back").pressed.connect(close_detail_screen)
	connect_screen_actions()
	offline_chip.pressed.connect(resume_session)
	RenderingServer.set_default_clear_color(Color("#F9FAFC"))
	join_sheet.visibility_changed.connect(_update_back_action)
	for group in ["Enrolled", "Requests", "Archived"]:
		classes_screen.get_node(group + "/Rows").child_order_changed.connect(resize_column, CONNECT_DEFERRED)
	scroll.resized.connect(resize_column, Object.CONNECT_DEFERRED)
	scroll.get_v_scroll_bar().visibility_changed.connect(resize_column, Object.CONNECT_DEFERRED)
	get_viewport().size_changed.connect(resize_account, Object.CONNECT_DEFERRED)
	resize_account.call_deferred()
	add_child(client)
	if not client.has_saved_session():
		show_welcome()
	else:
		await resume_session()

# Temporary debug entry while browser authorization is unavailable.
# No student session, account cache or class navigation is created.
func open_debug_practice() -> void:
	if not OS.is_debug_build() or not welcome.visible or busy or client.has_saved_session():
		return
	var modules := student_pages.get_node("Modules") as Control
	modules.get_node("Guest").show()
	modules.get_node("Manual").hide()
	modules.get_node("Catalog").prepare(self, "debug-guest-v1")
	page(modules, false)


func connect_screen_actions() -> void:
	if OS.is_debug_build():
		welcome.get_node("Layout/Practice").show()
		welcome.get_node("Layout/Practice").pressed.connect(open_debug_practice)
		guest_back.pressed.connect(show_welcome)
	welcome.get_node("Layout/GetStarted").pressed.connect(launch_browser)
	welcome.get_node("Layout/SignIn").pressed.connect(show_login.bind(""))
	auth_flow.get_node("%Login/Authenticate").pressed.connect(launch_browser)
	auth_flow.get_node("%Login/Recover").pressed.connect(func():
		if not client.open_recovery(): notice("Unable to open account recovery.", true))
	auth_flow.get_node("%BrowserHandoff/Authenticate").pressed.connect(launch_browser)
	auth_flow.get_node("%BrowserHandoff/Back").pressed.connect(func():
		client.cancel_login()
		show_login())
	auth_flow.get_node("%AccountRetry/Retry").pressed.connect(retry_account_check)
	auth_flow.get_node("%AccountRetry/SignOut").pressed.connect(request_sign_out)
	join_button.pressed.connect(open_join_sheet)
	join_content.get_node("Join").pressed.connect(request_enrollment)
	join_content.get_node("Header/Close").pressed.connect(close_join_sheet)
	join_sheet.get_node("Scrim").gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			close_join_sheet())
	join_sheet.resized.connect(resize_join_sheet, Object.CONNECT_DEFERRED)
	join_content.minimum_size_changed.connect(resize_join_sheet, Object.CONNECT_DEFERRED)
	class_code.text_submitted.connect(func(_text): request_enrollment())
	workspace.get_node("%AccountSettings/Columns/Edit/Save").pressed.connect(save_profile)
	var setup := workspace.get_node("%Organization")
	setup.get_node("NameStep/Body/Continue").pressed.connect(continue_setup)
	onboarding_name.text_submitted.connect(func(_text): continue_setup())
	setup.get_node("SchoolStep/Body/Back").pressed.connect(func(): show_setup_step(false))
	setup.get_node("SchoolStep/Body/Reload").pressed.connect(func():
		if busy: return
		busy = true
		await choose_org()
		busy = false)
	workspace.get_node("%Organization/SchoolStep/Body/Join").pressed.connect(join_organization)
	workspace.get_node("%Organization/SignOut").pressed.connect(request_sign_out)
	workspace.get_node("%Offline/Reconnect").pressed.connect(resume_session)
	workspace.get_node("%SignOutRetry/Retry").pressed.connect(request_sign_out)
	org_picker.item_selected.connect(select_organization)
	for field in [class_code, profile_name, onboarding_name]:
		field.text_changed.connect(func(_text):
			set_field_error(field, "")
			update_character_count(field))
		update_character_count(field)

func configure_scale() -> void:
	if is_instance_valid(_tutorial) or process_mode == Node.PROCESS_MODE_DISABLED:
		return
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
	var editing := keyboard_height > 0
	var viewport_size := get_viewport_rect().size
	var landscape := viewport_size.x > viewport_size.y
	var viewing_modules := current_screen == student_pages.get_node("Modules")
	var split := landscape and not welcome.visible and not student_view and not viewing_modules and viewport_size.x - left - right >= SPLIT_WIDTH and not editing
	var use_split_layout := split or (landscape and (student_view or viewing_modules))
	use_landscape_layout(use_split_layout)
	var header_inset := OS.has_feature("android") and not landscape and not split and not editing and (student_view or not viewing_modules or not module_detail_title.is_empty())
	set_inset("margin_top", 0 if header_inset else top)
	set_surface_inset(compact_brand, "AccountMasthead", SIDE_TOP, top if header_inset else 0)
	set_surface_inset(student_app_bar, "StudentAppBar", SIDE_TOP, top if header_inset else 0)
	set_surface_inset(detail_bar, "StudentAppBar", SIDE_TOP, top if header_inset else (8 if landscape else 0))
	brand_pane.visible = split
	compact_brand.visible = not welcome.visible and not use_split_layout and not student_view and not viewing_modules and not editing
	var detail_title := ""
	if current_screen == class_details_screen:
		detail_title = "Class details"
	elif current_screen == workspace.get_node("%AccountSettings"):
		detail_title = "Account settings"
	elif viewing_modules and not module_detail_title.is_empty():
		detail_title = module_detail_title
	detail_bar.get_node("Row/Title").text = detail_title
	detail_bar.visible = (student_view or viewing_modules) and not detail_title.is_empty()
	var show_nav := student_view and not editing and current_screen != workspace.get_node("%Offline") and detail_title.is_empty()
	var in_app := student_view or viewing_modules
	if landscape and in_app:
		right += 8
	set_inset("margin_right", right)
	var rail := landscape and show_nav
	var dock_width := 96 if rail else 0
	var page_width := viewport_size.x - left - right - dock_width
	workspace.theme_type_variation = "StudentWorkspace" if in_app else ("AccountWorkspaceCompact" if header_inset else "AccountWorkspace")
	var shell := workspace.get_node("Shell") as BoxContainer
	shell.vertical = not rail
	var nav_index := 0 if rail else 1
	if navigation.get_index() != nav_index:
		shell.move_child(navigation, nav_index)
	student_app_bar.visible = student_view and not editing and detail_title.is_empty() and not rail
	workspace.get_node("%AppChrome").visible = in_app and (not editing or detail_bar.visible)
	page_bar.visible = in_app and detail_title.is_empty()
	if page_bar.visible:
		var heading := current_screen.get_node_or_null("Title") as Label
		if heading:
			page_bar.get_node("Row/Title").text = heading.text
			heading.hide()
	var end := page_bar.get_node("Row/End")
	end.size_flags_horizontal = Control.SIZE_EXPAND_FILL if landscape and using_saved_data else Control.SIZE_SHRINK_END
	join_button.visible = current_screen == classes_screen and not detail_bar.visible
	guest_back.visible = viewing_modules and not student_view
	student_nav.visible = show_nav
	navigation.visible = show_nav
	navigation.custom_minimum_size.x = dock_width
	navigation.add_theme_constant_override("margin_right", 4 if rail else 12)
	workspace.get_node("%Profile").visible = rail
	student_nav.set_rail(rail)
	student_nav.size_flags_vertical = Control.SIZE_EXPAND_FILL if rail else Control.SIZE_FILL
	var avatar_slot := workspace.get_node("%Profile") if rail else student_app_bar.get_node("Actions")
	if student_avatar.get_parent() != avatar_slot:
		student_avatar.reparent(avatar_slot, false)
	set_inset("margin_bottom", bottom + (6 if landscape and in_app else 0))
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL if not in_app and not editing else Control.SIZE_FILL
	_layout_offline_chip(page_width, landscape)
	_update_back_action()
	resize_column()


func _layout_offline_chip(width: float, landscape: bool) -> void:
	var target := detail_bar.get_node("Row") if detail_bar.visible else page_bar.get_node("Row")
	if offline_chip.get_parent() != target:
		offline_chip.reparent(target, false)
		target.move_child(offline_chip, 2 if detail_bar.visible else 1)
	offline_chip.visible = student_view and using_saved_data
	var balance := detail_bar.get_node("Row/Balance") as Control
	balance.visible = landscape or not offline_chip.visible
	balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL if landscape and offline_chip.visible else Control.SIZE_FILL
	if detail_bar.visible:
		detail_bar.get_node("Row/Title").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if landscape else HORIZONTAL_ALIGNMENT_CENTER
	if not offline_chip.visible: return
	var small := width < (438 if detail_bar.visible or current_screen == classes_screen else 320)
	offline_chip.text = "" if small else ("Connecting…" if reconnecting else "Offline")
	offline_chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if small else HORIZONTAL_ALIGNMENT_LEFT
	offline_chip.disabled = reconnecting
	offline_chip.accessibility_name = "Reconnecting" if reconnecting else "Offline. Reconnect"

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

func set_surface_inset(container: PanelContainer, variation: StringName, side: Side, pixels: int) -> void:
	var base := theme.get_stylebox("panel", variation)
	var margin := base.get_content_margin(side) + pixels
	if container.get_theme_stylebox("panel").get_content_margin(side) == margin:
		return
	if pixels == 0:
		container.remove_theme_stylebox_override("panel")
		return
	var surface := base.duplicate() as StyleBox
	surface.set_content_margin(side, margin)
	container.add_theme_stylebox_override("panel", surface)

func set_inset(margin: StringName, pixels: int) -> void:
	if not has_theme_constant_override(margin) or get_theme_constant(margin) != pixels:
		add_theme_constant_override(margin, pixels)

func resize_column() -> void:
	# Leave room for the scrollbar when a focused field or long page needs it.
	var wide := student_view or current_screen == student_pages.get_node("Modules")
	var column_limit := 760.0 if wide else 420.0
	var scrollbar := scroll.get_v_scroll_bar()
	var scrollbar_width := scrollbar.get_combined_minimum_size().x if scrollbar.visible else 0.0
	var viewport_width := get_viewport_rect().size.x - get_theme_constant("margin_left") - get_theme_constant("margin_right")
	var padding := body_padding.get_theme_constant("margin_left") + body_padding.get_theme_constant("margin_right")
	if navigation.visible:
		viewport_width -= navigation.custom_minimum_size.x
	var available_width := minf(scroll.size.x, viewport_width) - scrollbar_width - padding
	panel.custom_minimum_size.x = clampf(available_width, 0.0, column_limit)
	for group in ["Enrolled", "Requests", "Archived"]:
		var rows := classes_screen.get_node(group + "/Rows") as GridContainer
		rows.columns = 2 if available_width >= 540 and rows.get_child_count() > 1 else 1
	workspace.get_node("%AccountSettings/Columns").vertical = available_width < 520

func page(screen: Control, signed_in := false) -> void:
	join_sheet.hide()
	welcome.hide()
	scroll.show()
	if current_screen:
		current_screen.hide()
	pull_index = -1
	pull_hint.hide()
	auth_flow.visible = screen.get_parent() == auth_flow
	student_pages.visible = screen.get_parent() == student_pages
	if screen != student_pages.get_node("Modules"):
		module_detail_title = ""
	current_screen = screen
	screen.show()
	scroll.set_deferred("scroll_vertical", 0)
	student_view = signed_in
	feedback = screen.get_node("Feedback")
	feedback_text = feedback.get_node("Message")
	feedback.hide()
	resize_account()

func update_character_count(field: LineEdit) -> void:
	var count := field.get_parent().get_node("Count") as Label
	var at_limit := field.text.length() >= field.max_length
	count.text = "%d / %d%s" % [field.text.length(), field.max_length, "  Limit reached" if at_limit else ""]
	count.theme_type_variation = "AccountErrorText" if at_limit else "AccountDescription"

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
	if client.begin_login():
		show_browser_handoff()
	else:
		notice("Unable to start Android sign-in. Check the account configuration for this build.", true)

func _process(_delta: float) -> void:
	if OS.has_feature("android"):
		var next_height := DisplayServer.virtual_keyboard_get_height()
		if next_height != keyboard_height:
			keyboard_height = next_height
			resize_account()
			var focused := get_viewport().gui_get_focus_owner()
			if focused and scroll.is_ancestor_of(focused):
				scroll.ensure_control_visible.call_deferred(focused)
	if busy or Time.get_ticks_msec() < next_check: return
	next_check = Time.get_ticks_msec() + 400
	var link: String = client.take_callback()
	if link.is_empty(): return
	busy = true
	show_session_check("Confirming your sign-in", "We are securely connecting your student account.")
	await finish_auth(await client.exchange_callback(link))
	busy = false

func finish_auth(result: int) -> void:
	match result:
		AccountClient.Result.OKAY: await profile()
		AccountClient.Result.OFFLINE: offline()
		AccountClient.Result.STORAGE_ERROR: show_login("Secure storage is unavailable. Please sign in again.")
		_: invalidate_session("Reconnect and sign in again. Saved attempts stay on this device.")

func resume_session() -> void:
	if busy: return
	busy = true
	reconnecting = using_saved_data and student_view and current_screen != workspace.get_node("%Offline")
	if reconnecting:
		resize_account()
	else:
		show_session_check("Connecting your account", "Checking your saved sign-in.")
	await finish_auth(await client.refresh())
	reconnecting = false
	resize_account()
	busy = false

func profile() -> void:
	var result := await client.api("account")
	if result.status in TRANSIENT_ACCOUNT_STATUSES and not client.has_verified_student():
		await get_tree().create_timer(0.6).timeout
		result = await client.api("account")
	if result.status in TRANSIENT_ACCOUNT_STATUSES and client.has_verified_student():
		offline()
		return
	if result.status in TRANSIENT_ACCOUNT_STATUSES:
		page(auth_flow.get_node("%AccountRetry"))
		return
	if result.status != 200 or not result.data is Dictionary:
		if OS.is_debug_build():
			print("Safety First account check failed. HTTP status: ", result.status)
		if result.status in [401, 403]:
			invalidate_session("Could not confirm your account. Reconnect and sign in again.")
		else:
			show_login("Could not confirm your account. Reconnect and sign in again.")
		return
	var user: Dictionary = result.data
	if user.get("role", "") == "teacher":
		sign_out()
		notice("Teacher accounts use the web dashboard.", true)
	elif user.get("status","") != "active":
		if not client.forget_verified_student():
			invalidate_session("Secure storage is unavailable. Please sign in again.")
			return
		clear_student_view()
		await choose_org()
	elif user.get("role","") == "student":
		if not client.remember_student(user.id):
			sign_out()
			return
		var destination := student_destination if using_saved_data else "Modules"
		set_saved_data_mode(false)
		var previous_profile: Variant = client.cached("account")
		if previous_profile is Dictionary and previous_profile.get("organization") != user.get("organization"):
			client.clear_cached_classes()
			reset_class_cache()
		set_student_profile(user)
		client.cache_profile(user)
		if classes_loaded_at == -1:
			restore_cached_classes()
		if reconnecting and current_screen == workspace.get_node("%AccountSettings"):
			_fill_profile(current_screen)
		elif reconnecting and current_screen == class_details_screen:
			resize_account()
		elif reconnecting and current_screen == student_pages.get_node("Modules"):
			resize_account()
		else:
			open_student_destination(destination, true)
	else:
		invalidate_session("This account cannot access the student app.")

func set_student_profile(user: Dictionary) -> void:
	if student_profile.get("id") != user.get("id"):
		reset_class_cache()
	student_profile = user
	var initials := ""
	for word in str(user.displayName).split(" ", false):
		if word.left(1).is_valid_identifier(): initials += word.left(1)
		if initials.length() >= 2: break
	student_avatar.text = initials.to_upper() if not initials.is_empty() else "SF"
	student_avatar.get_popup().set_item_disabled(0, false)

func update_student_tabs() -> void:
	student_nav.select_destination(student_destination)

func open_student_destination(destination: String, from_session := false) -> void:
	if busy and not from_session:
		update_student_tabs()
		return
	if destination == "Modules" and current_screen == student_pages.get_node("Modules") and student_view:
		return
	if destination == "Modules":
		student_pages.get_node("Modules/Guest").hide()
		student_pages.get_node("Modules/Manual").show()
		student_pages.get_node("Modules/Catalog").prepare(self, client.cache_scope())
	student_destination = "Modules" if destination == "Manual" else destination
	update_student_tabs()
	if destination == "Classes":
		show_classes()
	else:
		var screen := student_pages.get_node(destination) as Control
		if current_screen != screen:
			page(screen, true)
	if destination == "Progress":
		_refresh_progress()
	if from_session:
		_sync_hot_work()


func _choose_hot_work() -> void:
	if busy or is_instance_valid(_tutorial):
		return
	_chosen_scope = client.cache_scope()
	if _chosen_scope.is_empty():
		notice("Sign in to save a hot-work attempt.", true)
		return
	var saved: Array = _hirac_store.list_checkpoints(_chosen_scope, "hot-work")
	_chosen_checkpoint = {}
	for index in range(saved.size() - 1, -1, -1):
		var checkpoint: Dictionary = saved[index].checkpoint
		if _chosen_checkpoint.is_empty() or checkpoint.stage != "complete":
			_chosen_checkpoint = checkpoint
		if checkpoint.stage != "complete":
			break
	if _chosen_checkpoint.is_empty():
		_open_hot_work(true)
		return
	var finished: bool = _chosen_checkpoint.stage == "complete"
	$HotWorkPicker.ok_button_text = "Review assessment" if finished else "Resume"
	_new_attempt_button.text = "Start new" if finished else "Start over"
	$HotWorkPicker.dialog_text = "Review the last assessment or start a new attempt." if finished else (
		"Resume with your saved answers, or discard this unfinished attempt and start over."
	)
	$HotWorkPicker.popup_centered()


func _open_hot_work(start_new: bool) -> void:
	if is_instance_valid(_tutorial) or _chosen_scope.is_empty() or client.cache_scope() != _chosen_scope:
		return
	if start_new and not _chosen_checkpoint.is_empty() and _chosen_checkpoint.stage != "complete":
		if not _hirac_store.discard_checkpoint(_chosen_scope, "hot-work", _chosen_checkpoint.attempt_id):
			notice("Could not discard the draft. Your saved answers are still available.", true)
			return
	var level := HotWork.instantiate()
	level.account_launch = true
	var resume_id: String = "" if start_new else _chosen_checkpoint.get("attempt_id", "")
	if not level.configure_checkpoint(_chosen_scope, _hirac_store, resume_id):
		level.free()
		notice("This checkpoint could not be opened with the available case version.", true)
		return
	_tutorial = level
	level.exit_requested.connect(_close_hot_work)
	level.attempt_completed.connect(_sync_hot_work)
	_hirac_sync.confirmation_saved.connect(level.refresh_confirmation)
	hide()
	get_parent().add_child(level)
	_sync_hot_work()


func _close_hot_work() -> void:
	if not is_instance_valid(_tutorial):
		return
	_tutorial.tree_exited.connect(func():
		_tutorial = null
		_refresh_progress()
		show()
		configure_scale()
	, CONNECT_ONE_SHOT)
	_tutorial.queue_free()


func _review_hot_work(id: String) -> void:
	_chosen_scope = client.cache_scope()
	if busy or _chosen_scope.is_empty() or is_instance_valid(_tutorial):
		return
	_chosen_checkpoint = _hirac_store.load_checkpoint(_chosen_scope, "hot-work", id)
	if _chosen_checkpoint.get("stage") == "complete":
		_open_hot_work(false)


func _refresh_progress(syncing := false) -> void:
	var progress := student_pages.get_node("Progress")
	if current_screen != progress:
		return
	var scope: String = client.cache_scope()
	if scope.is_empty():
		progress.clear_records()
		return
	progress.present(_hirac_store.list_checkpoints(scope, "hot-work"), syncing or _hirac_sync.busy)


func _sync_hot_work(manual := false) -> void:
	var scope: String = client.cache_scope()
	if busy or scope.is_empty() or _hirac_sync.busy:
		return
	var entries: Array = _hirac_store.list_checkpoints(scope, "hot-work")
	if not entries.any(func(entry): return entry.status in ["pending", "blocked"] and entry.checkpoint.stage == "complete"):
		_refresh_progress()
		return
	_refresh_progress(true)
	await _hirac_sync.flush(client, _hirac_store)
	if client.cache_scope() != scope:
		return
	_refresh_progress()
	if manual and current_screen == student_pages.get_node("Progress"):
		var remaining: Array = _hirac_store.list_checkpoints(scope, "hot-work")
		if remaining.any(func(entry): return entry.status == "pending" and entry.checkpoint.stage == "complete"):
			notice("Your work is saved on this device. Check the message under your score.", true)

func show_classes() -> void:
	if current_screen != classes_screen:
		page(classes_screen, true)
	if not using_saved_data and (classes_loaded_at == -1 or Time.get_ticks_msec() - classes_loaded_at >= CLASS_REFRESH_MS):
		load_enrollments()

func refresh_classes() -> void:
	if busy or using_saved_data or current_screen != classes_screen: return
	await load_enrollments(true)

func _update_back_action() -> void:
	if OS.has_feature("android") and is_visible_in_tree():
		get_tree().quit_on_go_back = not (join_sheet.visible or detail_bar.visible or guest_back.visible
			or current_screen == student_pages.get_node("Manual"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and is_visible_in_tree():
		_go_back()

func _go_back() -> bool:
	if join_sheet.visible:
		close_join_sheet()
	elif current_screen == student_pages.get_node("Manual"):
		open_student_destination("Modules")
	elif detail_bar.visible:
		close_detail_screen()
	elif guest_back.visible:
		show_welcome()
	else:
		return false
	return true

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _go_back():
		get_viewport().set_input_as_handled()
		return
	if join_sheet.visible:
		if not busy:
			handle_join_drag(event)
		return
	if current_screen != classes_screen or using_saved_data or busy or class_loading:
		pull_index = -1
		pull_hint.hide()
		return
	var drag := event as InputEventScreenDrag
	if drag != null and pull_index != -1 and drag.index == pull_index:
		var movement := drag.position - pull_start
		pull_hint.visible = movement.y > 14 and movement.y > absf(movement.x)
		pull_hint.text = "Release to refresh" if movement.y >= PULL_THRESHOLD else "Pull down to refresh"
		return
	var touch := event as InputEventScreenTouch
	if touch == null: return
	if touch.pressed:
		if pull_index == -1 and scroll.scroll_vertical == 0 and scroll.get_global_rect().has_point(touch.position):
			pull_start = touch.position
			pull_index = touch.index
	elif touch.index == pull_index:
		pull_index = -1
		pull_hint.hide()
		var distance := touch.position - pull_start
		if not touch.canceled and distance.y >= PULL_THRESHOLD and distance.y > absf(distance.x):
			refresh_classes()

func show_account_settings() -> void:
	var settings := workspace.get_node("%AccountSettings") as Control
	if current_screen == settings: return
	account_return_screen = current_screen
	page(settings, true)
	_fill_profile(settings)

func _fill_profile(settings: Control) -> void:
	settings.get_node("Columns/Info/Email/Value").text = str(student_profile.get("email", "")) if student_profile.get("email") else "Unavailable"
	settings.get_node("Columns/Info/Role/Badge/Value").text = str(student_profile.get("role", "")).capitalize()
	var organization: Variant = student_profile.get("organization")
	settings.get_node("Columns/Info/Organization/Value").text = str(organization.get("name", "")) if organization is Dictionary else "Unavailable"
	profile_name.text = str(student_profile.get("displayName", ""))
	update_character_count(profile_name)
	set_field_error(profile_name, "")

func set_module_detail_title(title: String) -> void:
	module_detail_title = title
	if is_node_ready():
		resize_account()


func close_detail_screen() -> void:
	if current_screen == student_pages.get_node("Modules") and not module_detail_title.is_empty():
		student_pages.get_node("Modules/Catalog").close_details()
	elif current_screen == class_details_screen:
		show_classes()
		scroll.set_deferred("scroll_vertical", class_details_return_scroll)
	else:
		close_account_settings()

func close_account_settings() -> void:
	if busy: return
	if account_return_screen == classes_screen:
		show_classes()
	elif is_instance_valid(account_return_screen):
		page(account_return_screen, true)

func save_profile() -> void:
	if busy or using_saved_data: return
	var display_name := profile_name.text.strip_edges()
	if display_name.is_empty():
		set_field_error(profile_name, "Enter your display name.")
		profile_name.grab_focus()
		return
	busy = true
	var result := await client.api("account", HTTPClient.METHOD_PATCH, {"displayName": display_name})
	busy = false
	if current_screen != workspace.get_node("%AccountSettings"): return
	if result.status == 200 and result.data is Dictionary:
		set_student_profile(result.data)
		client.cache_profile(result.data)
		notice("Profile saved.")
	else:
		notice("Could not save your profile. Try again.", true)

func clear_class_rows() -> void:
	for section_name in ["Enrolled", "Requests", "Archived"]:
		clear_class_section(section_name)

func clear_class_section(section_name: String) -> void:
	var section := classes_screen.get_node(section_name) as VBoxContainer
	var rows := section.get_node("Rows")
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	section.hide()

func reset_class_cache() -> void:
	class_load_generation += 1
	class_loading = false
	classes_loaded_at = -1
	has_cached_classes = false
	active_class_rows.clear()
	archived_class_rows.clear()
	clear_class_rows()
	enrollment_status.hide()
	classes_screen.get_node("Loading").hide()
	class_code.clear()
	update_character_count(class_code)
	set_field_error(class_code, "")

func load_enrollments(show_refresh := false) -> void:
	if class_loading: return
	class_loading = true
	var generation := class_load_generation
	var loading := classes_screen.get_node("Loading") as Control
	var first_load := classes_loaded_at == -1
	var needs_skeleton := first_load and not has_cached_classes
	loading.visible = needs_skeleton or show_refresh
	loading.get_node("Skeleton").visible = needs_skeleton
	loading.get_node("Progress").visible = show_refresh and not needs_skeleton
	loading.get_node("Progress").text = "Refreshing classes..."
	if needs_skeleton:
		enrollment_status.hide()

	var active := await client.api("classes")
	if generation != class_load_generation: return
	if reject_class_access(active.status): return
	if active.status == 0 and client.has_verified_student():
		class_loading = false
		loading.hide()
		offline()
		return
	var active_ok: bool = active.status == 200 and active.data is Array
	if active_ok:
		client.cache_classes("classes", active.data)
		if active_class_rows != active.data:
			apply_class_rows(active.data, false)
		loading.get_node("Skeleton").hide()
		loading.visible = show_refresh and not needs_skeleton

	var archived := await client.api("classes?archived=true")
	if generation != class_load_generation: return
	if reject_class_access(archived.status): return
	var archived_ok: bool = archived.status == 200 and archived.data is Array
	if archived_ok:
		client.cache_classes("classes?archived=true", archived.data)
		if archived_class_rows != archived.data:
			apply_class_rows(archived.data, true)
	if archived.status == 0 and client.has_verified_student():
		class_loading = false
		loading.hide()
		offline()
		return

	class_loading = false
	classes_loaded_at = Time.get_ticks_msec()
	loading.hide()
	enrollment_status.theme_type_variation = "AccountDescription"
	enrollment_status.text = ""
	if not active_ok or not archived_ok:
		enrollment_status.text = "Some classes could not load. Pull down to retry."
	elif not (classes_screen.get_node("Enrolled").visible or classes_screen.get_node("Requests").visible
		or classes_screen.get_node("Archived").visible):
		enrollment_status.text = "Enter your teacher's code to request access to a class."
	enrollment_status.visible = not enrollment_status.text.is_empty()

func apply_class_rows(rows: Array, archived: bool) -> void:
	if archived:
		archived_class_rows = rows.duplicate(true)
		clear_class_section("Archived")
		for classroom: Variant in rows:
			if classroom is Dictionary and classroom.get("status") == "approved":
				add_class_entry("Archived", classroom, "Archived - read-only", true)
		return
	active_class_rows = rows.duplicate(true)
	clear_class_section("Enrolled")
	clear_class_section("Requests")
	for classroom: Variant in rows:
		if not classroom is Dictionary: continue
		match classroom.get("status"):
			"approved": add_class_entry("Enrolled", classroom, "Enrolled", true)
			"pending": add_class_entry("Requests", classroom, "Pending approval", false)
			"denied": add_class_entry("Requests", classroom, "Request denied", false)

func restore_cached_classes() -> void:
	var active: Variant = client.cached("classes")
	var archived: Variant = client.cached("classes?archived=true")
	has_cached_classes = active is Array or archived is Array
	if active is Array:
		apply_class_rows(active, false)
	if archived is Array:
		apply_class_rows(archived, true)

func reject_class_access(status: int) -> bool:
	if status != 401 and status != 403: return false
	reset_class_cache()
	if status == 401:
		invalidate_session("Your session expired. Sign in again to view your classes.")
	else:
		client.clear_cached_classes()
		if current_screen == class_details_screen:
			page(classes_screen, true)
		classes_loaded_at = Time.get_ticks_msec()
		enrollment_status.text = "You do not have access to these class records."
		enrollment_status.theme_type_variation = "AccountErrorText"
		enrollment_status.show()
	return true

func add_class_entry(section_name: String, classroom: Dictionary, status: String, can_view: bool) -> void:
	var section := classes_screen.get_node(section_name) as VBoxContainer
	var entry := ClassEntry.instantiate()
	section.get_node("Rows").add_child(entry)
	section.show()
	var title := str(classroom.get("name", "Class"))
	var content := entry.get_node("Content")
	content.get_node("Title").text = title
	content.get_node("StatusBadge/Status").text = status
	if not can_view: return
	content.get_node("Banner").show()
	var codes := content.get_node("Codes") as HFlowContainer
	codes.show()
	set_code_badge(codes.get_node("CourseBadge"), "Course code", classroom.get("courseCode"))
	set_code_badge(codes.get_node("StubBadge"), "Stub code", classroom.get("stubCode"))
	codes.visible = codes.get_node("CourseBadge").visible or codes.get_node("StubBadge").visible

	var open_details := content.get_node("OpenDetails") as Button
	open_details.show()
	open_details.accessibility_name = "View class details for " + title
	open_details.pressed.connect(show_class_details.bind(classroom, status))

func show_class_details(classroom: Dictionary, status: String) -> void:
	if busy: return
	class_details_return_scroll = scroll.scroll_vertical
	class_details_screen.get_node("Title").text = str(classroom.get("name", "Class"))
	class_details_screen.get_node("Badges/Status/Value").text = status
	var course := class_details_screen.get_node("Badges/Course") as PanelContainer
	var stub := class_details_screen.get_node("Badges/Stub") as PanelContainer
	course.hide()
	stub.hide()
	set_code_badge(course, "Course code", classroom.get("courseCode"), "Course")
	set_code_badge(stub, "Stub code", classroom.get("stubCode"), "Stub")
	var instructor: Variant = classroom.get("teacherName")
	class_details_screen.get_node("Metadata/Fields/Instructor").text = instructor if instructor is String and not instructor.is_empty() else "Unavailable"
	var starts_on: Variant = classroom.get("startsOn")
	var ends_on: Variant = classroom.get("endsOn")
	var term: Variant = classroom.get("term")
	var schedule := str(term) if term is String and not term.is_empty() else "Unavailable"
	if starts_on is String and ends_on is String:
		schedule = "%s to %s" % [format_class_date(starts_on), format_class_date(ends_on)]
	class_details_screen.get_node("Metadata/Fields/Schedule").text = schedule
	page(class_details_screen, true)

func set_code_badge(badge: PanelContainer, label: String, value: Variant, short_label := "") -> void:
	if not value is String or value.is_empty(): return
	var caption := badge.get_node("Value") as Label
	caption.text = "%s: %s" % [label, value] if short_label.is_empty() else "%s %s" % [short_label, value]
	var font := caption.get_theme_font("font")
	var font_size := caption.get_theme_font_size("font_size")
	caption.custom_minimum_size.x = minf(font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2.0, 200.0)
	caption.tooltip_text = "%s: %s" % [label, value]
	caption.accessibility_name = caption.tooltip_text
	badge.show()

func format_class_date(value: String) -> String:
	var parts := value.split("-")
	if parts.size() != 3: return value
	var month := int(parts[1])
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
		"Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	if month < 1 or month > months.size(): return value
	return "%s %d, %s" % [months[month - 1], int(parts[2]), parts[0]]

func resize_join_sheet() -> void:
	var sheet_scroll := join_content.get_parent() as ScrollContainer
	var surface := join_layout.get_node("Sheet") as PanelContainer
	var padding := surface.get_theme_stylebox("panel").get_minimum_size()
	sheet_scroll.custom_minimum_size.y = minf(join_content.get_combined_minimum_size().y,
		maxf(join_sheet.size.y - padding.y - join_handle.get_combined_minimum_size().y, 0.0))

func open_join_sheet() -> void:
	if busy or using_saved_data: return
	join_feedback.hide()
	set_field_error(class_code, "")
	join_sheet.show()
	resize_join_sheet()
	join_sheet.modulate.a = 0.0
	set_join_offset(24.0)
	animate_join_home()
	join_animation.tween_property(join_sheet, "modulate:a", 1.0, 0.16)
	join_content.get_node("Header/Close").grab_focus()

func set_join_offset(distance: float) -> void:
	join_layout.offset_top = distance
	join_layout.offset_bottom = distance

func animate_join_home() -> void:
	if join_animation:
		join_animation.kill()
	join_animation = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	join_animation.tween_method(set_join_offset, join_layout.offset_top, 0.0, 0.20)

func handle_join_drag(event: InputEvent) -> void:
	var pointer := -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer = event.index
	elif event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION: return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
	else:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed and join_drag_pointer == -2 and join_handle.get_global_rect().has_point(event.position):
			join_drag_pointer = pointer
			join_drag_origin = event.position.y - join_layout.offset_top
			if join_animation:
				join_animation.kill()
			join_sheet.modulate.a = 1.0
		elif not event.pressed and join_drag_pointer == pointer:
			join_drag_pointer = -2
			var canceled: bool = event is InputEventScreenTouch and event.canceled
			if not canceled and join_layout.offset_top >= PULL_THRESHOLD:
				close_join_sheet()
			else:
				animate_join_home()
		else:
			return
	elif join_drag_pointer == pointer:
		set_join_offset(maxf(event.position.y - join_drag_origin, 0.0))
	else:
		return
	get_viewport().set_input_as_handled()

func close_join_sheet() -> void:
	if busy: return
	join_drag_pointer = -2
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	join_sheet.hide()
	join_button.grab_focus()

func request_enrollment() -> void:
	if busy or using_saved_data or not join_sheet.visible: return
	var value := class_code.text.strip_edges()
	if value.is_empty():
		set_field_error(class_code, "Enter the class code from your teacher.")
		class_code.grab_focus()
		return
	busy = true
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	var submit := join_content.get_node("Join") as Button
	submit.disabled = true
	submit.text = "Sending request..."
	join_feedback.hide()
	var reply := await client.api("classes/join", HTTPClient.METHOD_POST, {"code": value})
	submit.text = "Request class access"
	submit.disabled = false
	busy = false
	if current_screen != classes_screen: return
	if reply.status == 200 and reply.data is Dictionary:
		close_join_sheet()
		var status := str(reply.data.get("status", ""))
		match status:
			"pending": notice("Request sent. Your teacher will review it.")
			"approved": notice("Approved. You have access to this class.")
			_: notice("Enrollment status: " + status.capitalize())
		class_code.clear()
		update_character_count(class_code)
		class_load_generation += 1
		class_loading = false
		await load_enrollments()
	elif reply.status in [401, 403]:
		close_join_sheet()
		reject_class_access(reply.status)
	elif reply.status == 400:
		set_field_error(class_code, "This class code is invalid or expired.")
	else:
		join_feedback.theme_type_variation = "AccountError"
		join_feedback.get_node("Message").text = "Could not join. Check your connection and try again."
		join_feedback.show()

func choose_org() -> void:
	show_session_check("Loading organizations", "Getting the organizations you can join.")
	var result := await client.api("account/organizations")
	if result.status != 200 or not result.data is Array:
		show_login("Unable to load organizations. Reconnect and sign in again.")
		return
	organizations = result.data
	onboarding_name.clear()
	update_character_count(onboarding_name)
	set_field_error(onboarding_name, "")
	set_field_error(org_picker, "")
	org_picker.clear()
	org_picker.add_item("Select organization")
	org_picker.set_item_disabled(0, true)
	org_picker.select(0)
	for org in organizations:
		var org_name := str(org.name)
		org_picker.add_item(org_name if org_name.length() <= 36 else org_name.left(35) + "…")
	workspace.get_node("%Organization/SchoolStep/Body/SelectedOrganization").hide()
	workspace.get_node("%Organization/SchoolStep/Body/Join").disabled = organizations.is_empty()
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
	setup.get_node("NameStep").visible = not choosing
	setup.get_node("SchoolStep").visible = choosing
	setup.get_node("SchoolStep/Body/Picker").visible = choosing and not organizations.is_empty()
	setup.get_node("SchoolStep/Body/SelectedOrganization").visible = choosing and org_picker.selected > 0
	setup.get_node("SchoolStep/Body/Join").visible = choosing and not organizations.is_empty()
	setup.get_node("SchoolStep/Body/Back").visible = choosing and not organizations.is_empty()
	setup.get_node("SchoolStep/Body/Reload").visible = organizations.is_empty()
	if not choosing:
		setup.get_node("NameStep/Body/Continue").grab_focus()

func select_organization(index: int) -> void:
	set_field_error(org_picker, "")
	var selected: Dictionary = organizations[index - 1]
	workspace.get_node("%Organization/SchoolStep/Body/SelectedOrganization").text = str(selected.name) + "\n" + str(selected.description)
	workspace.get_node("%Organization/SchoolStep/Body/SelectedOrganization").show()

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
	setup.get_node("SchoolStep/Body/Join").disabled = true
	setup.get_node("SchoolStep/Body/Join").text = "Joining..."
	setup.get_node("SchoolStep/Body/Back").disabled = true
	org_picker.disabled = true
	notice("Joining your organization…")
	var org: Dictionary = organizations[org_picker.selected - 1]
	var reply := await client.api("account/student", HTTPClient.METHOD_POST, {"organizationId": org.id, "displayName": display_name})
	setup.get_node("SchoolStep/Body/Join").disabled = false
	setup.get_node("SchoolStep/Body/Join").text = "Join organization"
	setup.get_node("SchoolStep/Body/Back").disabled = false
	org_picker.disabled = false
	if reply.status == 200:
		await profile()
	elif current_screen == workspace.get_node("%Organization"):
		notice("Unable to complete onboarding. Check your connection and retry.", true)
	busy = false

func set_saved_data_mode(enabled: bool) -> void:
	using_saved_data = enabled
	offline_chip.visible = student_view and enabled
	var menu := student_avatar.get_popup()
	var reconnect_index := menu.get_item_index(2)
	if enabled and reconnect_index == -1:
		menu.add_item("Reconnect", 2)
	elif not enabled and reconnect_index != -1:
		menu.remove_item(reconnect_index)
	join_button.disabled = enabled
	profile_name.editable = not enabled
	workspace.get_node("%AccountSettings/Columns/Edit/Save").disabled = enabled

func offline() -> void:
	set_saved_data_mode(true)
	var saved: Variant = client.cached("account")
	if saved is Dictionary and saved.get("id") == client.session.get("student_id") \
		and saved.get("role") == "student" and saved.get("status") == "active":
		set_student_profile(saved)
		if reconnecting:
			notice("Still offline. Check your connection and try again.", true)
			return
		classes_loaded_at = -1
		restore_cached_classes()
		open_student_destination(student_destination if student_view else "Modules", true)
		resize_account()
		enrollment_status.text = "" if has_cached_classes else "No class records have been saved on this device."
		enrollment_status.visible = not enrollment_status.text.is_empty()
		return
	student_avatar.get_popup().set_item_disabled(0, true)
	page(workspace.get_node("%Offline"), true)
	notice("No downloaded cases are available.")

func invalidate_session(message: String) -> void:
	if not client.clear_session(false):
		show_sign_out_retry()
		return
	clear_student_view()
	show_login(message)

func show_sign_out_retry() -> void:
	page(workspace.get_node("%SignOutRetry"))
	notice("Secure storage could not be cleared. Try signing out again.", true)

func request_sign_out() -> void:
	if not busy:
		sign_out()

func sign_out() -> void:
	if not client.clear_session():
		show_sign_out_retry()
		return
	clear_student_view()
	show_login()

func clear_student_view() -> void:
	student_pages.get_node("Progress").clear_records()
	student_destination = "Modules"
	set_saved_data_mode(false)
	reset_class_cache()
	student_profile = {}
	account_return_screen = null
	student_avatar.text = "SF"
