extends GdUnitTestSuite

const Controls = preload("res://systems/hazards/site_controls.gd")
const Flow = preload("res://systems/hazards/changing_hazards.gd")
const Generator = preload("res://systems/hazards/hazard_generator.gd")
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


func test_unknown_records_do_not_complete_the_binder() -> void:
	var run := {"required_records": ["permit", "log"], "records": ["log", "unknown", "log"]}
	assert_int(SiteRecords.remaining(run)).is_equal(1)
	assert_bool(SiteRecords.review(run, "unknown")).is_false()


func test_emergency_sheet_is_separate_from_initial_evidence() -> void:
	var run := Generator.start(Level, [])
	run.event_id = "rain"
	var next := Flow.decide(run, "Proceed", {})
	var before := Generator.worksheet(Level, next, false, [])
	var after := Generator.worksheet(Level, next, true, [])
	assert_int(before.hazards.size()).is_equal(run.selection.size())
	assert_int(after.hazards.size()).is_equal(2)
	assert_str(str(after.hazards[1].hazard_id)).is_equal("wet_wiring")


func test_emergencies_dispatch_only_after_committed_change() -> void:
	for kind in ["fire", "earthquake", "rain"]:
		var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
		game.run = Generator.start(Level, [])
		game.run.entered = true
		game.run.event_id = kind
		game.run.records = game.run.required_records.duplicate()
		add_child(game)
		game._action(0)
		var draft = game._session.identify_hazard(&"equipment")
		for key in ["hazard", "possible_harm", "existing_control", "control"]:
			draft[key + "_option_id"] = "choice_0"
		draft.control_reason_id = "choice_0"
		draft.exposed_group_ids = ["choice_0"]
		draft.likelihood_id = 2
		draft.severity_id = 3
		game._session.update_draft(draft)
		game._decide(1)
		assert_str(game.run.state).is_equal("reassessment")
		assert_str(game.run.effects["initial/equipment"]).is_equal("restrict")
		assert_str(game.events_manager.active_event).is_empty()
		game._action(0)
		if kind == "rain":
			assert_str(game.run.weather).is_equal("rainy")
		else:
			assert_str(game.events_manager.active_event).is_equal(kind)
		assert_int(game._attempt.current_data().hazards.size()).is_equal(Flow.INCIDENTS[kind].size())
		remove_child(game)


func test_resume_fire_after_extinguishing_preserves_evacuation() -> void:
	var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
	var run := Generator.start(Level, [])
	run.entered = true
	run.event_id = "fire"
	game.run = Flow.decide(run, "Proceed", {})
	game.run.urgent_event_triggered = true
	game.run.response_stage = "evacuate"
	add_child(game)
	game._action(0)
	assert_str(game.events_manager.event_stage).is_equal("evacuate")
	assert_bool(game.events_manager.has_extinguisher).is_false()
	assert_bool(game.cinematic_manager.is_playing).is_false()
	remove_child(game)


func test_deferred_world_projection_is_idempotent() -> void:
	var site := auto_free(Node3D.new()) as Node3D
	var target = load("res://content/shared/hazards/elevated/edge_bay.tscn").instantiate()
	site.add_child(target)
	var run := {"effects": {"initial/edge_bay": "restrict"}}
	Controls.project(site, null, run)
	Controls.project(site, null, run)
	assert_int(site.get_child_count()).is_equal(2)
	assert_bool(target.get_node("Fixed").visible).is_false()
	run.effects["initial/edge_bay"] = "secure"
	Controls.project(site, null, run)
	assert_bool(target.get_node("Fixed").visible).is_true()


func test_clear_control_disables_hazard_collision() -> void:
	var site := auto_free(Node3D.new()) as Node3D
	var target = load("res://content/shared/hazards/housekeeping/housekeeping0.tscn").instantiate()
	target.name = "housekeeping"
	site.add_child(target)
	Controls.project(site, null, {"effects": {"initial/housekeeping": "clear"}})
	assert_bool(target.visible).is_false()
	for shape in target.find_children("*", "CollisionShape3D", true, false):
		assert_bool((shape as CollisionShape3D).disabled).is_true()


