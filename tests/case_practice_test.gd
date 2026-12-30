extends SceneTree

const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")
const Level = preload("res://content/cases/work_at_height/work_at_height.tres")
const Gen = preload("res://systems/hazards/hazard_generator.gd")
const Store = preload("res://systems/attempts/attempt_repository.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("test")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func answer(game, id) -> void:
	var draft = game._session.identify_hazard(id)
	for k in ["hazard","possible_harm","existing_control","control"]:
		draft[k + "_option_id"] = "choice_0"
	draft.control_reason_id = "choice_0"
	draft.exposed_group_ids = ["choice_0"]
	draft.likelihood_id = 2
	draft.severity_id = 3
	game._session.update_draft(draft)
	check(game._attempt.completion_gap().is_empty(), "worksheet incomplete")


func tap_settings(button: Button) -> void:
	for down in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.position = button.get_global_rect().get_center()
		tap.pressed = down
		root.push_input(tap, true)


func test() -> void:
	var seen := {}
	var preview := Gen.start(Level, [], {}, 6)
	check(preview.id.length() == 36 and preview.field_version == "wah_site_1", "field ID")
	var configured := Gen.scene_hazard_count(Map.resource_path, Level.hazard_count)
	for event in Level.changes.size():
		var configured_picks := Gen.select_hazards(Level, event, 42, configured)
		check(configured_picks.size() == configured and configured_picks.has(Level.changes[event].affected), "configured change target")
		var mandatory := Level.required_hazards.size() + int(not Level.required_hazards.has(Level.changes[event].affected))
		if configured > mandatory:
			check(configured_picks.has("edge_bay") or configured_picks.has("deck_gap"), "configured upper facade missing")
		else:
			check(configured_picks.has_all(Level.required_hazards), "mandatory groups take precedence when no facade slot is available")
	for seed_index in 24:
		var picks = Gen.select_hazards(Level, seed_index % 3, seed_index)
		check(picks.has("edge_bay") or picks.has("deck_gap"), "upper facade missing")
	for i in 1000:
		var selection = Gen.select_hazards(Level,i%3,i)
		check(selection.size() == 6 and selection.has_all(Level.required_hazards), "six compatible hazards")
		check(selection.has(Level.changes[i%3].affected), "missing change target")
		for item in selection.values(): seen[item.id] = true
	check(seen.size() == Level.variants.size() + Level.required_hazards.size(), "variant coverage")
	var store = Store.new()
	store.path = "user://case-test-%s.sqlite" % Time.get_ticks_usec()
	check(store.open("student_a"), "open")
	var legacy := Level.duplicate()
	legacy.event_order = ["equipment", "delivery", "activity"] as Array[String]
	for variant in 3:
		var game = Map.instantiate()
		game.repository = store
		game.run = Gen.start(Level if variant == 0 else legacy, store.history(Level.level_id))
		var id = game.run.id
		root.add_child(game)
		game._action(0)
		game._choose_weather("evening")
		if variant == 0:
			game._process(0.0)
			check(game.guide_panel.visible, "Office task visible before opening book")
			game._controls.open_book_button.pressed.emit()
			game._process(0.0)
			check(game._controls.hazard_book.visible and not game.guide_panel.visible, "Task hidden while reading hazard book")
			var book = game._controls.hazard_book
			var gear_button = game.get_node("Practice/Pause")
			check(book.get_canvas_layer_node().layer > gear_button.get_canvas_layer_node().layer, "Book draws above Settings")
			var elapsed = game.checkpoint_time
			await process_frame
			await process_frame
			check(game.checkpoint_time > elapsed, "Inspection clock advances while reading")
			tap_settings(gear_button)
			check(game.mode == "" and book.active, "Settings cannot receive taps through book")
			book.results[0].pressed.emit()
			check(book.get_node("%Detail").visible, "Detail opens before Back")
			game.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(game.mode == "" and book.active and not book.get_node("%Detail").visible, "Back from detail returns only to index")
			game.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(game.mode == "" and not book.active and game._player.is_input_enabled(), "Back from index resumes inspection")
			game.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(game.mode == "pause", "Normal Back pauses after closing")
			game._action(0)
			game._process(0.0)
			tap_settings(gear_button)
			check(game.mode == "pause", "Settings accepts taps after closing")
			game._action(0)
			game._process(0.0)
			check(game.guide_panel.visible, "Office task restored after closing book")
		var before_office = game._player.position
		game._player.global_position = game.get_node("Site/Office/OfficeWindow").global_position + Vector3.BACK
		game._update_prompt()
		game._inspect_record(game.get_node("Site/Office/OfficeWindow"))
		check(game.mode == "documents", "Collect files before PPE")
		game.document_folder.close_binder()
		game._player.position = before_office
		game.nearby = "Equip PPE"
		game._interact()
		game._action(0)
		check(not game.run.entered and game.mode == "locker", "incomplete PPE")
		for id_required in game.required_ppe():
			game.gear.get_node(id_required).button_pressed = true
		game._action(0)
		game._action(0)
		check(game.run.entered and not game.get_node("Site/Gate").visible, "entry")
		check(game.run.variant == variant, "rotation")
		game._open_document_folder()
		if variant == 0: game.document_folder.check_detail(game.document_folder.check_key)
		check(game.mode == "documents" and game.document_folder.visible, "office window opens document binder")
		game.document_folder.show_page(1)
		if variant == 0: game.document_folder.check_detail(game.document_folder.check_key)
		game.document_folder.show_page(2)
		if variant == 0: game.document_folder.check_detail(game.document_folder.check_key)
		game.document_folder.close_binder()
		check(game.run.records.size() == 3, "all 3 office compliance documents reviewed")
		game._on_photo_captured(&"equipment", Image.create(16, 16, false, Image.FORMAT_RGB8))
		answer(game, &"equipment")
		# Editor visibility on the shared canvas must not suppress either panel.
		var layer = game.get_node("WorksheetLayer")
		layer.hide()
		game.get_node("CameraLayer/ItemSelector/OpenWorksheet").pressed.emit()
		check(game._worksheet.is_visible_in_tree(), "HIRAC missing from screen")
		game._worksheet.close_requested.emit()
		layer.hide()
		game.get_node("CameraLayer/SubmitAssessment").pressed.emit()
		check(game._assessment.mode == "notice", "HUD cannot submit remotely")
		game._assessment.close_requested.emit()
		var window = game.get_node("Site/Office/OfficeWindow")
		game._player.global_position = window.global_position + Vector3(0, 0, 1)
		game._inspect_record(window)
		check(game.mode == "office_submit", "window offers report and documents")
		game._action(0)
		check(game._assessment.is_visible_in_tree() and game._assessment.mode == "confirmation", "Submit confirmation missing")
		game._player.global_position += Vector3.BACK * 5
		game._assessment.confirmed.emit()
		check(game.mode == "record", "leaving the window invalidates confirmation")
		game._action(0)
		game._player.global_position = window.global_position + Vector3.BACK
		game._inspect_record(window)
		game._action(0)
		game._assessment.confirmed.emit()
		check(game.mode == "decision", "office confirmation leads to decision")
		game._action(0)
		if variant == 2:
			game._hold_crew(true)
			game._apply_world()
			game._hold_crew(false)
			check(game.get_node("Site/NewCrew").visible, "paused relief crew missing")
		game.free()
		var restored = store.history(Level.level_id)[0]
		check(restored.state == "reassessment" and restored.id == id, "atomic transition")
		game = Map.instantiate()
		check(restored.get("weather") == "evening", "saved conditions")
		game.run = restored
		game.repository = store
		root.add_child(game)
		game._action(0)
		check(game._attempt.initial.read_only and game.identified_hazard_ids().is_empty(), "fresh evidence required")
		check(game.run.events.filter(func(event): return event.has("decision")).size() == 1 and game.run.entered, "one change")
		game._open_document_folder()
		if variant == 0: game.document_folder.check_detail(game.document_folder.check_key)
		game.document_folder.show_page(0)
		game.document_folder.show_page(1)
		if variant == 0: game.document_folder.check_detail(game.document_folder.check_key)
		game.document_folder.show_page(2)
		if variant == 0: game.document_folder.check_detail(game.document_folder.check_key)
		game.document_folder.close_binder()
		var affected: String = Level.changes[variant].affected
		answer(game, affected)
		game._player.global_position = game.get_node("Site/Office/OfficeWindow").global_position + Vector3.BACK
		game._decide(1)
		check(game.run.state == "reassessment", "final submission needs a new photo")
		var key := "reassessment/" + affected
		game.run.photos[key] = true
		check(not game._has_changed_evidence(), "boolean is not a photo")
		game.run.photos[key] = "user://missing-evidence.jpg"
		check(not game._has_changed_evidence(), "missing file is not evidence")
		game.run.photos.erase(key)
		var event_count: int = game.run.events.size()
		game._on_photo_captured(affected, null)
		check(not game.run.photos.has(key) and game.run.events.size() == event_count, "failed photo leaves no evidence")
		game._on_photo_captured(affected, Image.create(16, 16, false, Image.FORMAT_RGB8))
		check(game._has_changed_evidence(), "stored photo unlocks final decision")
		var captured_path: String = game.run.photos[key]
		game._inspect_record(game.get_node("Site/Office/OfficeWindow"))
		check(game.mode == "office_submit", "reassessment returns to office")
		game._action(0)
		game._assessment.confirmed.emit()
		game._action(1)
		check(game.mode == "complete", "debrief")
		check(game.has_node("Results/Score") and game.get_node("Results/Score").is_visible_in_tree(), "automatic score")
		check(game.run.practice_rubric.get("score", {}).get("overall_rating", 0) >= 1, "persisted score")
		var completed: Dictionary = store.history(Level.level_id)[0]
		var outbox := preload("res://systems/attempts/hirac_checkpoint_store.gd").new()
		outbox.path = store.path
		var jobs := outbox.list_checkpoints(store.scope, Level.level_id)
		check(jobs.size() == variant + 1 and jobs.back().queued and jobs.back().checkpoint.attempt_id == id, "one durable evidence reference per completion")
		if variant == 0:
			check(game.get_node("Results/Score/%StageCount").text == "You identified 1 hazard", "missed targets must not inflate discoveries")
			var upload: Dictionary = jobs.back().checkpoint.upload
			check(upload.worksheets.initial.records.plate == "P-19" and upload.worksheets.reassessment.records.plate == "P-22", "file answers locked per stage")
			check(upload.mode == "practice" and upload.clientAttemptId == id, "field evidence keeps the original ID")
		else:
			check(not jobs.is_empty() and jobs.back().receipt.get("code") == "hirac_version_unavailable", "older saves must stay local")
		var overwrite := completed.duplicate(true)
		overwrite.state = "initial"
		check(not store.save(overwrite) and store.history(Level.level_id)[0].state == "complete", "cannot reopen completed work")
		check(completed.get("practice_rubric", {}).get("version") == 3, "Case 1 rubric saved")
		check(completed.get("practice_rubric", {}).get("criteria", []).size() == 4, "Case 1 rubric criteria")
		check(completed.practice_rubric.get("feedback", []).size() >= 2, "both worksheet stages have feedback")
		check(completed.practice_rubric.feedback.any(func(row): return row[1].contains("Hazard: Scaffold tag does not match register")), "check selected answer against rubric")
		check(completed.get("debrief", "").contains("Access restricted pending review"), "saved decision feedback")
		check(completed.get("debrief", "").contains("Missed:"), "saved missed hazards")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(captured_path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.run.photos["initial/equipment"]))
		var retry = Gen.start(Level, [], game.run)
		check(retry.selection == game.run.selection and not retry.entered and retry.id != id and retry.parent == id and retry.variant == variant, "retry")
		game.free()
	var legacy_run = Gen.start(Level, [])
	legacy_run.erase("flow_version")
	legacy_run.erase("event_id")
	check(store.save(legacy_run), "legacy fixture")
	var upgraded = store.history(Level.level_id)[0]
	var flow = preload("res://systems/hazards/changing_hazards.gd")
	flow.migrate(upgraded)
	check(store.save(upgraded), "migration saves successfully")
	check(store.history(Level.level_id)[0].flow_version == 2, "new version restored")
	check(store.db.query_with_bindings("SELECT payload FROM practice_backup WHERE owner=? AND id=?", [store.scope, legacy_run.id]), "backup query")
	check(store.db.query_result.size() == 1 and str_to_var(store.db.query_result[0].payload) == legacy_run, "original payload preserved")
	var original = Gen.start(Level, [])
	check(store.save(original), "start before restart")
	var replacement = Gen.start(Level, [], original)
	replacement.replaces = original.id
	check(store.save(replacement), "transactional restart")
	var records = store.history(Level.level_id)
	check(records[0].id == replacement.id and records[1].state == "abandoned", "restart history")
	store.scope = "student_b"
	check(store.history(Level.level_id).is_empty(), "learner isolation")
	store.db.close_db()
	store.db = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))
	print("Case 1 failures: ", failures)
	quit(failures)
