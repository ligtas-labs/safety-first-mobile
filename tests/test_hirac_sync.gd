extends SceneTree

const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
const Store = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const Sync = preload("res://systems/sync/hirac_attempt_sync.gd")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")
const Fixture = preload("res://tests/test_hirac_reassessment.gd")
const LEVEL := "hot-work"

class FakeTransport extends Node:
	var scope := "student-fixture"
	var lose_first_reply := true
	var response_status := 0
	var calls: Array[Dictionary] = []

	func cache_scope() -> String:
		return scope

	func api(path: String, method: int, body: Dictionary) -> Dictionary:
		if path != "attempts/hirac" or method != HTTPClient.METHOD_POST:
			return {"status": 400, "data": null}
		calls.append(body.duplicate(true))
		if lose_first_reply:
			lose_first_reply = false
			return {"status": response_status, "data": null}
		return {"status": 200, "data": {
			"clientAttemptId": body.clientAttemptId, "attemptId": "server-" + body.clientAttemptId,
			"assessment": {"status": "confirmed", "overall_rating": 2.5, "passes": false},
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
	await sync.flush(client, store)
	if not _check(client.calls.size() == 3 and client.calls[0] == client.calls[1], "retry sends the original payload"):
		return
	if not _check(client.calls[2].retryOfClientAttemptId == first.attempt_id, "parent is acknowledged before retry"):
		return
	var entries: Array = store.list_checkpoints(client.scope, LEVEL)
	if not _check(entries[0].status == "confirmed" and entries[1].status == "confirmed", "receipts are saved"):
		return
	if not _check(entries[0].checkpoint.assessment.status == "provisional" and entries[0].receipt.assessment.status == "confirmed", "offline and server results are stored separately"):
		return
	client.scope = "different-student"
	await sync.flush(client, store)
	if not _check(client.calls.size() == 3 and store.list_checkpoints(client.scope, LEVEL).is_empty(), "another learner cannot read or upload these attempts"):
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