func test_legacy_interrupted_emergencies_restore_without_cinematic() -> void:
	for pair in [["event_fire", "fire", "grab_extinguisher"], ["quake_debris", "earthquake", "evacuate"]]:
		var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
		var legacy := Generator.start(Level, [])
		legacy.erase("flow_version")
		legacy.erase("event_id")
		legacy.entered = true
		legacy.dynamic_hazards = [pair[0]]
		legacy.urgent_event_triggered = true
		legacy.urgent_event_done = false
		game.run = legacy
		add_child(game)
		assert_str(game.events_manager.active_event).is_equal(pair[1])
		assert_str(game.events_manager.event_stage).is_equal(pair[2])
		assert_bool(game.cinematic_manager.is_playing).is_false()
		remove_child(game)


func test_legacy_completed_save_restores_completed_stage() -> void:
	var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
	var legacy := Generator.start(Level, [])
	legacy.erase("flow_version")
	legacy.erase("event_id")
	legacy.entered = true
	legacy.state = "complete"
	var initial_draft := {
		"hazard_id": &"equipment",
		"hazard_option_id": "choice_0",
		"possible_harm_option_id": "choice_0",
		"existing_control_option_id": "choice_0",
		"control_option_id": "choice_0",
		"control_reason_id": "choice_0",
		"exposed_group_ids": ["choice_0"],
		"likelihood_id": 2,
		"severity_id": 3,
	}
	legacy["initial"] = {"identified": [&"equipment"], "drafts": {&"equipment": initial_draft}, "manual": false, "order": [&"equipment"]}
	var affected: String = Level.changes[legacy.variant].affected
	var re_draft := initial_draft.duplicate(true)
	re_draft["hazard_id"] = StringName(affected)
	legacy["reassessment"] = {"identified": [StringName(affected)], "drafts": {StringName(affected): re_draft}, "manual": false, "order": [StringName(affected)]}
	legacy.events = [{"stage": "initial", "decision": "Defer for review"}, {"stage": "reassessment", "decision": "Proceed"}]
	game.run = legacy
	add_child(game)
	assert_str(game._attempt.stage).is_equal("complete")
	assert_str(game.mode).is_equal("complete")
	remove_child(game)


func test_failed_save_blocks_duplicate_submit_and_recovers_on_retry() -> void:
	var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
	var repo := _FlakyRepo.new()
	repo.fail_next = false
	game.repository = repo
	game.run = Generator.start(Level, [])
	game.run.entered = true
	game.run.records = game.run.required_records.duplicate()
	add_child(game)
	game._action(0)
	var draft = game._session.identify_hazard(&"equipment")
	for key in ["hazard", "possible_harm", "existing_control", "control"]:
		draft[key + "_option_id"] = "choice_0"
	draft.control_reason_id = "choice_0"
	draft.exposed_group_ids = ["choice_0"]
	draft.likelihood_id = 2
	draft.severity_id = 3
	game._session.update_draft(draft)
	repo.fail_next = true
	var saves_before := repo.saves
	game._decide(0)
	assert_str(game.mode).is_equal("error")
	assert_str(game.run.state).is_equal("initial")
	game._decide(0)
	assert_int(repo.saves).is_equal(saves_before)
	game._action(0)
	assert_str(game.run.state).is_equal("reassessment")
	assert_int(repo.saves).is_equal(saves_before + 1)
	remove_child(game)


func test_level_cinematic_camera_loads_inspector_sequences() -> void:
	var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
	game.run = Generator.start(Level, [])
	game.run.entered = true
	add_child(game)
	assert_bool(game.cinematic_manager.has_sequence("intro")).is_true()
	assert_bool(game.cinematic_manager.has_sequence("fire")).is_true()
	assert_bool(game.cinematic_manager.has_sequence("earthquake")).is_true()
	assert_bool(game.cinematic_manager.play_tag("fire", game._camera, game.events_manager.FIRE_POS, game)).is_true()
	assert_bool(game.cinematic_manager.is_playing).is_true()
	assert_str(game.cinematic_manager.current_tag).is_equal("fire")
	game.cinematic_manager.skip()
	assert_bool(game.cinematic_manager.is_playing).is_false()
	remove_child(game)


class _FlakyRepo extends RefCounted:
	var fail_next := true
	var saves := 0
	func save(_run: Dictionary) -> bool:
		if fail_next:
			fail_next = false
			return false
		saves += 1
		return true
