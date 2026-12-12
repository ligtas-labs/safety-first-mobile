extends RefCounted
## Local practice only. LIG-85 can consume completed evidence separately.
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
	return db != null and db.query_with_bindings(
		"INSERT INTO practice VALUES(?,?,?,?,?) ON CONFLICT(owner,level,id) DO UPDATE SET state=excluded.state,payload=excluded.payload",
		[scope, run.level, run.id, run.state, var_to_str(run)])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and db:
		db.close_db()
