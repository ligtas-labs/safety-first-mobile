extends RefCounted

const Queue = preload("res://systems/attempts/hirac_checkpoint_store.gd")

var db
var scope: String
var path := "user://simulation-practice-v1.sqlite"


func open(owner: String) -> bool:
	if owner.is_empty() or not ClassDB.class_exists("SQLite"):
		return false
	scope = owner
	db = ClassDB.instantiate("SQLite")
	db.path = path
	return db.open_db() and db.query("CREATE TABLE IF NOT EXISTS practice (owner TEXT, level TEXT, id TEXT, state TEXT, payload TEXT, PRIMARY KEY(owner, level, id))")


func history(level: String) -> Array:
	if not db or not db.query_with_bindings("SELECT payload FROM practice WHERE owner=? AND level=? ORDER BY rowid DESC", [scope, level]):
		return [null]
	var result := []
	for row in db.query_result:
		var value = str_to_var(row.payload)
		if not value is Dictionary or value.get("version") != 1:
			return [null]
		result.append(value)
	return result


func save(run: Dictionary) -> bool:
	# One atomic SQLite statement includes the event log, both sheets and checkpoint.
	if db == null: return false
	if run.get("state") == "complete" and run.get("level") == "work_at_height" and scope != "debug-guest-v1":
		return _finalize_practice(run)
	if run.get("backup_pending", false):
		return _save_migration(run)
	if not run.has("replaces"): return _write(run)
	var rows := history(run.level)
	if rows.is_empty() or rows.has(null) or rows[0].id != run.replaces: return false
	if not db.query("BEGIN IMMEDIATE"): return false
	var old: Dictionary = rows[0]
	old.state = "abandoned"
	var replacement := run.duplicate(true)
	replacement.erase("replaces")
	if _write(old) and _write(replacement) and db.query("COMMIT"):
		run.erase("replaces")
		return true
	db.query("ROLLBACK")
	return false


## Preserve the exact version-one payload and commit its upgrade atomically.
func _save_migration(run: Dictionary) -> bool:
	if not db.query("BEGIN IMMEDIATE"):
		return false
	var upgraded := run.duplicate(true)
	upgraded.erase("backup_pending")
	var create := "CREATE TABLE IF NOT EXISTS practice_backup (owner TEXT, level TEXT, id TEXT, payload TEXT, PRIMARY KEY(owner, level, id))"
	var copy := "INSERT OR IGNORE INTO practice_backup SELECT owner, level, id, payload FROM practice WHERE owner=? AND level=? AND id=?"
	if db.query(create) and db.query_with_bindings(copy, [scope, run.level, run.id]) and _write(upgraded) and db.query("COMMIT"):
		run.erase("backup_pending")
		return true
	db.query("ROLLBACK")
	return false


func purge_mismatched_revision(level: String, expected_revision: String) -> int:
	if not db or expected_revision.is_empty():
		return 0
	if not db.query_with_bindings("SELECT id, payload FROM practice WHERE owner=? AND level=? AND state != 'complete'", [scope, level]):
		return 0
	var stale_ids: Array[String] = []
	for row in db.query_result:
		var value = str_to_var(row.payload)
		if not (value is Dictionary) or str(value.get("revision", "")) != expected_revision:
			stale_ids.append(str(row.id))
	for stale_id in stale_ids:
		db.query_with_bindings("DELETE FROM practice WHERE owner=? AND level=? AND id=?", [scope, level, stale_id])
	return stale_ids.size()


func _write(run: Dictionary) -> bool:
	return db.query_with_bindings(
		"INSERT INTO practice VALUES(?,?,?,?,?) ON CONFLICT(owner,level,id) DO UPDATE SET state=excluded.state,payload=excluded.payload WHERE practice.state != 'complete'",
		[scope, run.level, run.id, run.state, var_to_str(run)]) and db.query("SELECT changes() AS affected") and db.query_result[0].affected == 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and db:
		db.close_db()

## Only new field assignments carry a private upload. Earlier saves stay local.
static func _field_body(run: Dictionary) -> Dictionary:
	var variants := {}
	for group in run.selection:
		variants[str(group)] = str(run.selection[group].id)
	var decisions := {}
	for event in run.events:
		if event.has("decision"):
			decisions[event.stage] = "proceed" if event.decision == "Proceed" else "defer"
	var sheets := {}
	for stage in ["initial", "reassessment"]:
		var sheet: Dictionary = run[stage]
		sheets[stage] = {"identified":sheet.identified, "order":sheet.order, "drafts":sheet.drafts}
		# Preserve the first answer even if a learner subsequently corrects it.
		var checks := {}
		for event in run.events:
			if event.get("stage") == stage and event.has("detail") and not checks.has(event.detail):
				checks[event.detail] = event.answer
		if checks.size() == 3:
			sheets[stage].records = checks
	return {
		"clientAttemptId":run.id, "caseVersionId":run.field_version,
		"reassessmentVersionId":"wah_change_1", "rubricVersionId":"wah_field_1",
		"startedAt":run.started + "Z", "completedAt":run.completed + "Z",
		"mode":"practice", "variants":variants, "eventId":run.event_id,
		"decisions":decisions, "worksheets":sheets
	}

func _finalize_practice(run: Dictionary) -> bool:
	if not Queue.ensure_queue(db) or not db.query("BEGIN IMMEDIATE"): return false
	var checkpoint := {
		"attempt_id": run.id, "format": 4, "stage": "complete", "revision": run.revision,
		"source_hash": var_to_str(run).sha256_text(),
		"assessment": run.get("practice_rubric", {}).get("score", {}),
		"completed_unix": Time.get_unix_time_from_datetime_string(run.completed)
	}
	if run.get("field_version") == "wah_site_1":
		checkpoint.format = 5
		checkpoint.upload = _field_body(run)
	var bytes := var_to_bytes(checkpoint)
	var key := [scope, run.level, run.id]
	var reason := "" if checkpoint.format == 5 else "hirac_version_unavailable"
	if (_write(run) and db.query_with_bindings(
		"INSERT INTO hirac_checkpoints(owner_scope,level_id,attempt_id,completed,checkpoint) VALUES (?,?,?,1,?)", key + [bytes])
		and db.query_with_bindings(
			"INSERT INTO attempt_outbox(owner_scope,level_id,attempt_id,evidence_hash,error_code) VALUES (?,?,?,?,?)", key + [Queue.digest(bytes), reason])
		and db.query_with_bindings(
			"INSERT INTO hirac_sync(owner_scope,level_id,attempt_id,status,receipt) VALUES (?,?,?,'pending',?)", key + [var_to_bytes({"code": reason})])
		and db.query("COMMIT")):
		return true
	db.query("ROLLBACK")
	return false
