extends GdUnitTestSuite

const Controls = preload("res://systems/simulation/site_controls.gd")
const Flow = preload("res://systems/simulation/changing_hazards.gd")
const Generator = preload("res://systems/simulation/hazard_generator.gd")
const Level = preload("res://content/cases/work_at_height/work_at_height.tres")


func test_rotation_skips_retries() -> void:
	var history := []
	for kind in ["equipment", "delivery", "earthquake", "fire", "rain", "equipment"]:
		var run := Generator.start(Level, history)
		assert_str(run.event_id).is_equal(kind)
		history.push_front(run)
		var retry := Generator.start(Level, history, run)
		assert_str(retry.event_id).is_equal(kind)
		assert_dict(retry.selection).is_equal(run.selection)
		history.push_front(retry)


func test_migration_preserves_existing_reassessment() -> void:
	var legacy := {"variant": 2, "state": "reassessment", "photos": {"activity": "saved"}}
	Flow.migrate(legacy)
	var once := legacy.duplicate(true)
	Flow.migrate(legacy)
	assert_dict(legacy).is_equal(once)
	assert_str(legacy.event_id).is_equal("activity")
	assert_str(legacy.photos.activity).is_equal("saved")


func test_only_first_submission_stages_event() -> void:
	var run := Generator.start(Level, [])
	run.event_id = "earthquake"
	var next := Flow.decide(run, "Proceed", {})
	assert_bool(run.has("dynamic_hazards")).is_false()
	assert_array(next.dynamic_hazards).contains_exactly(["quake_debris"])
	assert_str(Flow.decide(next, "Proceed", {}).state).is_equal("complete")


func test_no_mid_inspection_emergency() -> void:
	var manager := auto_free(EventsManager.new()) as EventsManager
	manager.configure_for_attempt("test")
	manager.tick(180.0, true)
	assert_str(manager.active_event).is_empty()


func test_effectiveness_and_deferral() -> void:
	var draft := {"control_option_id": "choice_0", "control_reason_id": "choice_0"}
	assert_str(Controls.effect(Level, "housekeeping", draft, false, false)).is_equal("clear")
	assert_str(Controls.effect(Level, "housekeeping", draft, true, false)).is_equal("restrict")
	draft.control_reason_id = "choice_1"
	assert_str(Controls.effect(Level, "housekeeping", draft, false, false)).is_empty()
	draft.control_option_id = "choice_1"
	assert_str(Controls.effect(Level, "equipment", draft, false, false)).is_empty()
	assert_str(Controls.effect(Level, "unknown", draft, false, false)).is_empty()
