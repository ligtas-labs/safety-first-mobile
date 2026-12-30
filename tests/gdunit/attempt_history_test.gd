extends GdUnitTestSuite

const Catalog = preload("res://ui/modules/catalog.tscn")


func test_history_opens_only_the_selected_attempt_without_changing_its_save() -> void:
	var catalog = auto_free(Catalog.instantiate())
	add_child(catalog)
	catalog.history = [
		{"id": "b", "parent": "a", "state": "complete", "missed": ["wet_wiring"], "photos": {"initial/1": true},
		 "events": [{"stage": "initial", "decision": "Proceed"}, {"stage": "reassessment", "decision": "Defer for review"}]},
		{"id": "a", "state": "abandoned", "entered": true, "records": [], "events": []},
	]
	var before: Array = catalog.history.duplicate(true)
	catalog._select_module_tab(true)
	var list: VBoxContainer = catalog.get_node("Details/%HistoryList")
	var newest := list.get_child(0)
	var archived := list.get_child(1)
	assert_bool(newest.has_node("%Attempt")).is_true()
	assert_str(newest.get_node("%Attempt").text).is_equal("Attempt #2")
	assert_str(archived.get_node("%Attempt").text).is_equal("Attempt #1")
	assert_str(archived.get_node("%Status").text).is_equal("Archived")
	assert_str(archived.get_node("%Date").text).is_equal("Date unavailable")
	var toggle: Button = newest.get_node("%Toggle")
	toggle.button_pressed = true
	assert_bool(archived.visible).is_false()
	assert_str(newest.get_node("%Rubric").get_parsed_text()).contains("no saved rubric")
	assert_bool(newest.get_node("%Details").visible).is_true()
	assert_bool(archived.get_node("%Details").visible).is_false()
	assert_str(newest.get_node("%Kind").text).is_equal("Retry of attempt #1")
	assert_str(newest.get_node("%Initial").text).is_equal("Proceed")
	assert_str(newest.get_node("%Final").text).is_equal("Defer for review")
	assert_str(newest.get_node("%Next").text).contains("Access restricted pending review")
	assert_str(newest.get_node("%Next").text).contains("Exposed wet electrical outlet")
	assert_bool(newest.get_node("%Next").visible).is_true()
	assert_str(newest.get_node("%Photos").text).is_equal("0")
	catalog.close_details()
	assert_bool(archived.visible).is_true()
	assert_bool(newest.get_node("%Details").visible).is_false()
	assert_array(catalog.history).is_equal(before)


func test_saved_debrief_survives_changes_to_case_content() -> void:
	var entry = auto_free(load("res://ui/modules/history_entry.tscn").instantiate())
	add_child(entry)
	var saved := "Review remaining risks before authorizing work\nMissed: Original hazard name"
	entry.bind({"state": "complete", "debrief": saved}, 1, 0, false, 0)
	assert_str(entry.get_node("%Next").text).is_equal(saved)
	entry.bind({"state": "complete"}, 1, 0, false, 0)
	assert_str(entry.get_node("%Next").text).contains("Unavailable")


func test_local_start_handles_midnight_noon_and_invalid_saves() -> void:
	var entry = auto_free(load("res://ui/modules/history_entry.tscn").instantiate())
	add_child(entry)
	entry.show_start("2026-12-31T16:04:00", 480)
	assert_str(entry.get_node("%Date").text).is_equal("Jan 1, 2027")
	assert_str(entry.get_node("%Time").text).is_equal("12:04 AM")
	entry.show_start("2026-11-04T17:30:00", -300)
	assert_str(entry.get_node("%Time").text).is_equal("12:30 PM")
	entry.show_start("bad date", 0)
	assert_str(entry.get_node("%Date").text).is_equal("Date unavailable")
	assert_bool(entry.get_node("%Clock").visible).is_false()


class DraftStore extends RefCounted:
	var draft: Dictionary
	func history(_level: String) -> Array:
		return [draft.duplicate(true)]


func test_catalog_resumes_supported_draft_and_preserves_original_until_save() -> void:
	var catalog = auto_free(Catalog.instantiate())
	add_child(catalog)
	var store := DraftStore.new()
	catalog.store = store
	store.draft = catalog.Generator.start(catalog.Level, [])
	store.draft.revision = "practice_v2"
	store.draft.erase("flow_version")
	store.draft.erase("event_id")
	catalog._refresh()
	assert_bool(catalog.current.is_empty()).is_false()
	catalog._select_module_tab(true)
	var entry = catalog.get_node("Details/%HistoryList").get_child(0)
	assert_str(entry.get_node("%Status").text).is_equal("In progress")
	if not catalog.current.is_empty():
		var game = auto_free(load(catalog.MAP).instantiate())
		game.run = catalog.current
		add_child(game)
		assert_str(game.run.revision).is_equal("practice_v4")
		assert_str(game.run.id).is_equal(store.draft.id)
		assert_bool(game.run.get("backup_pending", false)).is_true()
		assert_str(store.draft.revision).is_equal("practice_v2")
	store.draft.revision = "practice_v99"
	catalog._refresh()
	assert_bool(catalog.current.is_empty()).is_true()


func test_v3_scaffold_draft_relocates_worker_without_changing_saved_evidence() -> void:
	var catalog = auto_free(Catalog.instantiate())
	add_child(catalog)
	var saved = catalog.Generator.start(catalog.Level, [])
	saved.revision = "practice_v3"
	saved.entered = true
	saved.switchback_layout = true
	saved.position = Vector3(0, 4.65, -9.4)
	var old_location := Vector3(0.95, 3.65, -9.35)
	saved.selection.lanyard = {"id": "lanyard", "position": old_location}
	var game = auto_free(load(catalog.MAP).instantiate())
	game.run = saved.duplicate(true)
	add_child(game)
	assert_str(game.run.revision).is_equal("practice_v4")
	assert_str(game.run.id).is_equal(saved.id)
	assert_bool(game.run.backup_pending).is_true()
	assert_vector(game.get_node("Site/lanyard").position).is_equal(game.get_node("Site/HazardSpawns/LanyardSpot").position)
	assert_vector(game._player.position).is_equal(game.get_node("Site/Ladder/Bottom").global_position)
	assert_vector(saved.selection.lanyard.position).is_equal(old_location)
