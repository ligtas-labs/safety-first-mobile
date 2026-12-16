extends SceneTree

class AccountFixture extends "res://systems/account/account_client.gd":
	func _ready() -> void:
		config = {"auth_url":"https://auth.example.test", "api_origin":"https://api.example.test", "client_id":"fixture", "web_origin":"https://web.example.test"}

	var profile_status := 200
	var account := {"status": "needsOnboarding"}
	var token_status := 0
	var organization_rows: Array = []
	signal release_classes
	var hold_classes := false
	var class_fetches := 0
	var class_status := 200
	var class_rows: Array = [
		{"name": "Site Safety", "status": "approved", "teacherName": "Sample Teacher",
			"courseCode": "ENGG 1030", "stubCode": "749", "term": "Term 1"},
		{"name": "Pending Practice", "status": "pending"},
		{"name": "Denied Practice", "status": "denied"},
		{"name": "Revoked Practice", "status": "revoked"},
	]

	func api(path: String, _method := HTTPClient.METHOD_GET, _data := {}) -> Dictionary:
		match path:
			"account":
				if _method == HTTPClient.METHOD_PATCH and profile_status == 200:
					account["displayName"] = _data["displayName"]
				return {"status": profile_status, "data": account}
			"account/organizations":
				return {"status": 200, "data": organization_rows}
			"classes":
				class_fetches += 1
				if hold_classes:
					await release_classes
				return {"status": class_status, "data": class_rows}
			"classes?archived=true":
				return {"status": 200, "data": [{"name": "Past Class", "status": "approved", "term": "Term 1"}]}
			"classes/join":
				if _method != HTTPClient.METHOD_POST or _data.get("code") != "VALID-CODE":
					return {"status": 400, "data": null}
				class_rows.append({"name": "New Request", "status": "pending"})
				return {"status": 200, "data": {"status": "pending"}}
		return {"status": 200, "data": []}

	func send(_url: String, _headers: PackedStringArray, _method: HTTPClient.Method, _body := "") -> Dictionary:
		if token_status == 200:
			return {"status": 200, "data": {"access_token": "fixture-access-token"}}
		return {"status": token_status, "data": null}

	func persist() -> bool:
		return true

func _initialize() -> void:
	call_deferred("verify_account_gate")

