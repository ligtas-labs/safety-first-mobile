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
		return {"status": token_status, "data": null}

	func persist() -> bool:
		return true

func _initialize() -> void:
	call_deferred("verify_account_gate")

func verify_account_gate() -> void:
	var screen = load("res://ui/account/student_account.tscn").instantiate()
	screen.client.free()
	screen.client = AccountFixture.new()
	root.add_child(screen)
	var success := int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR
	success = success and screen.welcome.visible and not screen.scroll.visible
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
	onboarding.get_node("Continue").pressed.emit()
	success = success and shows(screen.panel, "Enter your display name.")
	screen.onboarding_name.text = "Synthetic Student"
	onboarding.get_node("Continue").pressed.emit()
	success = success and shows(screen.panel, "Choose your organization")
	screen.org_picker.select(1)
	screen.org_picker.item_selected.emit(1)
	onboarding.get_node("Back").pressed.emit()
	success = success and shows(screen.panel, "What should we call you?")
	success = success and screen.onboarding_name.text == "Synthetic Student"
	onboarding.get_node("Continue").pressed.emit()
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

	screen.client.account = {"status": "active", "role": "student", "id": "fixture-student",
		"displayName": "Synthetic Student", "email": "student@example.test", "organization": {"name": "Synthetic School"}}
	screen.client.hold_classes = true
	await screen.profile()
	success = success and shows(screen.panel, "Dashboard") and screen.client.class_fetches == 0
	await process_frame
	success = success and screen.tabs.get_child_count() == 5
	for tab: Button in screen.tabs.get_children():
		success = success and tab.size.x >= 44 and tab.size.y >= 44 and tab.size.y <= 56
	screen.open_student_destination("Modules")
	success = success and shows(screen.panel, "Modules")
	screen.student_pages.get_node("Modules/Manual").pressed.emit()
	success = success and shows(screen.panel, "Training manual")
	screen.open_student_destination("Assignments")
	success = success and shows(screen.panel, "Assignments")
	screen.open_student_destination("Progress")
	success = success and shows(screen.panel, "My progress")
	screen.classes_tab.pressed.emit()
	var classes: Control = screen.workspace.get_node("%Classes")
	success = success and classes.get_node("Loading/Skeleton").is_visible_in_tree()
	screen.client.hold_classes = false
	screen.client.release_classes.emit()
	success = success and not classes.get_node("Loading").visible
	success = success and screen.classes_screen.get_node("OpenJoin").is_visible_in_tree()
	success = success and shows(screen.panel, "My classes")
	var enrolled: Node = classes.get_node("Enrolled/Rows").get_child(0)
	var requests: Node = classes.get_node("Requests/Rows")
	var archived: Node = classes.get_node("Archived/Rows").get_child(0)
	success = success and shows(classes, "Site Safety") and shows(classes, "Past Class")
	success = success and shows(classes, "Pending approval") and shows(classes, "Request denied")
	success = success and not shows(classes, "Revoked Practice")
	success = success and requests.get_child_count() == 2
	success = success and not requests.get_child(0).get_node("Content/Toggle").visible
	success = success and archived.get_node("Content/StatusBadge/Status").text.begins_with("Archived")
	enrolled.get_node("Content/Toggle").pressed.emit()
	success = success and enrolled.get_node("Content/Details").visible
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
	classes.get_node("OpenJoin").pressed.emit()
	await create_timer(0.25).timeout
	var sheet_rect: Rect2 = screen.join_sheet.get_global_rect()
	var input_rect: Rect2 = screen.class_code.get_global_rect()
	success = success and screen.class_code.is_visible_in_tree() and sheet_rect.encloses(input_rect)
	drag_sheet(screen, 20)
	await create_timer(0.25).timeout
	success = success and screen.join_sheet.visible and is_zero_approx(screen.join_layout.offset_top)
	drag_sheet(screen, 82)
	success = success and not screen.join_sheet.visible
	classes.get_node("OpenJoin").pressed.emit()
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
	screen.classes_tab.pressed.emit()
	success = success and screen.client.class_fetches == fetch_count and shows(classes, "Site Safety")
	screen.classes_loaded_at = Time.get_ticks_msec() - screen.CLASS_REFRESH_MS
	screen.client.hold_classes = true
	screen.student_avatar.get_popup().id_pressed.emit(0)
	screen.classes_tab.pressed.emit()
	success = success and screen.class_loading
	success = success and shows(classes, "Site Safety")
	success = success and not classes.get_node("Loading/Skeleton").visible
	screen.student_avatar.get_popup().id_pressed.emit(0)
	success = success and shows(screen.panel, "Account settings")
	screen.client.hold_classes = false
	screen.client.release_classes.emit()
	screen.classes_tab.pressed.emit()
	success = success and screen.client.class_fetches == fetch_count + 1
	success = success and not classes.get_node("Loading").visible
	success = success and screen.student_app_bar.visible
	success = success and screen.student_nav.visible and screen.classes_tab.button_pressed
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
	success = success and shows(screen.panel, "Account settings") and not shows(screen.panel, "Class code")
	success = success and shows(screen.panel, "Display name")
	success = success and shows(screen.panel, "student@example.test")
	success = success and shows(screen.panel, "Student") and shows(screen.panel, "Synthetic School")
	success = success and not screen.student_nav.visible
	screen.profile_name.text = " Updated Student "
	await screen.save_profile()
	success = success and shows(screen.panel, "Profile saved.")
	success = success and screen.student_profile.displayName == "Updated Student"
	screen.workspace.get_node("%AccountSettings/Back").pressed.emit()
	success = success and screen.student_nav.visible and shows(screen.panel, "My classes")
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
