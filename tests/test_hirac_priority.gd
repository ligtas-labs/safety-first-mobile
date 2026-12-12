extends SceneTree

const Session = preload("res://systems/assessment/hirac_session.gd")
const Alternate = preload("res://tests/fixtures/hirac_alternate_case.gd")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var session = Session.new(Case.DATA)
	if not session.has_method("priority_order"):
		push_error("Priority state is missing")
		quit(1)
		return
	var ids = [Case.SPARK_HAZARD_ID, Case.CABLE_HAZARD_ID]
	for id in ids:
		var draft = session.identify_hazard(id)
		draft.likelihood_id = 2
		draft.severity_id = 3 if id == ids[0] else 4
		session.update_draft(draft)
	assert(session.priority_order() == [ids[1], ids[0]])
	# Equal products retain discovery order, even when rating pairs differ.
	var tie_draft = session.draft_for(ids[0])
	tie_draft.likelihood_id = 4
	tie_draft.severity_id = 2
	session.update_draft(tie_draft)
	assert(session.priority_order() == ids)
	tie_draft.likelihood_id = 2
	tie_draft.severity_id = 3
	session.update_draft(tie_draft)
	session.move_priority(ids[0], -1)
	assert(session.priority_order() == ids and session.manual_priority)
	# Complete rating edits change the displayed risk, not a manual order.
	var changed = session.draft_for(ids[1])
	changed.likelihood_id = 5
	changed.severity_id = 5
	session.update_draft(changed)
	assert(session.priority_order() == ids)
	changed.likelihood_id = 2
	changed.severity_id = 4
	session.update_draft(changed)
	var draft = session.select_hazard(ids[0])
	draft.likelihood_id = 0
	session.update_draft(draft)
	assert(session.priority_order() == [ids[1]])
	draft.likelihood_id = 2
	session.update_draft(draft)
	assert(session.priority_order() == [ids[1], ids[0]])
	session.use_rating_order()
	assert(not session.manual_priority and session.priority_order() == [ids[1], ids[0]])
	var snapshot = session.priority_order()
	snapshot.clear()
	assert(session.priority_order().size() == 2)
	print("Priority state: passed")
	var worksheet = load("res://ui/shared/hirac/hirac_worksheet.tscn").instantiate()
	root.add_child(worksheet)
	root.content_scale_size = Vector2i(844, 390)
	root.size = Vector2i(844, 390)
	worksheet.priority_move_requested.connect(func(id, direction):
		session.move_priority(id, direction)
		worksheet.update_general(session.priority_state())
	)
	worksheet.rating_order_requested.connect(func():
		session.use_rating_order()
		worksheet.update_general(session.priority_state())
	)
	worksheet.draft_changed.connect(session.update_draft)
	worksheet.hazard_requested.connect(func(id): worksheet.show_hazard(session.select_hazard(id)))
	worksheet.open(Case.DATA, session.current_draft(), session.identified_hazard_ids(), session.priority_state())
	worksheet.update_general(session.priority_state())
	worksheet.show_general()
	await process_frame
	await process_frame
	assert(worksheet.get_node("%GeneralSheet").visible)
	assert(not worksheet.get_node("%Steps").visible)
	var rows = worksheet.get_node("%GeneralSheet/Content/ListScroll/Rows")
	assert(rows.get_child_count() == 2)
	worksheet.configure_stage("reassessment", true)
	assert(rows.get_child(0).get_node("Fields/Actions/Down").disabled)
	assert(rows.get_child(1).get_node("Fields/Actions/Up").disabled)
	worksheet.configure_stage("initial", false)
	assert(not rows.get_child(0).get_node("Fields/Actions/Down").disabled)
	assert(rows.get_child(0).get_meta("hazard_id") == ids[1])
	rows.get_child(1).get_node("Fields/Actions/Up").pressed.emit()
	assert(session.manual_priority and session.priority_order() == ids)
	worksheet.hide()
	worksheet.open(Case.DATA, session.current_draft(), session.identified_hazard_ids(), session.priority_state())
	worksheet.update_general(session.priority_state())
	worksheet.show_general()
	assert(session.priority_order() == ids)
	worksheet.get_node("%GeneralSheet/Content/Reset").pressed.emit()
	assert(not session.manual_priority)
	worksheet.get_node("%Hazards").get_child(0).pressed.emit()
	assert(not worksheet.get_node("%GeneralSheet").visible)
	assert(worksheet.get_node("%Steps").visible)
	worksheet.update_general(session.priority_state())
	worksheet.show_general()
	if "--preview" in OS.get_cmdline_user_args():
		if "--incomplete" in OS.get_cmdline_user_args():
			var partial = session.select_hazard(ids[0])
			partial.severity_id = 0
			session.update_draft(partial)
			worksheet.update_general(session.priority_state())
		return
	draft = session.select_hazard(ids[0])
	draft.severity_id = 0
	session.update_draft(draft)
	worksheet.update_general(session.priority_state())
	worksheet.show_general()
	var incomplete = rows.get_child(1)
	assert(incomplete.get_meta("hazard_id") == ids[0])
	assert(incomplete.get_node("Fields/Actions/EnterRatings").visible)
	await process_frame
	await process_frame
	var rated = rows.get_child(0)
	assert(is_equal_approx(rated.get_node("Fields/Risk").global_position.x, incomplete.get_node("Fields/Risk").global_position.x))
	assert(is_equal_approx(rated.get_node("Fields/Actions").size.x, incomplete.get_node("Fields/Actions").size.x))
	assert(incomplete.get_node("Fields/Rank").visible)
	incomplete.get_node("Fields/Actions/EnterRatings").pressed.emit()
	assert(worksheet.get_node("%Analysis").visible)
	assert(not worksheet.get_node("%GeneralSheet").visible)
	assert(session.current_draft().severity_id == 0)
	worksheet.update_general(session.priority_state())
	worksheet.show_general()
	for size in [Vector2i(568, 320), Vector2i(400, 700)]:
		root.content_scale_size = size
		root.size = size
		await process_frame
		await process_frame
		var sheet = worksheet.get_node("%GeneralSheet")
		assert(sheet.size.x > 0 and sheet.size.y > 0)
		assert(sheet.get_node("Content/ListScroll").size.x >= rows.get_combined_minimum_size().x)
	var second = Session.new(Case.DATA)
	assert(second.priority_order().is_empty() and not second.manual_priority)
	var alternate = Session.new(Alternate.DATA)
	var alternate_draft = alternate.identify_hazard(&"walkway_cable")
	alternate_draft.likelihood_id = 1
	alternate_draft.severity_id = 1
	alternate.update_draft(alternate_draft)
	worksheet.open(Alternate.DATA, alternate.current_draft(), alternate.identified_hazard_ids(), alternate.priority_state())
	worksheet.show_general()
	assert(rows.get_child_count() == 1)
	assert(rows.get_child(0).get_meta("hazard_id") == &"walkway_cable")
	assert(rows.get_child(0).get_node("Fields/Risk").text == "1 · Medium risk")
	# Legacy callers that omit priority state must clear the old case's General rows.
	worksheet.open(Case.DATA, session.current_draft(), session.identified_hazard_ids())
	worksheet.show_general()
	assert(rows.get_child_count() == 0)
	assert(worksheet.get_node("%GeneralSheet/Content/Empty").visible)
	# UI owns a detached copy; later mutations cannot leak into presentation.
	var presentation = alternate.priority_state()
	worksheet.open(Alternate.DATA, alternate.current_draft(), alternate.identified_hazard_ids(), presentation)
	presentation.order.clear()
	worksheet.show_general()
	assert(rows.get_child_count() == 1)
	print("Priority sheet and case isolation: passed")
	worksheet.queue_free()
	# Exercise selection restoration through the actual case coordinator.
	var tutorial = load("res://content/cases/hot_work/hirac_tutorial.tscn").instantiate()
	root.add_child(tutorial)
	await process_frame
	tutorial._session.identify_hazard(ids[0])
	var opener: Button = tutorial.get_node("CameraLayer/ItemSelector/OpenWorksheet")
	opener.pressed.emit()
	tutorial._worksheet.get_node("%GeneralTab").pressed.emit()
	tutorial._worksheet.get_node("%Close").pressed.emit()
	opener.pressed.emit()
	assert(tutorial._worksheet.get_node("%GeneralSheet").visible)
	assert(not tutorial._worksheet.get_node("%Steps").visible)
	print("General selection restored through case coordinator: passed")
	quit()
