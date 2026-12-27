extends RefCounted
## Uploads immutable student checkpoints in local creation order.

const Receipt := preload("res://systems/assessment/hirac_receipt.gd")
const Attempt := preload("res://systems/assessment/hirac_attempt.gd")
const LEVEL := "hot-work"
const PATH := "attempts/hirac"

signal confirmation_saved(attempt_id: String, assessment: Dictionary)

var busy := false

func flush(client: Node, store: RefCounted) -> void:
	var scope: String = client.cache_scope()
	if busy or scope.is_empty():
		return
	busy = true
	var device: String = store.device_id(scope, LEVEL, Attempt._new_attempt_id())
	if not device.is_empty():
		await _flush_pending(client, store, scope, device)
	busy = false


func _flush_pending(client: Node, store: RefCounted, scope: String, device: String) -> void:
	var acknowledged := {}
	var rejected := {}
	for entry: Dictionary in store.list_checkpoints(scope, LEVEL):
		var saved: Dictionary = entry.checkpoint
		var id: String = saved.attempt_id
		if entry.status == "confirmed":
			acknowledged[id] = true
			continue
		if client.cache_scope() != scope:
			return
		if entry.status == "attention":
			rejected[id] = true
			continue
		if not _eligible(saved):
			continue
		var parent: String = saved.get("retry_of_id", "")
		if not parent.is_empty() and not acknowledged.has(parent):
			if rejected.has(parent):
				rejected[id] = true
				if (entry.status != "blocked" or entry.receipt != {"code": "retry_parent_rejected", "parent_id": parent}) and store.record_sync(scope, LEVEL, id, "blocked", {"code": "retry_parent_rejected", "parent_id": parent}):
					confirmation_saved.emit(id, {})
			elif entry.status == "blocked":
				if store.record_sync(scope, LEVEL, id, "pending", {"code": "retry_parent_pending"}):
					confirmation_saved.emit(id, {})
			continue
		var reply: Dictionary = await client.api(PATH, HTTPClient.METHOD_POST, _payload(saved, device))
		if client.cache_scope() != scope:
			return
		if reply.status == 200:
			if not Receipt.matches(reply.data, saved):
				var reason := {"code": "invalid_confirmation"}
				if entry.status != "pending" or entry.receipt != reason:
					if not store.record_sync(scope, LEVEL, id, "pending", reason):
						return
					confirmation_saved.emit(id, {})
				continue
			if store.record_sync(scope, LEVEL, id, "confirmed", reply.data):
				acknowledged[id] = true
				confirmation_saved.emit(id, reply.data.assessment)
			else:
				return
		elif reply.status == 401:
			if (entry.status != "pending" or entry.receipt != {"code": "sign_in_required"}) and store.record_sync(scope, LEVEL, id, "pending", {"code": "sign_in_required"}):
				confirmation_saved.emit(id, {})
			return
		elif reply.status in [400, 409, 413, 422]:
			var code: String = reply.data.get("code", "submission_rejected") if reply.data is Dictionary else "submission_rejected"
			if code == "hirac_version_unavailable":
				if entry.status == "pending" and entry.receipt == {"code": code}:
					continue
				if not store.record_sync(scope, LEVEL, id, "pending", {"code": code}):
					return
				confirmation_saved.emit(id, {})
				continue
			rejected[id] = true
			if store.record_sync(scope, LEVEL, id, "attention", {"code": code}):
				confirmation_saved.emit(id, {})
		else:
			# Authentication and temporary network failures leave the immutable payload pending.
			return


func _eligible(saved: Dictionary) -> bool:
	return (saved.get("stage") == "complete" and saved.get("format") == 2
		and not saved.get("assessment", {}).is_empty() and saved.get("started_unix", 0) > 0
		and saved.get("completed_unix", 0) >= saved.started_unix)


func _payload(saved: Dictionary, device: String) -> Dictionary:
	var parent: String = saved.get("retry_of_id", "")
	return {
		"clientAttemptId": saved.attempt_id,
		"deviceId": device,
		"retryOfClientAttemptId": null if parent.is_empty() else parent,
		"caseVersionId": saved.case_version_id,
		"reassessmentVersionId": saved.reassessment_version,
		"rubricVersionId": saved.rubric_version_id,
		"startedAt": Time.get_datetime_string_from_unix_time(saved.started_unix) + "Z",
		"completedAt": Time.get_datetime_string_from_unix_time(saved.completed_unix) + "Z",
		"worksheets": {"initial": _worksheet(saved.initial), "reassessment": _worksheet(saved.reassessment)},
	}


func _worksheet(snapshot: Dictionary) -> Dictionary:
	return {"identified": snapshot.identified, "order": snapshot.order, "drafts": snapshot.drafts}
