extends SceneTree

const Student = preload("res://ui/account/student_account.tscn")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")

class StudentFixture extends "res://systems/account/account_client.gd":
	func _ready() -> void:
		config = {"api_origin": "https://example.test", "client_id": "fixture"}
		session = {"student_id": "assessment-tester", "refresh_token": "fixture"}

	func api(_path: String, _method := HTTPClient.METHOD_GET, _data := {}) -> Dictionary:
		return {"status": 0, "data": null}

	func refresh() -> int:
		return Result.OFFLINE


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var screen := Student.instantiate()
	screen.client.free()
	screen.client = StudentFixture.new()
	screen.client.cache.path = "user://account-hirac-fixture-%s.sqlite" % str(Time.get_ticks_usec())
	screen._hirac_store.path = "user://launch-hirac-fixture-%s.sqlite" % str(Time.get_ticks_usec())
	root.add_child(screen)
	await process_frame
	screen.busy = false
	screen.open_student_destination("Modules")
	var catalog: Control = screen.student_pages.get_node("Modules/Catalog")
	catalog.get_node("%OpenTutorialCard").pressed.emit()
	catalog.get_node("Workshop/%Tutorial").pressed.emit()
	if not _check(is_instance_valid(screen._tutorial), "signed-in student can launch"):
		return
	var first_id: String = screen._tutorial._attempt.attempt_id
	screen._tutorial._session.identify_hazard(Case.CABLE_HAZARD_ID)
	var answer: Dictionary = screen._tutorial._session.current_draft()
	answer.likelihood_id = 3
	screen._tutorial._apply_worksheet_draft(answer)
	screen._tutorial._request_leave()
	await process_frame
	screen._choose_hot_work()
	if not _check(screen.get_node("HotWorkPicker").ok_button_text == "Resume", "saved draft offers resume"):
		return
	screen.get_node("HotWorkPicker").hide()
	screen.get_node("HotWorkPicker").confirmed.emit()
	if not _check(screen._tutorial._attempt.attempt_id == first_id and screen._tutorial._session.current_draft() == answer, "resume restores the same attempt and answer"):
		return
	screen._tutorial._request_leave()
	await process_frame
	screen._choose_hot_work()
	screen.get_node("HotWorkPicker").custom_action.emit(&"new")
	var confirm := screen.get_node_or_null("DiscardHotWork")
	if not _check(confirm != null and confirm.visible and screen._tutorial == null, "start over waits for confirmation"):
		return
	confirm.get_cancel_button().pressed.emit()
	await process_frame
	if not _check(not confirm.visible and screen._tutorial == null, "cancel closes the discard prompt"):
		return
	screen._choose_hot_work()
	screen.get_node("HotWorkPicker").custom_action.emit(&"new")
	confirm.close_requested.emit()
	await process_frame
	if not _check(not confirm.visible and screen._tutorial == null, "closing the prompt leaves the draft alone"):
		return
	screen._choose_hot_work()
	screen.get_node("HotWorkPicker").hide()
	screen.get_node("HotWorkPicker").confirmed.emit()
	if not _check(screen._tutorial._attempt.attempt_id == first_id and screen._tutorial._session.current_draft() == answer, "cancel preserves the original draft"):
		return
	screen._tutorial._request_leave()
	await process_frame
	screen._choose_hot_work()
	screen.get_node("HotWorkPicker").custom_action.emit(&"new")
	confirm.get_ok_button().pressed.emit()
	if not _check(screen._tutorial._attempt.attempt_id != first_id and screen._tutorial._session.identified_hazard_ids().is_empty(), "start over begins a new blank attempt"):
		return
	if not _check(screen._hirac_store.load_checkpoint(screen.client.cache_scope(), "hot-work", first_id).is_empty(), "old draft is discarded"):
		return
	screen._tutorial._request_leave()
	await process_frame
	screen.open_student_destination("Progress")
	var progress: Control = screen.student_pages.get_node("Progress")
	if not _check(progress.has_node("Actions/Sync"), "progress offers manual sync"):
		return
	if not _check(progress.get_node("Summary").text.contains("Complete a Hot Work"), "draft stays out of history"):
		return
	var attempt = preload("res://systems/assessment/hirac_attempt.gd").new(Case.DATA, Case.reassessment_data(), preload("res://content/cases/hot_work/hot_work_rubric_v1.gd").package())
	preload("res://tests/test_hirac_reassessment.gd").fill(attempt.active, Case.DATA, Case.SPARK_HAZARD_ID)
	if not _check(attempt.complete().is_empty() and attempt.complete(true).is_empty() and screen._hirac_store.save_checkpoint(screen.client.cache_scope(), "hot-work", attempt.checkpoint()), "save complete"):
		return
	progress.get_node("Actions/Sync").pressed.emit()
	await process_frame
	if not _check(progress.get_node("Summary").text.contains("1 attempt waiting to sync") and progress.get_node("Records").get_child_count() == 1, "offline sync retains one pending attempt"):
		return
	var row = progress.get_node("Records").get_child(0)
	if not _check(row.get_node("Title").text == "Hot Work · First attempt" and row.get_node("Rating").text.contains("out of 4"), "readable practice result"):
		return
	if not _check(progress.format_completion(1704067200, 480) == "Jan 1, 2024 at 8:00 AM" and progress.format_completion(1704067200, -300) == "Dec 31, 2023 at 7:00 PM", "device date and time across midnight"):
		return
	screen.client.session.student_id = "second-student"
	screen.open_student_destination("Progress")
	if not _check(progress.get_node("Records").get_child_count() == 0, "account switch clears progress"):
		return
	DirAccess.remove_absolute(screen._hirac_store.path)
	if FileAccess.file_exists(screen.client.cache.path):
		DirAccess.remove_absolute(screen.client.cache.path)
	print("Signed-in hot-work launch, resume and start over passed")
	quit()

func _check(valid: bool, message: String) -> bool:
	if not valid:
		push_error("HIRAC student launcher regression: " + message)
		quit(1)
	return valid
