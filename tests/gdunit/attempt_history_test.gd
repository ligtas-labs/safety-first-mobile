extends GdUnitTestSuite

const Catalog = preload("res://ui/modules/catalog.tscn")


func test_history_opens_only_the_selected_attempt_without_changing_its_save() -> void:
	var catalog = auto_free(Catalog.instantiate())
	add_child(catalog)
	catalog.history = [
		{"id": "b", "parent": "a", "state": "complete", "photos": {"initial/1": true},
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
	assert_bool(newest.get_node("%Details").visible).is_true()
	assert_bool(archived.get_node("%Details").visible).is_false()
	assert_str(newest.get_node("%Kind").text).is_equal("Retry of attempt #1")
	assert_str(newest.get_node("%Initial").text).is_equal("Proceed")
	assert_str(newest.get_node("%Final").text).is_equal("Defer for review")
	toggle.button_pressed = false
	assert_bool(newest.get_node("%Details").visible).is_false()
	assert_array(catalog.history).is_equal(before)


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
