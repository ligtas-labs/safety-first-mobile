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

var path := "user://hirac-checkpoints.sqlite"

func save_checkpoint(scope: String, level_id: String, checkpoint: Dictionary) -> bool:
	var attempt_id: String = checkpoint.get("attempt_id", "")
	if attempt_id.is_empty():
		return false
	var db := _open(scope, level_id)
	if db == null:
		return false
	var saved: bool = db.query_with_bindings(
		"""INSERT INTO hirac_checkpoints (owner_scope, level_id, attempt_id, completed, checkpoint)
		VALUES (?, ?, ?, ?, ?) ON CONFLICT(owner_scope, level_id, attempt_id)
		DO UPDATE SET completed = excluded.completed, checkpoint = excluded.checkpoint
		WHERE hirac_checkpoints.completed = 0""",
		[scope, level_id, attempt_id, int(checkpoint.get("stage") == "complete"), var_to_bytes(checkpoint)]
	)
	var changed: bool = saved and _changed_row(db)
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
		"""SELECT c.attempt_id, c.checkpoint, s.status, s.receipt FROM hirac_checkpoints AS c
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
				entries.append({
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
	db.path = path
	db.verbosity_level = 0
	if not db.open_db():
		return null
	if db.query(CREATE) and db.query(CREATE_SYNC) and db.query(CREATE_INSTALLATION):
		return db
	db.close_db()
	return null
