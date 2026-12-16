extends SceneTree

const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
const Store = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const Fixture = preload("res://tests/test_hirac_reassessment.gd")

func _initialize() -> void:
	var attempt = Attempt.new(Case.DATA, Case.reassessment_data())
	var draft: Dictionary = attempt.active.identify_hazard(Case.SPARK_HAZARD_ID)
	draft.likelihood_id = 3
	attempt.active.update_draft(draft)
	var restored = Attempt.restore(Case.DATA, Case.reassessment_data(), _round_trip(attempt))
	if not _check(restored != null and restored.attempt_id == attempt.attempt_id, "stable attempt ID"):
		return
	if not _check(restored.active.current_draft() == draft, "same selected hazard and partial answers"):
		return

	var field: Dictionary = restored.worksheet_field("initial", Case.SPARK_HAZARD_ID, "exposed_group_ids")
	if not _check(field.editable and field.value.is_empty() and field.options.size() >= 2, "shared field read"):
		return
	var groups := [field.options[0].id, field.options[1].id]
	if not _check(restored.edit_field("initial", Case.SPARK_HAZARD_ID, "exposed_group_ids", groups), "shared multi-select edit"):
		return
	if not _check(restored.edit_field("initial", Case.SPARK_HAZARD_ID, "exposed_group_ids", [groups[0]]), "shared multi-select replacement"):
		return
	restored = Attempt.restore(Case.DATA, Case.reassessment_data(), _round_trip(restored))
	if not _check(restored.active.current_draft().exposed_group_ids == [groups[0]], "shared edit survives restore"):
		return

	Fixture.fill(restored.active, Case.DATA, Case.SPARK_HAZARD_ID)
	restored.complete()
	restored = Attempt.restore(Case.DATA, Case.reassessment_data(), _round_trip(restored))
	if not _check(restored != null and restored.stage == "reassessment", "reassessment resumes"):
		return
	if not _check(restored.initial.read_only and restored.active.identified_hazard_ids().is_empty(), "initial locked and reassessment empty"):
		return
	if not _check(not restored.edit_field("initial", Case.SPARK_HAZARD_ID, "exposed_group_ids", []), "shared edit respects stage lock"):
		return
	var evidence: Dictionary = restored.evidence().initial
	restored.complete(true)
	restored = Attempt.restore(Case.DATA, Case.reassessment_data(), _round_trip(restored))
	if not _check(restored != null and restored.stage == "complete" and restored.active.read_only, "completed stage stays locked"):
		return
	if not _check(restored.evidence().initial == evidence, "submitted initial evidence stays unchanged"):
		return
	var incompatible := Case.DATA.duplicate(true)
	incompatible.fixture_version = "different-version"
	if not _check(Attempt.restore(incompatible, Case.reassessment_data(), _round_trip(restored)) == null, "reject incompatible content version"):
		return
	if not _check_sqlite(restored):
		return
	print("HIRAC attempt checkpoints and scoped SQLite storage passed")
	quit()

func _round_trip(attempt) -> Dictionary:
	return bytes_to_var(var_to_bytes(attempt.checkpoint()))

func _check(ok: bool, description: String) -> bool:
	if not ok:
		push_error("Checkpoint regression: " + description)
		quit(1)
	return ok



func _check_sqlite(completed) -> bool:
	var store := Store.new()
	store.path = "user://hirac-checkpoint-test-%s.sqlite" % str(Time.get_ticks_usec())
	var path := store.path
	var attempt_id: String = completed.attempt_id
	var ok := store.save_checkpoint("student-a", "hot-work", completed.checkpoint())
	var reopened := Store.new()
	reopened.path = path
	ok = ok and reopened.load_checkpoint("student-a", "hot-work", attempt_id) == completed.checkpoint()
	ok = ok and reopened.load_checkpoint("student-b", "hot-work", attempt_id).is_empty()
	var retry = Attempt.new(Case.DATA, Case.reassessment_data())
	ok = ok and reopened.save_checkpoint("student-a", "hot-work", retry.checkpoint())
	ok = ok and reopened.discard_checkpoint("student-a", "hot-work", retry.attempt_id)
	ok = ok and reopened.load_checkpoint("student-a", "hot-work", retry.attempt_id).is_empty()
	ok = ok and not reopened.discard_checkpoint("student-a", "hot-work", attempt_id)
	ok = ok and not reopened.save_checkpoint("student-a", "hot-work", completed.checkpoint())
	ok = ok and reopened.load_checkpoint("student-a", "hot-work", attempt_id) == completed.checkpoint()
	DirAccess.remove_absolute(path)
	return _check(ok, "SQLite retains completed attempts and isolates scope")
