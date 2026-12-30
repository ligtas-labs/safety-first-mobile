extends RefCounted
## Uploads immutable student checkpoints in local creation order.

const Receipt := preload("res://systems/assessment/hirac_receipt.gd")
const Attempt := preload("res://systems/assessment/hirac_attempt.gd")
const LEVEL := "hot-work"
const PATH := "attempts/hirac"

signal confirmation_saved(attempt_id: String, assessment: Dictionary)

var busy := false

func flush(client: Node, store: RefCounted, manual := true) -> void:
	var scope: String = client.cache_scope()
	if busy or scope.is_empty():
		return
	busy = true
	var device: String = store.device_id(scope, LEVEL, Attempt._new_attempt_id())
	if not device.is_empty():
		for level in [LEVEL, "work_at_height"]:
			if client.cache_scope() != scope: break
			await _flush_pending(client, store, scope, device, manual, level)
		if client.cache_scope() == scope:
			await _flush_drafts(client, store, scope, device)
	busy = false


func _flush_pending(client: Node, store: RefCounted, scope: String, device: String, manual: bool, level: String) -> void:
	var acknowledged := {}
	var rejected := {}
	var superseded := {}
	var entries: Array = store.list_checkpoints(scope, level)
	var local_ids := {}
	for row in entries: local_ids[row.checkpoint.attempt_id] = true
	for entry: Dictionary in entries:
		var saved: Dictionary = entry.checkpoint
		var id: String = saved.attempt_id
		if entry.status == "confirmed":
			acknowledged[id] = true
			continue
		if client.cache_scope() != scope:
			return
		if entry.status == "superseded":
			superseded[id] = true
			continue
		if entry.status == "attention":
			rejected[id] = true
			continue
		if not entry.get("queued", false) or not _eligible(saved):
			continue
		var parent: String = saved.get("retry_of_id", "")
		if saved.get("format") == 3:
			var body: Dictionary = saved.upload
			parent = body.get("previousAttemptId") if body.get("previousAttemptId") else ""
			if superseded.has(parent) or superseded.has(body.get("prerequisiteId")):
				store.record_sync(scope, level, id, "superseded", {"code": "authority_revoked"})
				superseded[id] = true
				continue
			if body.mode == "independent" and local_ids.has(body.get("prerequisiteId")) and not acknowledged.has(body.get("prerequisiteId")):
				continue
		if not parent.is_empty() and (level == LEVEL or local_ids.has(parent)) and not acknowledged.has(parent):
			if rejected.has(parent):
				rejected[id] = true
				if (entry.status != "blocked" or entry.receipt != {"code": "retry_parent_rejected", "parent_id": parent}) and store.record_sync(scope, level, id, "blocked", {"code": "retry_parent_rejected", "parent_id": parent}):
					confirmation_saved.emit(id, {})
			elif entry.status == "blocked":
				if store.record_sync(scope, level, id, "pending", {"code": "retry_parent_pending"}):
					confirmation_saved.emit(id, {})
			continue
		if not store.claim(scope, level, id, manual):
			continue
		var payload := _payload(saved, device)
		var reply: Dictionary = await client.api(PATH, HTTPClient.METHOD_POST, payload)
		if client.cache_scope() == scope and reply.status == 401 and client.has_method("refresh"):
			if await client.refresh() == 0 and client.cache_scope() == scope:
				reply = await client.api(PATH, HTTPClient.METHOD_POST, payload)
		if client.cache_scope() != scope:
			store.release(scope, level, id)
			return
		var delay := 0
		var error := ""
		if reply.status in [0, 408, 429] or reply.status >= 500:
			var seconds: int = [5, 15, 30, 60, 300, 900][mini(entry.tries, 5)]
			delay = mini(900, ceili(seconds * randf_range(0.9, 1.1)))
			error = "rate_limited" if reply.status == 429 else "temporary"
			if reply.get("retry_after", 0) > 0:
				error = "retry_after"
				delay = maxi(delay, reply.retry_after)
		elif reply.status == 401:
			error = "sign_in_required"
			delay = 2147483647
		elif reply.status == 409:
			error = reply.data.get("code", "") if reply.data is Dictionary else ""
			if saved.get("format") == 5 and error == "unsupported_hirac_version": error = "hirac_version_unavailable"
			if error in ["hirac_version_unavailable", "retry_parent_unavailable", "guided_completion_pending"]:
				delay = 900
			else:
				error = "conflict"
		elif reply.status == 200 and not Receipt.matches(reply.data, saved):
			error = "invalid_confirmation"
			delay = 900
		# No await after release. The receipt is applied before another foreground callback.
		store.release(scope, level, id, error, delay)
		if error in ["temporary", "rate_limited", "retry_after"]:
			continue
		if client.cache_scope() != scope:
			return
		if reply.status == 200:
			if not Receipt.matches(reply.data, saved):
				var reason := {"code": "invalid_confirmation"}
				if entry.status != "pending" or entry.receipt != reason:
					if not store.record_sync(scope, level, id, "pending", reason):
						return
					confirmation_saved.emit(id, {})
				continue
			if store.record_sync(scope, level, id, "confirmed", reply.data):
				acknowledged[id] = true
				confirmation_saved.emit(id, reply.data.assessment)
			else:
				return
		elif reply.status == 401:
			if (entry.status != "pending" or entry.receipt != {"code": "sign_in_required"}) and store.record_sync(scope, level, id, "pending", {"code": "sign_in_required"}):
				confirmation_saved.emit(id, {})
			return
		elif reply.status in [400, 403, 409, 413, 422]:
			var code: String = reply.data.get("code", "submission_rejected") if reply.data is Dictionary else "submission_rejected"
			if code not in ["hirac_version_unavailable", "retry_parent_unavailable", "guided_completion_pending", "invalid_answer_field", "attempt_payload_conflict", "authority_revoked", "unsupported_hirac_version"]:
				code = "forbidden" if reply.status == 403 else "submission_rejected"
			if saved.get("format") == 5 and code == "unsupported_hirac_version": code = "hirac_version_unavailable"
			if code in ["hirac_version_unavailable", "retry_parent_unavailable", "guided_completion_pending"]:
				if entry.status == "pending" and entry.receipt == {"code": code}:
					continue
				if not store.record_sync(scope, level, id, "pending", {"code": code}):
					return
				confirmation_saved.emit(id, {})
				continue
			if code == "authority_revoked":
				superseded[id] = true
				store.record_sync(scope, level, id, "superseded", {"code": code})
				continue
			rejected[id] = true
			if store.record_sync(scope, level, id, "attention", {"code": code}):
				confirmation_saved.emit(id, {})
		else:
			# Authentication and temporary network failures leave the immutable payload pending.
			return


