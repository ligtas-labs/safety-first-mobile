extends RefCounted

var path := "user://student-account-cache.sqlite"
const CREATE_CACHE := """CREATE TABLE IF NOT EXISTS account_snapshots (
	scope TEXT NOT NULL,
	resource TEXT NOT NULL,
	body TEXT NOT NULL,
	PRIMARY KEY (scope, resource)
)"""

func read(scope: String, resource: String) -> Variant:
	var database = open_database(scope)
	if database == null: return null
	var rows: Array = []
	if database.query_with_bindings(
		"SELECT body FROM account_snapshots WHERE scope = ? AND resource = ?", [scope, resource]
	):
		rows = database.query_result
	database.close_db()
	return null if rows.is_empty() else JSON.parse_string(rows[0].body)

func write(scope: String, resource: String, payload: Variant) -> void:
	var database = open_database(scope)
	if database == null: return
	database.query_with_bindings(
		"""INSERT INTO account_snapshots (scope, resource, body) VALUES (?, ?, ?)
		   ON CONFLICT(scope, resource) DO UPDATE SET body = excluded.body""",
		[scope, resource, JSON.stringify(payload)]
	)
	database.close_db()

func clear(scope: String, classes_only := false) -> void:
	if not FileAccess.file_exists(path): return
	var database = open_database(scope)
	if database == null: return
	var query := "DELETE FROM account_snapshots WHERE scope = ?"
	if classes_only:
		query += " AND resource IN ('classes', 'classes?archived=true')"
	database.query_with_bindings(query, [scope])
	database.close_db()

func open_database(scope: String) -> Object:
	if scope.is_empty() or not ClassDB.class_exists("SQLite"): return null
	var database = ClassDB.instantiate("SQLite")
	database.path = path
	database.verbosity_level = 0
	if not database.open_db(): return null
	if database.query("PRAGMA secure_delete = ON") and database.query(CREATE_CACHE): return database
	database.close_db()
	return null
