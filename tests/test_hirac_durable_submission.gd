extends SceneTree

const Tutorial = preload("res://content/cases/hot_work/hirac_tutorial.tscn")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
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
	scene.free()

	var reopened := Tutorial.instantiate()
	if not _check(reopened.configure_checkpoint("student:fixture", store, attempt_id), "checkpoint reopened"):
		return
	root.add_child(reopened)
	if not _check(reopened._session == reopened._attempt.active and reopened._attempt.initial.read_only, "restored session and lock"):
		return
	_submit(reopened)
	if not _check(store.load_checkpoint("student:fixture", "hot-work", attempt_id).get("stage") == "complete", "confirmed empty reassessment saved"):
		return
	reopened.free()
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