func _eligible(saved: Dictionary) -> bool:
	if saved.get("format") in [3, 5]:
		return saved.get("stage") == "complete" and saved.get("upload") is Dictionary
	return (saved.get("stage") == "complete" and saved.get("format") == 2
		and not saved.get("assessment", {}).is_empty() and saved.get("started_unix", 0) > 0
		and saved.get("completed_unix", 0) >= saved.started_unix)


func _payload(saved: Dictionary, device: String) -> Dictionary:
	if saved.get("format") in [3, 5]:
		var body: Dictionary = saved.upload.duplicate(true)
		if saved.format == 5: body.deviceId = device
		_restore_integer(body, "schemaVersion")
		_restore_integer(body, "authorityRevision")
		for sheet in body.get("worksheets", {}).values():
			for draft in sheet.get("drafts", {}).values():
				_restore_integer(draft, "likelihood_id")
				_restore_integer(draft, "severity_id")
		return body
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

func setup_height(client: Node, store: RefCounted, recover_revision := -1) -> Dictionary:
	var scope: String = client.cache_scope()
	if scope.is_empty() or scope == "debug-guest-v1": return {}
	var device: String = store.device_id(scope, "work_at_height", Attempt._new_attempt_id())
	if device.is_empty(): return {}
	var body := {"deviceId": device}
	if recover_revision >= 0: body.recoverRevision = recover_revision
	var reply: Dictionary = await client.api(PATH + "/setup", HTTPClient.METHOD_POST, body)
	if client.cache_scope() != scope or not reply.data is Dictionary: return {}
	if reply.status != 200: return reply.data
	var remote: Dictionary = reply.data.duplicate(true)
	if not remote.get("baselineId") is String or not remote.has("authorityRevision") or not remote.has("revision"): return {}
	remote.authorityRevision = int(remote.authorityRevision)
	remote.revision = int(remote.revision)
	var local: Dictionary = store.height_slot(scope)
	if local.get("authorityRevision") == remote.authorityRevision:
		for mode in ["guided", "independent"]:
			if local.get(mode + "_dirty", false):
				if remote.get(mode) is Dictionary and remote[mode].clientAttemptId != local[mode].clientAttemptId:
					return {"code":"revision_conflict"}
				remote[mode] = local[mode]
				remote[mode + "_dirty"] = true
	if not store.store_height_slot(scope, remote): return {}
	return remote

func _flush_drafts(client: Node, store: RefCounted, scope: String, device: String) -> void:
	for mode in ["guided", "independent"]:
		var slot: Dictionary = store.height_slot(scope)
		if not slot.get(mode + "_dirty", false) or client.cache_scope() != scope: continue
		var snapshot: Dictionary = slot[mode]
		if store.load_checkpoint(scope, "work_at_height", snapshot.clientAttemptId).get("stage") == "complete": continue
		var request := {"deviceId":device, "authorityRevision":slot.authorityRevision,
			"revision":slot.revision, "mode":mode, "checkpoint":snapshot}
		var reply: Dictionary = await client.api(PATH + "/draft", HTTPClient.METHOD_PUT, request)
		if client.cache_scope() != scope: return
		if reply.status != 200 or not reply.data is Dictionary or not reply.data.has("revision"):
			if reply.status == 409 and reply.data is Dictionary and reply.data.get("code") == "revision_conflict":
				await setup_height(client, store)
			return
		var current: Dictionary = store.height_slot(scope)
		if current.get("authorityRevision") != slot.authorityRevision or current.get("revision") != slot.revision: return
		current.revision = int(reply.data.revision)
		if current.get(mode) == snapshot: current[mode + "_dirty"] = false
		if not store.store_height_slot(scope, current): return


# JSON.parse_string decodes all numbers as floats. Preserve fractional values
# for server validation instead of silently rounding invalid evidence.
func _restore_integer(fields: Dictionary, key: String) -> void:
	var value: Variant = fields.get(key)
	if value is float and value >= -2147483648 and value <= 2147483647 and value == floor(value):
		fields[key] = int(value)
