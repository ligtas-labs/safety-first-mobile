extends SceneTree

const Tutorial = preload("res://content/cases/hot_work/hirac_tutorial.tscn")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")
const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
const Fixture = preload("res://tests/test_hirac_reassessment.gd")
const Store = preload("res://systems/attempts/hirac_checkpoint_store.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path := "user://hirac-durable-test-%s.sqlite" % str(Time.get_ticks_usec())
	var store := Store.new()
	store.path = "user://missing-hirac-test-directory/attempt.sqlite"
	var scene := Tutorial.instantiate()
	scene.configure_checkpoint("student:fixture", store)
	root.add_child(scene)
	Fixture.fill(scene._attempt.active, Case.DATA, Case.SPARK_HAZARD_ID)
	var attempt_id: String = scene._attempt.attempt_id
	var choice: Dictionary = scene._attempt.active.current_draft()
	_submit(scene)
	if not _check(scene._attempt.stage == "initial" and scene._attempt.active.current_draft() == choice, "failed save preserves editable initial stage"):
		return

	store.path = path
	_submit(scene)
	if not _check(scene._attempt.stage == "reassessment" and scene._attempt.initial.read_only, "successful save advances stage"):
		return
	var initial_save := store.load_checkpoint("student:fixture", "hot-work", attempt_id)
	if not _check(initial_save.get("case_version_id") == Case.DATA.fixture_version and initial_save.get("rubric_version_id") == Rubric.VERSION_ID and initial_save.get("assessment", {}).is_empty(), "initial save pins versions without assigning a result"):
		return
	scene.free()

	var reopened := Tutorial.instantiate()
	if not _check(reopened.configure_checkpoint("student:fixture", store, attempt_id), "checkpoint reopened"):
		return
	root.add_child(reopened)
	if not _check(reopened._session == reopened._attempt.active and reopened._attempt.initial.read_only, "restored session and lock"):
		return
	store.path = "user://missing-hirac-test-directory/attempt.sqlite"
	_submit(reopened)
	if not _check(reopened._attempt.stage == "reassessment" and reopened._attempt.assessment_result().is_empty(), "failed final save leaves reassessment open without exposing a grade"):
		return
	store.path = path
	_submit(reopened)
	var completed := store.load_checkpoint("student:fixture", "hot-work", attempt_id)
	if not _check(completed.get("stage") == "complete", "confirmed empty reassessment saved"):
		return
	store.path = "user://missing-hirac-test-directory/attempt.sqlite"
	var original_attempt = reopened._attempt
	reopened._retry_attempt()
	if not _check(reopened._result.visible and reopened._attempt == original_attempt and reopened._result.get_node("%Note").text.contains("Could not save retry"), "failed retry keeps visible results and original attempt"):
		return
	store.path = path
	var assessment: Dictionary = completed.get("assessment", {})
	if not _check(not assessment.is_empty(), "assessment saved with worksheets"):
		return
	if not _check(assessment.area_ratings.reassessment == 1 and not assessment.passes, "omissions affect the saved result"):
		return
	var feedback := PackedStringArray()
	for label in reopened._result.find_children("*", "Label", true, false):
		feedback.append(label.text)
	var text := "\n".join(feedback)
	for expected in ["Your answer · 3", "Best answer · 4 (3/3)", "3 × 4 = 12 · High risk", "Aim for at least 2 out of 4 in reassessment."]:
		if not _check(text.contains(expected), "debrief shows " + expected):
			return
	if not _check(assessment.area_percentages.reassessment == 0.0 and reopened._result.get_node("%Status").text.begins_with("Saved on this device"), "saved percentage and provisional summary"):
		return
	for item: Dictionary in assessment.items:
		if item.stage == "reassessment" and not _check(item.earned == 0 and item.get("hazard", "").is_empty() and not str(item).contains("cable"), "missed feedback conceals the hazard"):
			return
	reopened._retry_attempt()
	var retry_save := store.load_checkpoint("student:fixture", "hot-work", reopened._attempt.attempt_id)
	if not _check(retry_save.get("retry_of_id") == attempt_id and reopened._attempt.stage == "initial" and reopened.identified_hazard_ids().is_empty(), "retry is linked, saved, and starts empty"):
		return
	if not _check(store.load_checkpoint("student:fixture", "hot-work", attempt_id).get("assessment") == assessment, "retry preserves the previous assessment"):
		return
	reopened.free()
	# Simulate a confirmation saved before the client checked the returned worksheet.
	var invalid := assessment.duplicate(true)
	invalid.status = "confirmed"
	invalid.items[0].hazard = Case.CABLE_HAZARD_ID
	var receipt := {"assessment": invalid, "clientAttemptId": attempt_id, "attemptId": Attempt._new_attempt_id()}
	var db = ClassDB.instantiate("SQLite")
	db.path = path
	if not _check(db.open_db() and db.query_with_bindings(
		"INSERT INTO hirac_sync VALUES (?, ?, ?, ?, ?)",
		["student:fixture", "hot-work", attempt_id, "confirmed", var_to_bytes(receipt)]
	), "seed incompatible historical receipt"):
		return
	db.close_db()
	var resumed := Tutorial.instantiate()
	resumed.account_launch = true
	if not _check(resumed.configure_checkpoint("student:fixture", store, retry_save.attempt_id), "retry resumes offline"):
		return
	root.add_child(resumed)
	var previous := resumed.get_node_or_null("CameraLayer/PreviousResult")
	if not _check(previous != null and previous.visible, "retry offers previous feedback"):
		return
	Fixture.fill(resumed._attempt.active, Case.DATA, Case.CABLE_HAZARD_ID)
	var before: Dictionary = resumed._attempt.checkpoint()
	previous.pressed.emit()
	var recovered: Array = store.list_checkpoints("student:fixture", "hot-work")
	if not _check(recovered[0].status == "pending" and recovered[0].checkpoint.assessment == assessment, "invalid stored confirmation reopens pending with original grade"):
		return
	for status in ["Saved on this device", "Saved to your account"]:
		if status == "Saved to your account":
			var confirmed: Dictionary = assessment.duplicate(true)
			confirmed.status = "confirmed"
			store.record_sync("student:fixture", "hot-work", attempt_id, "confirmed", {
				"clientAttemptId": attempt_id, "attemptId": Attempt._new_attempt_id(), "assessment": confirmed,
			})
			resumed.refresh_confirmation(attempt_id, confirmed)
		if not _check(resumed._result.visible and resumed._result.get_node("%Status").text.begins_with(status) and not resumed._result.get_node("%Retry").is_visible_in_tree(), "parent opens read-only with its own status"):
			return
		var labels := PackedStringArray()
		for label in resumed._result.find_children("*", "Label", true, false):
			labels.append(label.text)
		if not _check("\n".join(labels).contains("Your answer · 3"), "parent feedback uses its saved choices"):
			return
	resumed._result.get_node("%Close").pressed.emit()
	if not _check(resumed._attempt.checkpoint() == before and not resumed._result.visible, "return preserves the active retry"):
		return
	resumed.free()
	var archived := Tutorial.instantiate()
	if not _check(archived.configure_checkpoint("student:fixture", store, attempt_id), "completed attempt reopens"):
		return
	if not _check(archived._attempt.checkpoint().get("assessment") == assessment, "saved score reopens unchanged"):
		return
	archived.free()
	var wrong_rubric := Rubric.package()
	wrong_rubric.version_id = "hot_work_rubric_unavailable"
	if not _check(Attempt.restore(Case.DATA, Case.reassessment_data(), completed, wrong_rubric) == null, "different rubric cannot replace the pinned version"):
		return
	var archived_rubric := Rubric.package()
	archived_rubric.criteria = []
	var restored := Attempt.restore(Case.DATA, Case.reassessment_data(), completed, archived_rubric)
	if not _check(restored != null and restored.checkpoint().get("assessment") == assessment, "restoration reads the archived result without running the grader"):
		return
	var legacy_data := Case.legacy_initial_data()
	var legacy := Attempt.new(legacy_data, Case.reassessment_data(true))
	Fixture.fill(legacy.active, legacy_data, Case.CABLE_HAZARD_ID)
	var legacy_answer: Dictionary = legacy.active.current_draft()
	legacy_answer.possible_harm_option_id = &"smoke_exposure"
	legacy.active.update_draft(legacy_answer)
	if not _check(store.save_checkpoint("student:fixture", "hot-work", legacy.checkpoint()), "legacy checkpoint saved"):
		return
	var legacy_scene := Tutorial.instantiate()
	if not _check(legacy_scene.configure_checkpoint("student:fixture", store, legacy.attempt_id), "unscored legacy checkpoint reopens"):
		return
	if not _check(legacy_scene._attempt.active.current_draft() == legacy_answer and legacy_scene._attempt.assessment_result().is_empty(), "legacy checkpoint keeps original choices and no invented grade"):
		return
	legacy_scene.free()
	DirAccess.remove_absolute(path)
	print("HIRAC tutorial durable submission and recovery passed")
	quit()

func _submit(scene) -> void:
	scene.get_node("CameraLayer/SubmitAssessment").pressed.emit()
	scene._assessment.get_node("%Confirm").pressed.emit()

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("Durable submission regression: " + message)
		quit(1)
	return ok
