extends RefCounted
## A versioned local draft is separate from the disposable account cache.

const Receipt = preload("res://systems/assessment/hirac_receipt.gd")
const CREATE := """CREATE TABLE IF NOT EXISTS hirac_checkpoints (
	owner_scope TEXT NOT NULL,
	level_id TEXT NOT NULL,
	attempt_id TEXT NOT NULL,
	completed INTEGER NOT NULL,
	checkpoint BLOB NOT NULL,
	PRIMARY KEY (owner_scope, level_id, attempt_id)
)"""
const CREATE_SYNC := """CREATE TABLE IF NOT EXISTS hirac_sync (
	owner_scope TEXT NOT NULL, level_id TEXT NOT NULL, attempt_id TEXT NOT NULL,
	status TEXT NOT NULL, receipt BLOB NOT NULL,
	PRIMARY KEY (owner_scope, level_id, attempt_id)
)"""
const CREATE_INSTALLATION := """CREATE TABLE IF NOT EXISTS hirac_installation (
	id INTEGER PRIMARY KEY CHECK (id = 1), device_id TEXT NOT NULL
)"""

const CREATE_OUTBOX := """CREATE TABLE IF NOT EXISTS attempt_outbox (
    owner_scope TEXT NOT NULL, level_id TEXT NOT NULL, attempt_id TEXT NOT NULL,
    evidence_hash TEXT NOT NULL, tries INTEGER NOT NULL DEFAULT 0,
    next_due INTEGER NOT NULL DEFAULT 0, error_code TEXT NOT NULL DEFAULT '',
    claim TEXT NOT NULL DEFAULT '', PRIMARY KEY(owner_scope, attempt_id)
)"""
# A new process can reclaim work interrupted by force-close immediately.
static var process_key := Crypto.new().generate_random_bytes(16).hex_encode()

static func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

const HOT_DB := "user://hirac-checkpoints.sqlite"
const HEIGHT_DB := "user://simulation-practice-v1.sqlite"
var path := HOT_DB

func save_checkpoint(scope: String, level_id: String, checkpoint: Dictionary) -> bool:
	var attempt_id: String = checkpoint.get("attempt_id", "")
	if attempt_id.is_empty():
		return false
	var db := _open(scope, level_id)
	if db == null:
		return false
	var bytes := var_to_bytes(checkpoint)
	if not db.query("BEGIN IMMEDIATE"):
		db.close_db()
		return false
	var saved: bool = db.query_with_bindings(
		"""INSERT INTO hirac_checkpoints (owner_scope, level_id, attempt_id, completed, checkpoint)
		VALUES (?, ?, ?, ?, ?) ON CONFLICT(owner_scope, level_id, attempt_id)
		DO UPDATE SET completed = excluded.completed, checkpoint = excluded.checkpoint
		WHERE hirac_checkpoints.completed = 0""",
		[scope, level_id, attempt_id, int(checkpoint.get("stage") == "complete"), bytes]
	)
	var changed: bool = saved and _changed_row(db)
	if changed and checkpoint.get("stage") == "complete":
		changed = db.query_with_bindings(
			"INSERT INTO attempt_outbox(owner_scope,level_id,attempt_id,evidence_hash) VALUES (?,?,?,?)",
			[scope, level_id, attempt_id, digest(bytes)])
		if changed and checkpoint.get("format") == 3:
			changed = _close_height_draft(db, scope, checkpoint.upload)
	changed = changed and db.query("COMMIT")
	if not changed:
		db.query("ROLLBACK")
	db.close_db()
	return changed

func load_checkpoint(scope: String, level_id: String, attempt_id: String) -> Dictionary:
	var db := _open(scope, level_id)
	if db == null:
		return {}
	var snapshot: Dictionary = {}
	if db.query_with_bindings(
		"SELECT checkpoint FROM hirac_checkpoints WHERE owner_scope = ? AND level_id = ? AND attempt_id = ?",
		[scope, level_id, attempt_id]
	) and not db.query_result.is_empty():
		var decoded: Variant = bytes_to_var(db.query_result[0].checkpoint)
		if decoded is Dictionary:
			snapshot = decoded
	db.close_db()
	return snapshot

func discard_checkpoint(scope: String, level_id: String, attempt_id: String) -> bool:
	var db := _open(scope, level_id)
	if db == null:
		return false
	var removed: bool = db.query_with_bindings(
		"DELETE FROM hirac_checkpoints WHERE owner_scope = ? AND level_id = ? AND attempt_id = ? AND completed = 0",
		[scope, level_id, attempt_id]
	)
	var changed: bool = removed and _changed_row(db)
	db.close_db()
	return changed


