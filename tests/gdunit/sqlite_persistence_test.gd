extends GdUnitTestSuite

var fixture_path: String

func before_test() -> void:
	fixture_path = "user://sqlite-fixture-%d-%d.db" % [OS.get_process_id(), Time.get_ticks_usec()]

func after_test() -> void:
	if FileAccess.file_exists(fixture_path):
		DirAccess.remove_absolute(fixture_path)

func test_bound_value_survives_closing_and_reopening_database() -> void:
	var database := SQLite.new()
	database.path = fixture_path
	assert_bool(database.open_db()).is_true()
	assert_bool(database.query("CREATE TABLE probe (id INTEGER PRIMARY KEY, name TEXT NOT NULL)")).is_true()
	assert_bool(database.query_with_bindings("INSERT INTO probe VALUES (?, ?)", [1, "Student's fixture"])).is_true()
	assert_bool(database.close_db()).is_true()

	var reopened := SQLite.new()
	reopened.path = fixture_path
	assert_bool(reopened.open_db()).is_true()
	assert_bool(reopened.query_with_bindings("SELECT name FROM probe WHERE id = ?", [1])).is_true()
	assert_array(reopened.query_result).contains_exactly([{"name": "Student's fixture"}])
	assert_bool(reopened.close_db()).is_true()


func test_account_cache_is_scoped_to_the_verified_student_and_environment() -> void:
	var client := preload("res://systems/account/account_client.gd").new()
	auto_free(client)
	client.cache.path = fixture_path
	client.config = {"api_origin": "https://school.example.test"}
	client.session = {"student_id": "student-one", "refresh_token": "fixture-token"}
	client.cache_profile({"id": "student-one", "role": "student", "status": "active", "displayName": "First"})
	client.cache_classes("classes", [{"name": "Current class"}])
	client.cache_classes("classes?archived=true", [{"name": "Past class"}])

	var reopened := preload("res://systems/account/account_client.gd").new()
	auto_free(reopened)
	reopened.cache.path = fixture_path
	reopened.config = client.config.duplicate()
	reopened.session = client.session.duplicate()
	assert_str(reopened.cached("account").displayName).is_equal("First")
	assert_array(reopened.cached("classes")).contains_exactly([{"name": "Current class"}])
	assert_array(reopened.cached("classes?archived=true")).contains_exactly([{"name": "Past class"}])
	reopened.session.student_id = "student-two"
	assert_object(reopened.cached("account")).is_null()
	reopened.session = client.session.duplicate()
	reopened.config.api_origin = "https://other.example.test"
	assert_object(reopened.cached("account")).is_null()
	reopened.config = client.config.duplicate()
	reopened.session.erase("refresh_token")
	assert_object(reopened.cached("account")).is_null()
	assert_bool(client.clear_session(false)).is_true()
	reopened.session = {"student_id": "student-one", "refresh_token": "fixture-token"}
	assert_object(reopened.cached("account")).is_null()
	assert_object(reopened.cached("classes")).is_null()
