extends SceneTree

const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
const Store = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const Sync = preload("res://systems/sync/hirac_attempt_sync.gd")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")
const Fixture = preload("res://tests/test_hirac_reassessment.gd")
const LEVEL := "hot-work"

class FailingStore extends "res://systems/attempts/hirac_checkpoint_store.gd":
	func record_sync(scope: String, level_id: String, attempt_id: String, status: String, receipt: Dictionary) -> bool:
		if status == "confirmed":
			return false
		return super.record_sync(scope, level_id, attempt_id, status, receipt)


class FakeTransport extends Node:
	var scope := "student-fixture"
	var lose_first_reply := true
	var response_status := 0
	var assessment := {}
	var calls: Array[Dictionary] = []
	var failures := {}
	var receipts := {}

	func cache_scope() -> String:
		return scope

	func api(path: String, method: int, body: Dictionary) -> Dictionary:
		if path != "attempts/hirac" or method != HTTPClient.METHOD_POST:
			return {"status": 400, "data": null}
		calls.append(body.duplicate(true))
		if receipts.has(body.clientAttemptId):
			return {"status": 200, "data": receipts[body.clientAttemptId]}
		if failures.has(body.clientAttemptId):
			return {"status": 409, "data": {"code": failures[body.clientAttemptId]}}
		if lose_first_reply:
			lose_first_reply = false
			return {"status": response_status, "data": null}
		return {"status": 200, "data": {
			"clientAttemptId": body.clientAttemptId, "attemptId": Attempt._new_attempt_id(),
			"assessment": JSON.parse_string(JSON.stringify(assessment)),
		}}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var store := Store.new()
	store.path = "user://hirac-sync-test-%s.sqlite" % str(Time.get_ticks_usec())
	var client := FakeTransport.new()
	root.add_child(client)
	var sync := Sync.new()
	var first := Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package())
	if not _finish(first, store, client.scope):
		return
	var retry := first.corrective_retry()
	if not _finish(retry, store, client.scope):
		return
	await sync.flush(client, store)
	if not _check(client.calls.size() == 1 and store.list_checkpoints(client.scope, LEVEL)[0].status == "pending", "a lost reply keeps the original pending"):
		return
	client.assessment = {"status": "confirmed"}
	await sync.flush(client, store)
	if not _check(client.calls.size() == 2 and store.list_checkpoints(client.scope, LEVEL)[0].status == "pending", "incomplete receipt cannot release a retry"):
		return
	var valid := first.assessment_result()
	valid.status = "confirmed"
	for issue in ["missing total", "foreign hazard", "malformed item", "wrong rating", "extra credit", "invalid field type"]:
		client.assessment = valid.duplicate(true)
		match issue:
			"missing total": client.assessment.erase("overall_rating")
			"foreign hazard": client.assessment.items[0].hazard = Case.CABLE_HAZARD_ID
			"malformed item": client.assessment.items[0] = {}
			"wrong rating": client.assessment.overall_rating = 0
			"extra credit": client.assessment.items[0].earned = 99
			"invalid field type": client.assessment.items[2].field = {}
		await sync.flush(client, store)
		if not _check(store.list_checkpoints(client.scope, LEVEL)[0].status == "pending", issue):
			return
	var original_calls := client.calls.size()
	client.assessment = valid
	await sync.flush(client, store)
	if not _check(client.calls.size() == original_calls + 2 and client.calls[0] == client.calls[original_calls], "retry sends the original payload"):
		return
	if not _check(client.calls.back().retryOfClientAttemptId == first.attempt_id, "parent is acknowledged before retry"):
		return
	var entries: Array = store.list_checkpoints(client.scope, LEVEL)
	if not _check(entries[0].status == "confirmed" and entries[1].status == "confirmed", "receipts are saved"):
		return
	if not _check(entries[0].checkpoint.assessment.status == "provisional" and entries[0].receipt.assessment.status == "confirmed", "offline and server results are stored separately"):
		return
	client.scope = "different-student"
	await sync.flush(client, store)
	if not _check(client.calls.size() == original_calls + 2 and store.list_checkpoints(client.scope, LEVEL).is_empty(), "another learner cannot read or upload these attempts"):
		return
	client.scope = "expired-session"
	client.lose_first_reply = true
	client.response_status = 401
	if not _finish(Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package()), store, client.scope):
		return
	await sync.flush(client, store)
	var pending: Dictionary = store.list_checkpoints(client.scope, LEVEL)[0]
	if not _check(pending.status == "pending" and pending.receipt.code == "sign_in_required", "expired session keeps actionable pending status"):
		return
	await sync.flush(client, store)
	if not _check(store.list_checkpoints(client.scope, LEVEL)[0].status == "confirmed", "valid session replaces sign-in guidance"):
		return
	for code in ["hirac_version_unavailable", "invalid_answer_field"]:
		client.scope = code
		var parent := Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package())
		if not _finish(parent, store, client.scope): return
		var child := parent.corrective_retry()
		if not _finish(child, store, client.scope): return
		var independent := Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package())
		if not _finish(independent, store, client.scope): return
		client.failures[parent.attempt_id] = code
		client.assessment = valid
		await sync.flush(client, store)
		var rows: Array = store.list_checkpoints(client.scope, LEVEL)
		if not _check(rows[2].status == "confirmed", "independent uploads continue"): return
		if not _check(rows[0].status == ("pending" if code == "hirac_version_unavailable" else "attention"), "parent status retained"): return
		if not _check(rows[1].status == ("pending" if code == "hirac_version_unavailable" else "blocked"), "dependent status follows parent"): return
		var notifications: Array = []
		var capture := func(id: String, _assessment: Dictionary): notifications.append(id)
		sync.confirmation_saved.connect(capture)
		await sync.flush(client, store)
		sync.confirmation_saved.disconnect(capture)
		if not _check(notifications.is_empty(), "unchanged sync state emits no notification"): return
		var reopened := Store.new()
		reopened.path = store.path
		await Sync.new().flush(client, reopened)
		if not _check(reopened.list_checkpoints(client.scope, LEVEL)[1].status == rows[1].status, "dependency status survives restart"): return
		if code == "invalid_answer_field":
			if not _check(store.record_sync(client.scope, LEVEL, parent.attempt_id, "pending", {}), "parent recovery saved"): return
		client.failures.erase(parent.attempt_id)
		await sync.flush(client, store)
		if not _check(store.list_checkpoints(client.scope, LEVEL)[1].status == "confirmed", "recovered parent releases retry"): return
	for malformed in [{}, null, {"assessment": {"status": "confirmed"}}]:
		client.scope = "invalid-receipt-%s" % Time.get_ticks_usec()
		var parent := Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package())
		if not _finish(parent, store, client.scope): return
		var child := parent.corrective_retry()
		if not _finish(child, store, client.scope): return
		var independent := Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package())
		if not _finish(independent, store, client.scope): return
		client.receipts[parent.attempt_id] = malformed
		client.assessment = valid
		await sync.flush(client, store)
		var rows: Array = store.list_checkpoints(client.scope, LEVEL)
		if not _check(rows[0].status == "pending" and rows[0].receipt.code == "invalid_confirmation", "invalid receipt remains recoverable"): return
		if not _check(rows[1].status == "pending" and rows[2].status == "confirmed", "invalid receipt blocks only dependent retry"): return
		var notices: Array = []
		var capture := func(id: String, _assessment: Dictionary): notices.append(id)
		sync.confirmation_saved.connect(capture)
		await sync.flush(client, store)
		sync.confirmation_saved.disconnect(capture)
		if not _check(notices.is_empty(), "repeated invalid receipt preserves review"): return
		client.receipts.erase(parent.attempt_id)
		await sync.flush(client, store)
		if not _check(store.list_checkpoints(client.scope, LEVEL)[1].status == "confirmed", "corrected receipt releases child"): return
	client.scope = "confirmation-storage-failure"
	for index in 2:
		if not _finish(Attempt.new(Case.DATA, Case.reassessment_data(), Rubric.package()), store, client.scope): return
	var failing_store := FailingStore.new()
	failing_store.path = store.path
	var previous_calls := client.calls.size()
	await sync.flush(client, failing_store)
	if not _check(client.calls.size() == previous_calls + 1, "confirmation storage failure pauses uploads"): return
	if not _check(store.list_checkpoints(client.scope, LEVEL)[0].status == "pending", "storage failure preserves pending evidence"): return
	DirAccess.remove_absolute(store.path)
	client.queue_free()
	print("HIRAC upload replay, parent order and owner isolation passed")
	quit()


func _finish(attempt: RefCounted, store: RefCounted, scope: String) -> bool:
	Fixture.fill(attempt.active, Case.DATA, Case.SPARK_HAZARD_ID)
	return _check(attempt.complete().is_empty() and attempt.complete(true).is_empty()
		and store.save_checkpoint(scope, LEVEL, attempt.checkpoint()), "test attempt saved")


func _check(condition: bool, description: String) -> bool:
	if not condition:
		push_error("HIRAC sync regression: " + description)
		quit(1)
	return condition