func list_checkpoints(scope: String, level_id: String) -> Array:
	var db := _open(scope, level_id)
	if db == null:
		return []
	var entries: Array = []
	if db.query_with_bindings(
		"""SELECT c.attempt_id, c.checkpoint, q.evidence_hash, q.tries, q.next_due, q.error_code, s.status, s.receipt FROM hirac_checkpoints AS c
		LEFT JOIN attempt_outbox AS q USING (owner_scope, level_id, attempt_id)
		LEFT JOIN hirac_sync AS s USING (owner_scope, level_id, attempt_id)
		WHERE c.owner_scope = ? AND c.level_id = ? ORDER BY c.rowid""",
		[scope, level_id]
	):
		var rows: Array = db.query_result
		for row: Dictionary in rows:
			var checkpoint: Variant = bytes_to_var(row.checkpoint)
			if checkpoint is Dictionary:
				var receipt: Variant = {} if row.receipt == null else bytes_to_var(row.receipt)
				if row.status == "confirmed" and not Receipt.matches(receipt, checkpoint, true):
					# Only reopen this exact invalid receipt. A concurrent repair must win.
					db.query_with_bindings(
						"""UPDATE hirac_sync SET status = 'pending', receipt = ?
						WHERE owner_scope = ? AND level_id = ? AND attempt_id = ?
						AND status = 'confirmed' AND receipt = ?""",
						[var_to_bytes({}), scope, level_id, row.attempt_id, row.receipt]
					)
					row.status = "pending"
					receipt = {}
				var queued: bool = row.evidence_hash != null and row.evidence_hash == digest(row.checkpoint)
				if queued and checkpoint.get("format") in [4, 5]:
					queued = db.query_with_bindings("SELECT payload FROM practice WHERE owner=? AND level=? AND id=? AND state='complete'", [scope, level_id, row.attempt_id]) and not db.query_result.is_empty() and db.query_result[0].payload.sha256_text() == checkpoint.source_hash
				if row.evidence_hash != null and not queued:
					row.status = "attention"
					receipt = {"code": "local_evidence_mismatch"}
				entries.append({
					"queued": queued,
					"tries": int(row.tries) if queued else 0,
					"next_due": int(row.next_due) if queued else 0,
					"error_code": row.error_code if queued else "",
					"checkpoint": checkpoint,
					"status": row.status if row.status != null else "pending",
					"receipt": receipt if receipt is Dictionary else {},
				})
	db.close_db()
	return entries


func record_sync(scope: String, level_id: String, attempt_id: String, status: String, receipt: Dictionary) -> bool:
	if status == "confirmed" and not Receipt.matches(receipt, load_checkpoint(scope, level_id, attempt_id)):
		return false
	var db := _open(scope, level_id)
	if db == null:
		return false
	if not db.query("BEGIN IMMEDIATE"):
		db.close_db()
		return false
	var ok: bool = db.query_with_bindings(
		"""INSERT INTO hirac_sync (owner_scope, level_id, attempt_id, status, receipt)
		SELECT owner_scope, level_id, attempt_id, ?, ? FROM hirac_checkpoints
		WHERE owner_scope = ? AND level_id = ? AND attempt_id = ? AND completed = 1
		ON CONFLICT(owner_scope, level_id, attempt_id)
		DO UPDATE SET status = excluded.status, receipt = excluded.receipt
		WHERE hirac_sync.status != 'confirmed'""",
		[status, var_to_bytes(receipt), scope, level_id, attempt_id]
	)
	var changed: bool = ok and _changed_row(db)
	if changed and status == "confirmed":
		changed = db.query_with_bindings("DELETE FROM attempt_outbox WHERE owner_scope=? AND level_id=? AND attempt_id=?", [scope, level_id, attempt_id])
	changed = changed and db.query("COMMIT")
	if not changed:
		db.query("ROLLBACK")
	db.close_db()
	return changed


func device_id(scope: String, level_id: String, candidate: String) -> String:
	var db := _open(scope, level_id)
	if db == null:
		return ""
	var id := ""
	if (db.query_with_bindings("INSERT OR IGNORE INTO hirac_installation VALUES (1, ?)", [candidate])
		and db.query("SELECT device_id FROM hirac_installation WHERE id = 1")):
		id = db.query_result[0].device_id
	db.close_db()
	return id

func _changed_row(db: Object) -> bool:
	return db.query("SELECT changes() AS affected") and int(db.query_result[0].affected) == 1

func _open(scope: String, level_id: String) -> Object:
	if scope.is_empty() or level_id.is_empty() or not ClassDB.class_exists("SQLite"):
		return null
	var db: Object = ClassDB.instantiate("SQLite")
	db.path = HEIGHT_DB if level_id == "work_at_height" and path == HOT_DB else path
	db.verbosity_level = 0
	if not db.open_db():
		return null
	if ensure_queue(db):
		return db
	db.close_db()
	return null

static func ensure_queue(db: Object) -> bool:
	return db.query(CREATE) and db.query(CREATE_SYNC) and db.query(CREATE_INSTALLATION) and db.query(CREATE_OUTBOX) and db.query(
		"CREATE TABLE IF NOT EXISTS height_slots (owner TEXT PRIMARY KEY, payload BLOB NOT NULL)")

