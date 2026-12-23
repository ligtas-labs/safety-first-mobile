extends SceneTree

const SCENE_PATH := "res://content/cases/hot_work/hirac_tutorial.tscn"
const WORKSHEET := preload("res://ui/shared/hirac/hirac_worksheet.tscn")
const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")
const AlternateCase := preload("res://tests/fixtures/hirac_alternate_case.gd")
const HiracSession := preload("res://systems/assessment/hirac_session.gd")
const SIZES := [
	Vector2i(1152, 648), Vector2i(1512, 648), Vector2i(844, 390),
	Vector2i(1152, 2048), Vector2i(400, 700),
]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _check_explanations()
	var scene := load(SCENE_PATH) as PackedScene
	if scene == null:
		push_error("LIG-76 tutorial scene is missing or invalid.")
		quit(1)
		return

	for size in SIZES:
		await _check_worksheet(scene, size)
	await _check_case_reuse()
	for size in [Vector2i(844, 390), Vector2i(640, 360), Vector2i(568, 320)]:
		await _check_phase_two(size)
	print("HIRAC acceptance checks: %d failures" % failures)
	quit(1 if failures else 0)


func _check_worksheet(scene: PackedScene, size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var tutorial := scene.instantiate()
	viewport.add_child(tutorial)
	await process_frame
	await process_frame

	tutorial.get_node("CameraLayer/ItemSelector/Camera").pressed.emit()
	var marker := tutorial.get_node_or_null("CameraLayer/TakePhoto") as Button
	_check(marker != null, "Phase 1 provides a camera shutter")
	if marker == null:
		viewport.free()
		return
	var open_button := tutorial.get_node_or_null("CameraLayer/ItemSelector/OpenWorksheet") as Button
	_check(open_button != null, "The HUD has a dedicated worksheet button")
	if open_button == null:
		viewport.free()
		return
	var worksheet: Control = tutorial.get_node("WorksheetLayer/HiracWorksheet")
	var close: Button = worksheet.get_node("%Close")
	var likelihood: OptionButton = worksheet.get_node("%Likelihood")
	var severity: OptionButton = worksheet.get_node("%Severity")
	var measure: OptionButton = worksheet.get_node("%Measure")
	var analysis_tab: Button = worksheet.get_node("%AnalysisTab")
	var control_tab: Button = worksheet.get_node("%ControlTab")
	var next: Button = worksheet.get_node("%Next")
	var score: Label = worksheet.get_node("%RiskResult")
	var scroll: ScrollContainer = worksheet.get_node("%Scroll")
	var screen := Rect2(Vector2.ZERO, Vector2(size))

	_check(screen.encloses(marker.get_global_rect()), "Camera shutter fits the viewport")
	_check(is_equal_approx(marker.get_global_rect().get_center().y, float(size.y) / 2.0), "The shutter stays on the middle right")
	_check(screen.encloses(open_button.get_global_rect()), "The worksheet button fits the viewport")
	var marker_position := marker.get_global_rect().get_center()
	var open_position := open_button.get_global_rect().get_center()
	_click(viewport, open_position)
	await process_frame
	await process_frame
	_check(worksheet.visible, "The HUD button opens the worksheet before a hazard is inspected")
	_check(worksheet.get_global_rect().is_equal_approx(screen), "Worksheet covers the viewport")
	_check(screen.encloses(close.get_global_rect()) and close.has_focus(), "Close fits and has focus")
	_check(worksheet.get_node("%Hazards").get_child_count() == 0, "No hazard tabs before capture")
	_check(worksheet.get_node("%GeneralSheet").is_visible_in_tree(), "An empty worksheet defaults to General")
	_check(worksheet.get_node("%GeneralTab").button_pressed, "General is selected before capture")
	_click(viewport, close.get_global_rect().get_center())
	var camera: Camera3D = tutorial.get_node("Player/Camera3D")
	var sparks: Node3D = tutorial.get_node("Workshop/SparksTarget")
	var cable: Node3D = tutorial.get_node("Workshop/CableTarget")
	var cabinet: Node3D = tutorial.get_node("Workshop/Cabinet")
	var hud = tutorial.get_node("CameraLayer")
	var aim_before := camera.global_rotation
	_drag_to_aim(viewport, screen.get_center(), Vector2(185, 0))
	_check(not camera.global_rotation.is_equal_approx(aim_before), "Dragging the view changes the camera aim")
	_click(viewport, marker_position)
	_check(not worksheet.visible and tutorial.identified_hazard_ids().is_empty(), "A shot clear of the hazard creates no tab")
	camera.look_at(cabinet.global_position)
	await physics_frame
	await physics_frame
	_check(hud.get_node("CameraMessage").text != "hazard in frame", "A non-hazard does not show ready feedback")
	var neutral_style: StyleBox = marker.get_theme_stylebox("normal")
	_click(viewport, marker_position)
	_check(not worksheet.visible and tutorial.identified_hazard_ids().is_empty(), "A non-hazard shot does not open the worksheet")
	camera.look_at(sparks.global_position)
	var obstruction := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.5
	shape.shape = box
	obstruction.add_child(shape)
	tutorial.add_child(obstruction)
	obstruction.global_position = camera.global_position.lerp(sparks.global_position, 0.3)
	await physics_frame
	await physics_frame
	_check(marker.get_theme_stylebox("normal") == neutral_style, "An obstacle keeps the shutter neutral")
	_click(viewport, marker_position)
	_check(not worksheet.visible and tutorial.identified_hazard_ids().is_empty(), "An obstacle blocks a shot aimed at a hazard")
	obstruction.free()
	await physics_frame
	await physics_frame
	_check(hud.get_node("CameraMessage").text == "Hazard in frame.", "A visible eligible hazard shows ready text")
	_check(marker.get_theme_stylebox("normal") != neutral_style, "The shutter changes appearance when a hazard is in frame")
	_check(hud.get_node("Reticle/Mark1").color.g > hud.get_node("Reticle/Mark1").color.r, "The aiming box turns green")
	_check(tutorial.identified_hazard_ids().is_empty(), "Aiming feedback alone does not identify a hazard")
	_click(viewport, marker_position)
	_check(not worksheet.visible, "The capture preview precedes the worksheet")
	var preview := hud.get_node_or_null("CapturePreview") as Control
	_check(preview != null and preview.visible, "A successful capture shows a snapshot animation")
	if preview != null:
		_check(preview.get_node("PhotoFrame/Photo").texture == HotWorkCase.DATA.hazards[0].photos[0], "The snapshot uses the supplied hazard photo")
		_check(screen.encloses(preview.get_node("PhotoFrame").get_global_rect()), "The snapshot frame fits the viewport")
	hud.capture_requested.emit()
	hud.worksheet_requested.emit(open_button)
	_check(not worksheet.visible and tutorial.identified_hazard_ids().size() == 1, "Repeated input cannot skip the preview or create another hazard")
	await _wait_for_worksheet(worksheet)
	_check(worksheet.visible and tutorial.identified_hazard_ids() == [HotWorkCase.SPARK_HAZARD_ID], "A shot opens the worksheet and records just the aimed hazard")
	var photo: TextureRect = worksheet.get_node("%HazardPhoto")
	var gallery: Control = worksheet.get_node("%PhotoNavigation")
	_check(gallery.is_visible_in_tree() and worksheet.get_node("%PhotoPosition").text == "1 of 2", "A captured hazard shows its first supplied photo")
	var first_photo := photo.texture
	worksheet.get_node("%NextPhoto").pressed.emit()
	_check(photo.texture != first_photo and worksheet.get_node("%PhotoPosition").text == "2 of 2", "Photo navigation displays the next supplied photo in order")
	worksheet.get_node("%PreviousPhoto").pressed.emit()
	_check(photo.texture == first_photo, "Previous restores the first photo")
	var hazard_tab := worksheet.get_node("%Hazards").get_child(0) as Button
	var panel := worksheet.get_node("%Panel") as Control
	var tab_rect := hazard_tab.get_global_rect()
	var panel_rect := panel.get_global_rect()
	_check(screen.encloses(tab_rect), "The hazard tab fits within the viewport")
	if size.x > size.y:
		_check(absf(tab_rect.end.x - panel_rect.position.x) <= 2.0, "Landscape hazard tabs join the worksheet edge")
	_check(hazard_tab.text == "Hazard 1" and hazard_tab.get_theme_stylebox("pressed") != hazard_tab.get_theme_stylebox("normal"), "Attached hazard tabs use numbered labels and distinct selected backgrounds")
	_check(_pressed_contrast(hazard_tab) >= 4.5, "Selected tab text contrasts with the paper")
	_check(_selected(likelihood) == 0 and _selected(severity) == 0, "Ratings start unanswered")
	_check(score.text.is_empty(), "Unanswered result stays blank")

	var close_position := close.get_global_rect().get_center()
	_click(viewport, marker_position)
	_check(worksheet.visible and not marker.is_visible_in_tree() and not open_button.is_visible_in_tree(), "Worksheet blocks the underlying HUD")
	_click(viewport, next.get_global_rect().get_center())
	await process_frame
	_check(likelihood.is_visible_in_tree() and analysis_tab.button_pressed, "Next opens the Analysis page")
	_click(viewport, next.get_global_rect().get_center())
	await process_frame
	_check(measure.is_visible_in_tree() and control_tab.button_pressed, "Both ratings may stay unanswered when moving to Control")
	_check(measure.item_count == 4 and _selected(measure) == null, "Control starts unanswered and offers three case measures")
	_select(measure, &"move_cardboard")
	analysis_tab.pressed.emit()
	_select(likelihood, 3)
	_check(score.text.is_empty() and _selected(severity) == 0, "Likelihood alone leaves the result blank")
	control_tab.pressed.emit()
	_check(_selected(measure) == &"move_cardboard", "Changing a rating leaves the selected measure intact")
	analysis_tab.pressed.emit()
	_select(severity, 4)
	_check(_risk_text(score) == "3 × 4 = 12 (High risk)", "Both ratings produce the score and label")
	var risk_caption := score.get_parent().get_node("Caption") as Label
	_check(risk_caption.autowrap_mode == TextServer.AUTOWRAP_OFF, "The risk caption cannot wrap one character per line")
	_select(likelihood, 2)
	_check(_risk_text(score) == "2 × 4 = 8 (High risk)", "Changing likelihood updates the result")

	for example in [
		[5, 1, "5 × 1 = 5 (Low risk)"],
		[1, 5, "1 × 5 = 5 (Medium risk)"],
		[3, 1, "3 × 1 = 3 (Low risk)"],
		[4, 4, "4 × 4 = 16 (Very High risk)"],
		[5, 5, "5 × 5 = 25 (Extreme risk)"],
	]:
		_select(likelihood, example[0])
		_select(severity, example[1])
		_check(_risk_text(score) == example[2], "Expected %s, got %s" % [example[2], score.text])

	await process_frame
	scroll.ensure_control_visible(score)
	await process_frame
	# Godot scroll offsets are integer design units, even when the panel is scaled.
	var scroll_pixel := ceilf(scroll.get_global_transform().get_scale().y)
	_check(scroll.get_global_rect().grow(scroll_pixel).encloses(score.get_global_rect()), "The result can be reached by scrolling")
	for node in scroll.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree():
			continue
		_check(label.size.x >= label.get_combined_minimum_size().x, "%s fits without clipping" % label.name)
		_check(label.get_global_rect().end.x <= scroll.get_global_rect().end.x, "%s stays within the scroll width" % label.name)

	_click(viewport, close_position)
	_check(not worksheet.visible and marker.has_focus(), "Close returns focus to the shutter that opened the worksheet")
	_click(viewport, marker_position)
	await _wait_for_worksheet(worksheet)
	_check(worksheet.visible, "Photographing the same hazard reopens the worksheet")
	_check(_selected(likelihood) == 5 and _selected(severity) == 5, "Reopening restores both ratings")
	_check(_risk_text(score) == "5 × 5 = 25 (Extreme risk)", "Reopening restores the result")
	control_tab.pressed.emit()
	_check(_selected(measure) == &"move_cardboard", "Reopening restores the selected measure")
	_select(measure, &"replace_storage")
	_check(measure.text == "Use noncombustible storage", "The field shows the revised measure")
	_check(_selected(likelihood) == 5 and _selected(severity) == 5, "Changing measure leaves both ratings intact")
	_select(measure, null)
	analysis_tab.pressed.emit()
	_select(likelihood, 0)
	_click(viewport, close_position)
	_check(not worksheet.visible, "The player can leave with one rating and the measure unanswered")
	_check(marker.has_focus(), "Close returns focus to the shutter after capture")
	_click(viewport, open_position)
	_check(_selected(likelihood) == 0 and _selected(severity) == 5, "Reopening preserves one unanswered rating")
	_check(_selected(measure) == null, "Reopening preserves an unanswered measure")
	_check(score.text.is_empty(), "Clearing either rating clears the result")
	analysis_tab.pressed.emit()
	_check(likelihood.is_visible_in_tree(), "The player can return to Analysis after reopening")
	likelihood.grab_focus()
	_check(likelihood.find_next_valid_focus() == severity, "Keyboard focus advances between the rating inputs")

	var hazards := worksheet.get_node("%Hazards") as BoxContainer
	_check(hazards.get_child_count() == 1, "Repeat shots do not duplicate tabs")
	_click(viewport, close.get_global_rect().get_center())
	camera.look_at(cable.global_position)
	_click(viewport, marker_position)
	if hud.has_node("CapturePreview"):
		_check(hud.get_node("CapturePreview/PhotoFrame/Photo").texture == HotWorkCase.DATA.hazards[1].photos[0], "Each hazard previews its own supplied image")
	await _wait_for_worksheet(worksheet)
	_check(worksheet.visible and not gallery.is_visible_in_tree(), "The cable opens with a single photo and no gallery controls")
	_check(tutorial.identified_hazard_ids() == [HotWorkCase.SPARK_HAZARD_ID, HotWorkCase.CABLE_HAZARD_ID], "Evidence preserves hazard IDs in discovery order")
	_check(hazards.get_child_count() == 2, "The tutorial worksheet has two hazard tabs")
	if hazards.get_child_count() == 2:
		var first := hazards.get_child(0) as Button
		var second := hazards.get_child(1) as Button
		_check(not first.get_global_rect().intersects(second.get_global_rect()), "The hazard tabs do not overlap")
		_click(viewport, second.get_global_rect().get_center())
		_check(second.button_pressed and not first.button_pressed, "The second hazard can be selected from the worksheet")
		_check(worksheet.get_node("%Identification").is_visible_in_tree() and worksheet.get_node("%IdentifyTab").button_pressed, "Switching from Analysis opens Identification")
		_check(_selected(severity) == 0, "The second hazard starts with its own blank ratings")
		_select(severity, 2)
		control_tab.pressed.emit()
		_click(viewport, first.get_global_rect().get_center())
		_check(worksheet.get_node("%Identification").is_visible_in_tree() and worksheet.get_node("%IdentifyTab").button_pressed, "Switching from Control opens Identification")
		_check(_selected(severity) == 5, "Switching hazards restores the first hazard's draft")
		_click(viewport, second.get_global_rect().get_center())
		_check(_selected(severity) == 2, "Switching back restores the second hazard's draft")
		_click(viewport, close_position)
		_click(viewport, open_position)
		_check(_selected(severity) == 2, "The HUD button reopens the last selected hazard")
		_click(viewport, close_position)
		camera.look_at(sparks.global_position)
		_click(viewport, marker_position)
		await _wait_for_worksheet(worksheet)
		_check(_selected(severity) == 5, "Aiming back at the workbench opens the first hazard")

	print("LIG-74, LIG-76 and LIG-78 flow checked at %s" % size)
	viewport.free()


func _check_case_reuse() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	root.add_child(viewport)
	var worksheet = WORKSHEET.instantiate()
	viewport.add_child(worksheet)
	var hot_work := HiracSession.new(HotWorkCase.DATA)
	worksheet.draft_changed.connect(hot_work.update_draft)
	hot_work.identify_hazard(HotWorkCase.SPARK_HAZARD_ID)
	worksheet.open(HotWorkCase.DATA, hot_work.current_draft(), hot_work.identified_hazard_ids())
	var likelihood: OptionButton = worksheet.get_node("%Likelihood")
	var severity: OptionButton = worksheet.get_node("%Severity")
	var measure: OptionButton = worksheet.get_node("%Measure")
	var result: Label = worksheet.get_node("%RiskResult")
	var hazard_name: Label = worksheet.get_node("%LegacyHazard")
	var hazard_option: OptionButton = worksheet.get_node("%Hazard")
	var groups: HFlowContainer = worksheet.get_node("%ExposedChoices")
	var reasons: VBoxContainer = worksheet.get_node("%ReasonChoices")
	var hazard_photo: TextureRect = worksheet.get_node("%HazardPhoto")
	_select(likelihood, 1)
	_select(severity, 1)
	_check(_risk_text(result) == "1 × 1 = 1 (Low risk)", "The tutorial uses its own risk mapping")
	worksheet.draft_changed.disconnect(hot_work.update_draft)

	var alternate := HiracSession.new(AlternateCase.DATA)
	alternate.identify_hazard(&"walkway_cable")
	alternate.identify_hazard(&"stacked_crates")
	alternate.select_hazard(&"walkway_cable")
	worksheet.draft_changed.connect(alternate.update_draft)
	worksheet.hazard_requested.connect(func(id: StringName) -> void:
		worksheet.show_hazard(alternate.select_hazard(id))
	)
	worksheet.open(AlternateCase.DATA, alternate.current_draft(), alternate.identified_hazard_ids())
	_check(hazard_name.visible and hazard_name.text == "A cable crosses the route.", "The same worksheet renders legacy case context")
	_check(hazard_photo.visible, "A supplied local hazard image is shown")
	_check(likelihood.item_count == 3 and _selected(likelihood) == 0, "The other case uses its own ratings and fresh draft")
	_select(likelihood, 1)
	_select(severity, 1)
	_check(_risk_text(result) == "1 × 1 = 1 (Medium risk)", "The other case uses its own risk mapping")
	_select(measure, &"cable_cover")

	var hazards: BoxContainer = worksheet.get_node("%Hazards")
	_check(hazards.get_child_count() == 2, "Hazard tabs reflect the supplied case")
	(hazards.get_child(1) as Button).pressed.emit()
	_check(hazard_option.visible and not hazard_name.visible and hazard_option.get_item_metadata(1) == &"uneven_crates", "The alternate case supplies its own hazard choices")
	_check(groups.get_child_count() == 1 and groups.get_child(0).text == "Workers restocking shelves", "The alternate case supplies its own exposed groups")
	_check(not hazard_photo.visible, "Switching to a hazard without an image clears the previous image")
	_check(_selected(likelihood) == 0 and _selected(measure) == null, "The second hazard starts with a distinct draft")
	_select(measure, &"restack")
	_check(reasons.get_child_count() == 1 and "stable stack" in reasons.get_child(0).text, "The alternate case supplies its own reason")
	(hazards.get_child(0) as Button).pressed.emit()
	_check(_selected(likelihood) == 1 and _selected(measure) == &"cable_cover", "Switching back restores the first hazard")
	(hazards.get_child(1) as Button).pressed.emit()
	worksheet.open(AlternateCase.DATA, alternate.current_draft(), alternate.identified_hazard_ids())
	_check(_selected(likelihood) == 0 and _selected(measure) == &"restack", "Reopening restores the selected hazard and its partial draft")
	_check(hot_work.current_draft()["control_option_id"] == null, "Sessions keep choices isolated between cases")
	viewport.free()


func _check_explanations() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(568, 320)
	root.add_child(viewport)
	for data in [HotWorkCase.DATA, HotWorkCase.reassessment_data()]:
		var session := HiracSession.new(data)
		var sheet := WORKSHEET.instantiate()
		viewport.add_child(sheet)
		sheet.draft_changed.connect(session.update_draft)
		for hazard in data.hazards:
			var draft := session.identify_hazard(hazard.hazard_id)
			sheet.open(data, draft, session.identified_hazard_ids())
			sheet.get_node("%ControlTab").pressed.emit()
			for measure in hazard.control_options:
				_select(sheet.get_node("%Measure"), measure.id)
				var reason: CheckBox = sheet.get_node("%ReasonChoices").get_child(0)
				var scroll: ScrollContainer = sheet.get_node("%Scroll")
				await process_frame
				await process_frame
				scroll.ensure_control_visible(reason)
				await process_frame
				_check(scroll.get_global_rect().encloses(reason.get_global_rect()), "Reach explanation for %s" % measure.id)
				_check(reason.text == measure.reasons[0].label, "Render the case explanation for %s" % measure.id)
				reason.button_pressed = true
				var recorded := session.current_draft()
				_check(recorded.control_option_id == measure.id and recorded.control_reason_id == measure.reasons[0].id, "Record measure and reason separately")
		sheet.free()
	viewport.free()


func _check_phase_two(size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var worksheet := WORKSHEET.instantiate() as Control
	viewport.add_child(worksheet)
	var session := HiracSession.new(HotWorkCase.DATA)
	session.identify_hazard(HotWorkCase.SPARK_HAZARD_ID)
	session.identify_hazard(HotWorkCase.CABLE_HAZARD_ID)
	session.select_hazard(HotWorkCase.SPARK_HAZARD_ID)
	worksheet.draft_changed.connect(session.update_draft)
	worksheet.hazard_requested.connect(func(id: StringName) -> void:
		worksheet.show_hazard(session.select_hazard(id))
	)
	worksheet.close_requested.connect(worksheet.hide)
	worksheet.open(HotWorkCase.DATA, session.current_draft(), session.identified_hazard_ids())
	await process_frame
	await process_frame
	var hazard := worksheet.get_node_or_null("%Hazard") as OptionButton
	var harm := worksheet.get_node_or_null("%PossibleHarm") as OptionButton
	var existing := worksheet.get_node_or_null("%ExistingControl") as OptionButton
	var control_existing := worksheet.get_node_or_null("%ControlExisting") as OptionButton
	var groups := worksheet.get_node_or_null("%ExposedChoices") as HFlowContainer
	var reasons := worksheet.get_node_or_null("%ReasonChoices") as VBoxContainer
	if not (hazard and harm and existing and control_existing and groups and reasons):
		_check(false, "Phase 2 provides all dropdowns and choice groups at %s" % size)
		viewport.free()
		return

	var scroll := worksheet.get_node("%Scroll") as ScrollContainer
	var measure := worksheet.get_node("%Measure") as OptionButton
	var close := worksheet.get_node("%Close") as Button
	var footer := worksheet.get_node("%Footer") as Control
	var tabs := worksheet.get_node("%Hazards") as Container
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	_check(screen.encloses(close.get_global_rect()) and screen.encloses(footer.get_global_rect()), "Landscape navigation stays on screen")
	_check(tabs.get_global_rect().end.x <= scroll.get_global_rect().position.x, "Hazard tabs stay beside the landscape form")
	_check(harm.get_global_rect().end.y <= groups.get_global_rect().position.y, "Exposure choices follow the paper fields")
	_check(hazard.item_count == 4 and harm.item_count == 4, "The fixture supplies the Identification options")
	_check(_selected(hazard) == null and _selected(harm) == null and _selected(existing) == null, "Phase 2 dropdowns start unanswered")
	_check(groups.get_child_count() == 3 and reasons.get_child_count() == 0, "The fixture provides groups and waits for a measure before showing reasons")
	if groups.get_child_count() != 3:
		viewport.free()
		return

	_select(hazard, &"sparks_near_cardboard")
	_select(harm, &"burns_smoke")
	_select(existing, &"one_sided_screen")
	_check(_selected(control_existing) == &"one_sided_screen", "Analysis and Control share the existing-control answer")
	for index in [0, 1]:
		var choice := groups.get_child(index) as CheckBox
		scroll.ensure_control_visible(choice)
		await process_frame
		_check(choice.size.y >= 44 and scroll.get_global_rect().encloses(choice.get_global_rect()), "Exposed group is a reachable touch target")
		_click(viewport, choice.get_global_rect().get_center())
	_check(session.current_draft()["exposed_group_ids"] == [&"operator", &"nearby"], "Multiple exposed groups are recorded by ID")
	var copied_draft := session.current_draft()
	copied_draft["exposed_group_ids"].clear()
	_check(session.current_draft()["exposed_group_ids"].size() == 2, "Reading a draft does not expose its mutable group selections")

	worksheet.get_node("%ControlTab").pressed.emit()
	_check(worksheet.get_node("%ReasonPlaceholder").visible, "The unanswered measure shows a reason skeleton")
	_select(measure, &"move_cardboard")
	_check(not worksheet.get_node("%ReasonPlaceholder").visible, "Supplied reasons replace the skeleton")
	if reasons.get_child_count() != 3:
		_check(false, "The selected measure supplies three reasons")
		viewport.free()
		return
	var wrong_reason := reasons.get_child(2) as CheckBox
	_check(_pressed_contrast(wrong_reason) >= 4.5, "Selected reasons remain legible")
	await process_frame
	scroll.ensure_control_visible(wrong_reason)
	await process_frame
	_check(wrong_reason.size.y >= 44 and scroll.get_global_rect().encloses(wrong_reason.get_global_rect()), "A long rationale is a reachable touch target")
	_click(viewport, wrong_reason.get_global_rect().get_center())
	_check(session.current_draft()["control_option_id"] == &"move_cardboard" and session.current_draft()["control_reason_id"] == &"visibility", "An incorrect reason is recorded independently from the measure")
	_click(viewport, wrong_reason.get_global_rect().get_center())
	_check(not wrong_reason.button_pressed and session.current_draft()["control_reason_id"] == null, "Clicking the selected reason again leaves it unanswered")
	_click(viewport, wrong_reason.get_global_rect().get_center())
	(reasons.get_child(0) as CheckBox).button_pressed = true
	_check(not wrong_reason.button_pressed and session.current_draft()["control_reason_id"] == &"distance", "Selecting another reason replaces the selection")
	_select(measure, &"replace_storage")
	_check(session.current_draft()["control_reason_id"] == null, "Changing the measure clears an inapplicable reason")
	(reasons.get_child(1) as CheckBox).button_pressed = true
	_select(measure, &"move_cardboard")
	_check(session.current_draft()["control_reason_id"] == &"ignition", "A reason supplied for both measures stays selected")

	(tabs.get_child(1) as Button).pressed.emit()
	_check(_selected(hazard) == null and _selected(harm) == null and _selected(existing) == null and session.current_draft()["exposed_group_ids"].is_empty(), "The second hazard has its own unanswered fields")
	_select(hazard, &"cable_crossing")
	(tabs.get_child(0) as Button).pressed.emit()
	close.pressed.emit()
	worksheet.open(HotWorkCase.DATA, session.current_draft(), session.identified_hazard_ids())
	_check(_selected(hazard) == &"sparks_near_cardboard" and _selected(harm) == &"burns_smoke", "Identification selections survive switching and reopening")
	_check(_selected(existing) == &"one_sided_screen" and (groups.get_child(0) as CheckBox).button_pressed, "Existing control and exposed groups survive reopening")
	_check((reasons.get_child(1) as CheckBox).button_pressed, "The selected rationale survives reopening")
	for group: CheckBox in groups.get_children():
		group.button_pressed = false
	worksheet.get_node("%ControlTab").pressed.emit()
	var selected_reason := reasons.get_child(1) as CheckBox
	await process_frame
	scroll.ensure_control_visible(selected_reason)
	await process_frame
	_click(viewport, selected_reason.get_global_rect().get_center())
	_check(session.current_draft()["exposed_group_ids"].is_empty() and session.current_draft()["control_reason_id"] == null, "Groups and rationale can be cleared")
	(tabs.get_child(1) as Button).pressed.emit()
	_check(_selected(hazard) == &"cable_crossing" and _selected(harm) == null, "The second hazard retains its partial draft")
	(tabs.get_child(0) as Button).pressed.emit()
	_check(session.current_draft().control_reason_id == null, "An unanswered reason stays blank across tabs")
	print("Phase 2 worksheet checked at %s" % size)
	viewport.free()


func _risk_text(result: Label) -> String:
	var tag := result.get_node("%RiskTag") as Label
	return result.text + " (" + tag.text + ")"


func _selected(option: OptionButton) -> Variant:
	return option.get_item_metadata(option.selected)


func _select(option: OptionButton, id: Variant) -> void:
	for index in option.item_count:
		if option.get_item_metadata(index) == id:
			option.select(index)
			option.item_selected.emit(index)
			return
	_check(false, "Option %s is missing from %s" % [id, option.name])


func _wait_for_worksheet(worksheet: Control) -> void:
	var deadline := Time.get_ticks_msec() + 2000
	while not worksheet.visible and Time.get_ticks_msec() < deadline:
		await process_frame


func _click(viewport: SubViewport, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	viewport.push_input(event, true)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	viewport.push_input(release, true)


func _drag_to_aim(viewport: SubViewport, from: Vector2, offset: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = from
	touch.pressed = true
	viewport.push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.position = from + offset
	drag.relative = offset
	viewport.push_input(drag, true)
	var release := touch.duplicate() as InputEventScreenTouch
	release.position = drag.position
	release.pressed = false
	viewport.push_input(release, true)


func _check(passed: bool, detail: String) -> void:
	if not passed:
		failures += 1
		push_error(detail)


func _pressed_contrast(button: Button) -> float:
	var background := button.get_theme_stylebox("pressed") as StyleBoxFlat
	var ink := button.get_theme_color("font_pressed_color")
	return (background.bg_color.srgb_to_linear().get_luminance() + 0.05) / (ink.srgb_to_linear().get_luminance() + 0.05)