func verify_account_gate() -> void:
	for path in ["account/welcome", "account/display_name_step", "account/organization_step",
			"modules/catalog", "modules/height_details", "modules/hot_work_details", "modules/progress"]:
		var preview = load("res://ui/" + path + ".tscn").instantiate()
		if preview.theme == null or preview.size.x < 300:
			push_error("Missing standalone theme or preview width in " + path)
			quit(1)
			return
		preview.free()
	var screen = load("res://ui/account/student_account.tscn").instantiate()
	screen.client.free()
	screen.client = AccountFixture.new()
	screen.client.cache.path = "user://account-ui-fixture-%d.sqlite" % OS.get_process_id()
	root.add_child(screen)
	var success := int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR
	success = success and screen.welcome.visible and not screen.scroll.visible
	if OS.is_debug_build():
		screen.welcome.get_node("Layout/Practice").pressed.emit()
		success = success and screen.student_pages.get_node("Modules/Guest").is_visible_in_tree()
		success = success and not screen.student_nav.visible and screen.client.session.is_empty()
		success = success and screen.student_pages.get_node("Modules/Catalog").store.scope == "debug-guest-v1"
		screen.guest_back.pressed.emit()
		success = success and screen.welcome.visible
	screen.welcome.get_node("Layout/SignIn").pressed.emit()
	success = success and not screen.welcome.visible and screen.scroll.visible
	success = success and shows(screen.panel, "Connect to the internet and sign in to join your classes.")
	success = success and not shows(screen.panel, "Class code")
	success = success and not screen.student_app_bar.visible and not screen.student_nav.visible
	screen.show_welcome()
	screen.show_session_check("Signing in", "Checking your saved session.")
	success = success and shows(screen.panel, "Signing in")
	success = success and not screen.auth_flow.get_node("%Login").is_visible_in_tree()
	screen.show_login()
	success = success and not shows(screen.panel, "Signing in")
	var auth_button := screen.auth_flow.get_node("%Login/Authenticate") as Button
	var normal := auth_button.get_theme_stylebox("normal") as StyleBoxFlat
	var pressed := auth_button.get_theme_stylebox("pressed") as StyleBoxFlat
	var focus := auth_button.get_theme_stylebox("focus") as StyleBoxFlat
	var disabled := auth_button.get_theme_stylebox("disabled") as StyleBoxFlat
	success = success and normal.border_width_bottom > pressed.border_width_bottom
	success = success and pressed.content_margin_top > normal.content_margin_top
	success = success and normal.get_minimum_size().is_equal_approx(pressed.get_minimum_size())
	success = success and focus.border_width_top > 0 and disabled.bg_color != normal.bg_color
	screen.busy = true
	success = success and auth_button.disabled
	screen.busy = false
	success = success and not auth_button.disabled

	await screen.profile()
	success = success and shows(screen.panel, "Choose your organization") and not shows(screen.panel, "Class code")
	screen.client.organization_rows = [{"id": "school", "name": "Synthetic School", "description": ""}]
	await screen.profile()
	success = success and shows(screen.panel, "What should we call you?")
	var onboarding := screen.workspace.get_node("%Organization") as Control
	onboarding.get_node("NameStep/Body/Continue").pressed.emit()
	success = success and shows(screen.panel, "Enter your display name.")
	screen.onboarding_name.text = "Synthetic Student"
	onboarding.get_node("NameStep/Body/Continue").pressed.emit()
	success = success and shows(screen.panel, "Choose your organization")
	screen.org_picker.select(1)
	screen.org_picker.item_selected.emit(1)
	onboarding.get_node("SchoolStep/Body/Back").pressed.emit()
	success = success and shows(screen.panel, "What should we call you?")
	success = success and screen.onboarding_name.text == "Synthetic Student"
	onboarding.get_node("NameStep/Body/Continue").pressed.emit()
	success = success and screen.org_picker.selected == 1
	screen.client.profile_status = 500
	screen.client.session = {"access_token": "fixture", "refresh_token": "fixture"}
	await screen.profile()
	success = success and shows(screen.panel, "Could not reach Safety First")
	success = success and screen.client.session.get("refresh_token") == "fixture"
	success = success and not shows(screen.panel, "Class code")
	screen.client.profile_status = 403
	await screen.profile()
	success = success and screen.auth_flow.get_node("%Login").is_visible_in_tree() and not shows(screen.panel, "Class code")
	screen.client.profile_status = 200

	screen.client.session = {"student_id": "fixture-student", "refresh_token": "fixture"}
	await screen.resume_session()
	success = success and screen.workspace.get_node("%Offline").is_visible_in_tree() and not shows(screen.panel, "Class code")
	success = success and screen.client.session.get("student_id") == "fixture-student"

	screen.client.token_status = 401
	await screen.resume_session()
	success = success and shows(screen.panel, "Reconnect and sign in again. Saved attempts stay on this device.")
	success = success and not shows(screen.panel, "Class code")

	screen.client.session = {"refresh_token": "new-fixture-token"}
	screen.client.account = {"status": "active", "role": "student", "id": "fixture-student",
		"displayName": "Synthetic Student", "email": "student@example.test", "organization": {"name": "Synthetic School"}}
	screen.client.hold_classes = true
	await screen.profile()
	success = success and screen.student_destination == "Modules" and shows(screen.workspace, "Modules") and screen.client.class_fetches == 0
	await process_frame
	success = success and screen.student_nav.get_node("Tabs").get_child_count() == 4
	for tab: Button in screen.student_nav.get_node("Tabs").get_children():
		success = success and tab.size.x >= 44 and tab.size.y >= 44 and tab.size.y <= 56
	var inset_bottom: float = screen.size.y - screen.student_nav.get_global_rect().end.y
	if inset_bottom < 10:
		push_error("Bottom navigation needs a floating inset")
		quit(1)
		return
	var previous_size := root.size
	root.size = Vector2i(800, 360)
	for frame in 6: await process_frame
	var dock: Rect2 = screen.navigation.get_node("Surface").get_global_rect()
	success = success and dock.encloses(screen.student_avatar.get_global_rect())
	success = success and dock.position.y >= 10 and dock.end.y <= screen.size.y - 10
	success = success and screen.student_nav.tabs.vertical and screen.navigation.get_index() == 0
	success = success and screen.navigation.get_global_rect().end.x <= screen.scroll.global_position.x
	success = success and screen.student_avatar.is_visible_in_tree()
	root.size = previous_size
	for frame in 6: await process_frame
	success = success and not screen.student_nav.tabs.vertical and screen.navigation.get_index() == 1
	screen.open_student_destination("Modules")
	success = success and shows(screen.workspace, "Modules")
	var catalog = screen.student_pages.get_node("Modules/Catalog")
	var fixture = catalog.Repository.new()
	fixture.path = "user://module-test-%s.sqlite" % Time.get_ticks_usec()
	success = success and fixture.open("fixture-student")
	catalog.store = fixture
	catalog._refresh()
	catalog.current = {"entered":true,"state":"initial","photos":{"initial/a":true,"initial/b":true,"initial/c":true}}
	catalog._progress()
	success = success and catalog.get_node("List/Height/Body/Progress/Meter/Bar").value == 1
	success = success and catalog.get_node("Details/%Progress/Circle/Count").text == "1 / 6"
	catalog.current = {"state":"reassessment","records":[]}
	catalog._progress()
	success = success and catalog.get_node("Details/%Progress/Circle/Count").text == "3 / 6"
	catalog.current.records = ["log", "plate", "permit"]
	catalog.current.reassessment = {"identified": ["equipment"]}
	catalog._progress()
	success = success and catalog.get_node("Details/%Progress/Circle/Count").text == "5 / 6"
	catalog._refresh()
	catalog.get_node("%OpenTutorialCard").pressed.emit()
	success = success and catalog.get_node("Workshop/%Tutorial").is_visible_in_tree() and screen.detail_bar.visible
	screen.detail_bar.get_node("Row/Back").pressed.emit()
	catalog.get_node("%OpenHeight").pressed.emit()
	success = success and catalog.get_node("Details/%Play").is_visible_in_tree() and not catalog.get_node("List").visible and screen.detail_bar.visible
	catalog.get_node("Details/%HistoryTab").pressed.emit()
	success = success and catalog.get_node("Details/%HistoryPanel").visible
	catalog.get_node("Details/%OverviewTab").pressed.emit()
	success = success and catalog.get_node("Details/%OverviewPanel").visible
	catalog.get_node("Details/%Play").pressed.emit()
	await process_frame
	success = success and not screen.visible and catalog.scene != null
	if catalog.scene:
		var attempt_id = catalog.scene.run.id
		catalog.scene._action(0)
		catalog.scene.pause_game()
		catalog.scene._action(1)
		catalog.scene._action(0)
		await process_frame
		success = success and screen.visible and catalog.current.get("id") == attempt_id
		success = success and catalog.get_node("Details/%Play").text == "Continue case"
	fixture.db.close_db()
	fixture.db = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture.path))
	screen.detail_bar.get_node("Row/Back").pressed.emit()
	screen.student_pages.get_node("Modules/Manual").pressed.emit()
	success = success and shows(screen.workspace, "Training manual")
	screen.open_student_destination("Assignments")
	success = success and shows(screen.workspace, "Assignments")
	screen.open_student_destination("Progress")
	success = success and shows(screen.workspace, "My progress")
	screen.student_nav.get_node("Tabs/Classes").pressed.emit()
	for frame in 3: await process_frame
	success = success and screen.join_button.global_position.y >= screen.page_bar.global_position.y + 10
	var classes: Control = screen.workspace.get_node("%Classes")
	success = success and classes.get_node("Loading/Skeleton").is_visible_in_tree()
	screen.client.hold_classes = false
	screen.client.release_classes.emit()
	success = success and not classes.get_node("Loading").visible
	success = success and screen.join_button.is_visible_in_tree()
	success = success and shows(screen.workspace, "My classes")
	var enrolled: Node = classes.get_node("Enrolled/Rows").get_child(0)
	var requests: Node = classes.get_node("Requests/Rows")
	var archived: Node = classes.get_node("Archived/Rows").get_child(0)
	success = success and shows(classes, "Site Safety") and shows(classes, "Past Class")
	success = success and shows(classes, "Pending approval") and shows(classes, "Request denied")
	success = success and not shows(classes, "Revoked Practice")
	success = success and requests.get_child_count() == 2
	success = success and not requests.get_child(0).get_node("Content/OpenDetails").visible
	success = success and archived.get_node("Content/StatusBadge/Status").text.begins_with("Archived")
	enrolled.get_node("Content/OpenDetails").pressed.emit()
	success = success and screen.class_details_screen.is_visible_in_tree() and not classes.visible
	success = success and shows(screen.class_details_screen, "Sample Teacher")
	await process_frame
	var detail_badges := screen.class_details_screen.get_node("Badges") as HFlowContainer
	success = success and detail_badges.get_line_count() == 1
	success = success and shows(detail_badges, "Course ENGG 1030") and shows(detail_badges, "Stub 749")
	success = success and shows(screen.detail_bar, "Class details") and not screen.student_nav.visible
	screen.detail_bar.get_node("Row/Back").pressed.emit()
	success = success and classes.is_visible_in_tree() and not screen.class_details_screen.visible
	archived.get_node("Content/OpenDetails").pressed.emit()
	success = success and shows(screen.class_details_screen, "Archived - read-only")
	screen.detail_bar.get_node("Row/Back").pressed.emit()
	success = success and enrolled.get_node("Content/Codes/StubBadge/Value").text == "Stub code: 749"
	success = success and enrolled.get_node("Content/Codes/CourseBadge/Value").text == "Course code: ENGG 1030"
	screen.client.class_status = 403
	await screen.refresh_classes()
	success = success and not shows(classes, "Site Safety") and not shows(classes, "Past Class")
	screen.client.class_status = 200
	await screen.refresh_classes()
	success = success and shows(classes, "Site Safety")
	success = success and screen.student_avatar.get_popup().item_count == 2
	success = success and not screen.class_code.is_visible_in_tree()
	screen.join_button.pressed.emit()
	await create_timer(0.25).timeout
	var sheet_rect: Rect2 = screen.join_sheet.get_global_rect()
	var input_rect: Rect2 = screen.class_code.get_global_rect()
	success = success and screen.class_code.is_visible_in_tree() and sheet_rect.encloses(input_rect)
	drag_sheet(screen, 20)
	await create_timer(0.25).timeout
	success = success and screen.join_sheet.visible and is_zero_approx(screen.join_layout.offset_top)
	drag_sheet(screen, 82)
	success = success and not screen.join_sheet.visible
	screen.join_button.pressed.emit()
	screen.class_code.text = "INVALID"
	await screen.request_enrollment()
	success = success and shows(screen.join_sheet, "This class code is invalid or expired.")
	success = success and screen.class_code.text == "INVALID"
	screen.class_code.text = " VALID-CODE "
	await screen.request_enrollment()
	success = success and screen.class_code.text.is_empty() and not screen.join_sheet.visible
	success = success and shows(classes, "New Request")
	await process_frame
	screen.scroll.scroll_vertical = 0
	var touch := InputEventScreenTouch.new()
	touch.position = screen.scroll.get_global_rect().position + Vector2(10, 12)
	touch.pressed = true
	screen._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.position = touch.position + Vector2(0, 76)
	screen._input(drag)
	success = success and screen.pull_hint.visible and screen.pull_hint.text == "Release to refresh"
	var before_pull: int = screen.client.class_fetches
	touch.pressed = false
	touch.position = drag.position
	screen._input(touch)
	success = success and not screen.pull_hint.visible and screen.client.class_fetches == before_pull + 1
	var fetch_count: int = screen.client.class_fetches
	screen.student_avatar.get_popup().id_pressed.emit(0)
	screen.student_nav.get_node("Tabs/Classes").pressed.emit()
	success = success and screen.client.class_fetches == fetch_count and shows(classes, "Site Safety")
	screen.classes_loaded_at = Time.get_ticks_msec() - screen.CLASS_REFRESH_MS
	screen.client.hold_classes = true
	screen.student_avatar.get_popup().id_pressed.emit(0)
	screen.student_nav.get_node("Tabs/Classes").pressed.emit()
	success = success and screen.class_loading
	success = success and shows(classes, "Site Safety")
	success = success and not classes.get_node("Loading").visible
	screen.student_avatar.get_popup().id_pressed.emit(0)
	success = success and shows(screen.detail_bar, "Account settings")
	screen.client.hold_classes = false
	screen.client.release_classes.emit()
	screen.student_nav.get_node("Tabs/Classes").pressed.emit()
	success = success and screen.client.class_fetches == fetch_count + 1
	success = success and not classes.get_node("Loading").visible
	success = success and screen.student_app_bar.visible
	success = success and screen.student_nav.visible and screen.student_nav.get_node("Tabs/Classes").button_pressed
	success = success and not screen.brand_pane.visible and not screen.compact_brand.visible
	screen.class_code.text = "TEST-CODE"
	screen.use_landscape_layout(true)
	success = success and screen.workspace.get_parent() == screen.landscape_layout.get_node("Mount")
	success = success and screen.class_code.text == "TEST-CODE"
	screen.use_landscape_layout(false)
	success = success and screen.workspace.get_parent() == screen.portrait_layout.get_node("Mount")
	success = success and screen.class_code.text == "TEST-CODE"
	success = success and screen.body_padding.get_theme_constant("margin_left") == 16
	success = success and screen.body_padding.get_theme_constant("margin_right") == 16
	screen.student_avatar.get_popup().id_pressed.emit(0)
	success = success and shows(screen.detail_bar, "Account settings") and not shows(screen.panel, "Class code")
	success = success and shows(screen.panel, "Display name")
	var count := screen.profile_name.get_parent().get_node("Count") as Label
	success = success and count.text.ends_with("/ 120")
	screen.profile_name.text = "A".repeat(120)
	screen.profile_name.text_changed.emit(screen.profile_name.text)
	success = success and count.text == "120 / 120  Limit reached"
	success = success and shows(screen.panel, "student@example.test")
	success = success and shows(screen.panel, "Student") and shows(screen.panel, "Synthetic School")
	await process_frame
	var role := screen.workspace.get_node("%AccountSettings/Columns/Info/Role") as HBoxContainer
	var role_value := role.get_node("Badge/Value") as Label
	success = success and role_value.size.x > 40
	success = success and role.get_node("Badge").position.x >= role.get_node("Label").size.x
	success = success and not screen.student_nav.visible
	screen.profile_name.text = " Updated Student "
	await screen.save_profile()
	success = success and shows(screen.panel, "Profile saved.")
	success = success and screen.student_profile.displayName == "Updated Student"
	screen.detail_bar.get_node("Row/Back").pressed.emit()
	success = success and screen.student_nav.visible and shows(screen.workspace, "My classes")
	screen.client.token_status = 0
	screen.clear_student_view()
	await screen.resume_session()
	success = success and screen.using_saved_data and shows(screen.workspace, "Modules")
	await process_frame
	var chip := screen.workspace.get_node("%OfflineChip") as Button
	success = success and chip.is_visible_in_tree() and chip.size.x < screen.workspace.size.x
	screen.open_student_destination("Classes")
	success = success and shows(screen.panel, "Site Safety") and shows(screen.panel, "Past Class")
	success = success and screen.join_button.disabled
	screen.student_avatar.get_popup().id_pressed.emit(0)
	success = success and shows(screen.panel, "student@example.test") and not screen.profile_name.editable
	screen.detail_bar.get_node("Row/Back").pressed.emit()
	success = success and shows(screen.workspace, "My classes")
	screen.client.class_rows = [{"name": "New online class", "status": "approved"}]
	screen.client.token_status = 200
	await screen.resume_session()
	success = success and not screen.using_saved_data and shows(screen.panel, "New online class")
	success = success and not shows(screen.panel, "Site Safety")
	success = success and not screen.join_button.disabled
	screen.busy = true
	screen.student_avatar.get_popup().id_pressed.emit(1)
	screen.auth_flow.get_node("%AccountRetry/SignOut").pressed.emit()
	for path in ["%Organization/SignOut", "%SignOutRetry/Retry"]:
		screen.workspace.get_node(path).pressed.emit()
	success = success and screen.client.session.get("student_id") == "fixture-student"
	screen.busy = false
	await screen.sign_out()
	success = success and screen.client.session.is_empty() and not shows(screen.panel, "Class code")
	success = success and not screen.student_app_bar.visible and not screen.student_nav.visible
	if FileAccess.file_exists(screen.client.cache.path):
		DirAccess.remove_absolute(screen.client.cache.path)
	if not success:
		push_error("Student account gate regression")
	quit(0 if success else 1)

func drag_sheet(screen, distance: float) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = screen.join_handle.get_global_rect().get_center()
	touch.pressed = true
	screen._input(touch)
	var motion := InputEventScreenDrag.new()
	motion.position = touch.position + Vector2(0, distance)
	screen._input(motion)
	touch.pressed = false
	touch.position = motion.position
	screen._input(touch)

func shows(panel: Control, text: String) -> bool:
	for child in panel.find_children("*", "Label", true, false):
		if child.is_visible_in_tree() and child.text == text:
			return true
	return false