func claim(scope: String, level: String, id: String, manual: bool) -> bool:
	var db := _open(scope, level)
	if db == null: return false
	var now := int(Time.get_unix_time_from_system())
	var ok: bool = db.query_with_bindings(
		"""UPDATE attempt_outbox SET claim=? WHERE owner_scope=? AND level_id=? AND attempt_id=?
		AND claim<>? AND (next_due<=? OR (? AND error_code NOT IN ('rate_limited','retry_after')))""",
		[process_key, scope, level, id, process_key, now, int(manual)]) and _changed_row(db)
	db.close_db()
	return ok

func release(scope: String, level: String, id: String, code := "", delay := 0) -> void:
	var db := _open(scope, level)
	if db == null: return
	db.query_with_bindings(
		"""UPDATE attempt_outbox SET claim='', tries=tries+?, next_due=?, error_code=?
		WHERE owner_scope=? AND level_id=? AND attempt_id=? AND claim=?""",
		[int(delay > 0), int(Time.get_unix_time_from_system()) + delay, code, scope, level, id, process_key])
	db.close_db()

func finalize_height(scope: String, upload: Dictionary) -> bool:
	if scope.is_empty() or scope == "debug-guest-v1" or upload.get("schemaVersion") != 2:
		return false
	if upload.get("moduleCode") != "work_at_height" or upload.get("mode") not in ["guided", "independent"]:
		return false
	if not upload.get("worksheets") is Dictionary or not upload.get("decisions") is Dictionary:
		return false
	if upload.mode == "independent" and not upload.get("localAssessment") is Dictionary:
		return false
	var grade := preload("res://systems/assessment/height_assessment.gd").grade(upload)
	if grade.is_empty() or (upload.mode == "guided" and grade.unmet_conditions.essential):
		return false
	var saved := {
		"attempt_id": upload.clientAttemptId, "stage": "complete", "format": 3,
		"started_unix": Time.get_unix_time_from_datetime_string(upload.startedAt),
		"completed_unix": Time.get_unix_time_from_datetime_string(upload.completedAt),
		"assessment": grade if upload.mode == "independent" else {},
		"upload": upload.duplicate(true)
	}
	return save_checkpoint(scope, "work_at_height", saved)

func height_slot(scope: String) -> Dictionary:
	var db := _open(scope, "work_at_height")
	if db == null: return {}
	var result := {}
	if db.query_with_bindings("SELECT payload FROM height_slots WHERE owner=?", [scope]) and not db.query_result.is_empty():
		var data: Variant = bytes_to_var(db.query_result[0].payload)
		if data is Dictionary: result = data
	db.close_db()
	return result

func store_height_slot(scope: String, slot: Dictionary) -> bool:
	if scope == "debug-guest-v1": return false
	var db := _open(scope, "work_at_height")
	if db == null: return false
	var ok: bool = db.query_with_bindings("INSERT OR REPLACE INTO height_slots VALUES (?,?)", [scope, var_to_bytes(slot)])
	db.close_db()
	return ok

func save_height_draft(scope: String, mode: String, checkpoint: Dictionary) -> bool:
	var slot := height_slot(scope)
	if slot.is_empty() or mode not in ["guided", "independent"] or checkpoint.get("stage") not in ["initial", "reassessment"]:
		return false
	var id: String = checkpoint.get("clientAttemptId", "")
	if id.is_empty() or (mode == "independent" and not slot.get("lastIndependentId") and id != slot.baselineId):
		return false
	if mode == "guided" and id == slot.baselineId: return false
	if slot.get(mode) is Dictionary and slot[mode].clientAttemptId != id: return false
	if load_checkpoint(scope, "work_at_height", id).get("stage") == "complete": return false
	slot[mode] = checkpoint.duplicate(true)
	slot[mode + "_dirty"] = true
	return store_height_slot(scope, slot)

func _close_height_draft(db: Object, scope: String, upload: Dictionary) -> bool:
	if not db.query_with_bindings("SELECT payload FROM height_slots WHERE owner=?", [scope]): return false
	if db.query_result.is_empty(): return true
	var slot: Dictionary = bytes_to_var(db.query_result[0].payload)
	var mode: String = upload.mode
	if upload.authorityRevision != slot.authorityRevision: return false
	if slot.get(mode) is Dictionary and slot[mode].clientAttemptId != upload.clientAttemptId: return false
	if mode == "independent":
		if not slot.get("lastIndependentId") and slot.baselineId != upload.clientAttemptId: return false
		if slot.get("lastIndependentId") != upload.get("previousAttemptId"): return false
		slot.lastIndependentId = upload.clientAttemptId
	else:
		if slot.baselineId == upload.clientAttemptId: return false
		slot.prerequisiteId = upload.clientAttemptId
	slot[mode] = null
	slot[mode + "_dirty"] = false
	return db.query_with_bindings("UPDATE height_slots SET payload=? WHERE owner=?", [var_to_bytes(slot), scope])
