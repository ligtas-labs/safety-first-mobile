extends RefCounted
## A versioned local draft is separate from the disposable account cache.

const CREATE := """CREATE TABLE IF NOT EXISTS hirac_checkpoints (
	owner_scope TEXT NOT NULL,
	level_id TEXT NOT NULL,
	attempt_id TEXT NOT NULL,
	completed INTEGER NOT NULL,
	checkpoint BLOB NOT NULL,
	PRIMARY KEY (owner_scope, level_id, attempt_id)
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
	if db.query(CREATE):
		return db
	db.close_db()
	return null
