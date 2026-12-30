extends GdUnitTestSuite

const Controls = preload("res://systems/hazards/site_controls.gd")
const Flow = preload("res://systems/hazards/changing_hazards.gd")
const Generator = preload("res://systems/hazards/hazard_generator.gd")
const Level = preload("res://content/cases/work_at_height/work_at_height.tres")


func test_rotation_skips_retries() -> void:
	var history := []
	for kind in ["equipment", "delivery", "rain", "equipment", "rain", "activity", "equipment", "rain", "equipment", "fire"]:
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
		game._on_photo_captured(&"equipment", Image.create(16, 16, false, Image.FORMAT_RGB8))
		var draft = game._session.identify_hazard(&"equipment")
		for key in ["hazard", "possible_harm", "existing_control", "control"]:
			draft[key + "_option_id"] = "choice_0"
		draft.control_reason_id = "choice_0"
		draft.exposed_group_ids = ["choice_0"]
		draft.likelihood_id = 2
		draft.severity_id = 3
		game._session.update_draft(draft)
		game._player.global_position = game.get_node("Site/Office/OfficeWindow").global_position + Vector3.BACK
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
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.run.photos["initial/equipment"]))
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
	game._on_photo_captured(&"equipment", Image.create(16, 16, false, Image.FORMAT_RGB8))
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
	game._player.global_position = game.get_node("Site/Office/OfficeWindow").global_position + Vector3.BACK
	game._decide(0)
	assert_str(game.mode).is_equal("error")
	assert_str(game.run.state).is_equal("initial")
	game._decide(0)
	assert_int(repo.saves).is_equal(saves_before)
	game._action(0)
	assert_str(game.run.state).is_equal("reassessment")
	assert_int(repo.saves).is_equal(saves_before + 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.run.photos["initial/equipment"]))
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


func test_retired_decks_restore_without_losing_attempt() -> void:
	for saved in [Vector3(11, 13.8, -6.45), Vector3(1, 4.21, -4.4), Vector3(0, 7.4, -14)]:
		var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
		game.run = Generator.start(Level, [])
		game.run.entered = true
		game.run.position = saved
		var original_id: String = game.run.id
		var original_selection: Dictionary = game.run.selection.duplicate(true)
		add_child(game)
		var expected: Vector3 = game.get_node("Site/Ladder/Bottom").global_position if saved.z > -9 else saved
		assert_vector(game._player.position).is_equal(expected)
		assert_str(game.run.id).is_equal(original_id)
		assert_dict(game.run.selection).is_equal(original_selection)
		remove_child(game)


func test_equipment_matches_variant_and_preserves_baseline() -> void:
	var dust := Generator.equipment_for(Level, {"exposure": {"id": "exposure1"}})
	var noise := Generator.equipment_for(Level, {"exposure": {"id": "exposure2"}})
	assert_bool(dust.has("Mask") and not dust.has("Earplugs")).is_true()
	assert_bool(noise.has("Earplugs") and not noise.has("Mask")).is_true()
	for item in Level.required_ppe:
		assert_bool(item in dust and item in noise).is_true()


func test_spawn_points_only_allow_listed_variants() -> void:
	var slots := Generator._marker_slots(Level)
	assert_int(slots.size()).is_greater(0)
	var chosen := Generator.select_hazards(Level, 0, 31, slots.size() + 3)
	assert_int(chosen.size()).is_equal(slots.size() + 3)
	var used := []
	for pick in chosen.values():
		if not pick.has("position"): continue
		assert_bool(slots.any(func(point): return point.at == pick.position and pick.id in point.ids)).is_true()
		assert_bool(used.has(pick.position)).is_false()
		used.append(pick.position)


func test_file_checks_distinguish_the_register_from_the_installed_plate() -> void:
	var binder = auto_free(load("res://ui/gameplay/document_folder_overlay.tscn").instantiate())
	add_child(binder)
	binder.configure_case({"field_version":"wah_site_1", "selection":{"equipment":{}}, "event_id":"equipment", "state":"reassessment"})
	binder.open_binder(Level.documents, [], true)
	assert_str(binder.field_files.log.value).is_equal("P-17")
	assert_str(binder.field_files.plate.value).is_equal("P-22")
	binder.show_evidence()
	binder.check_detail("P-17")
	assert_bool(binder.get_node("%Loupe").visible).is_true()
	assert_array(binder.viewed_ids).is_empty()
	binder.dismiss()
	assert_bool(binder.visible).is_true()
	binder.check_detail("P-19")
	assert_array(binder.viewed_ids).is_empty()
	binder.check_detail("P-17")
	assert_array(binder.viewed_ids).contains_exactly(["log"])
	binder.show_page(1)
	assert_str(binder.check_key).is_equal("P-22")
	binder.show_page(2)
	assert_str(binder.check_key).is_equal("West Gate")
	binder.dismiss()
	assert_bool(binder.visible).is_false()


func test_files_turn_independently_of_documents() -> void:
	var binder = auto_free(load("res://ui/gameplay/document_folder_overlay.tscn").instantiate())
	var window := auto_free(SubViewport.new()) as SubViewport
	window.size = Vector2i(568, 320)
	add_child(window)
	window.add_child(binder)
	binder.open_binder(Level.documents, [], true)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(binder.pages.size()).is_greater(1)
	assert_int(binder.find_children("*", "ScrollContainer", true, false).size()).is_equal(0)
	for page in binder.pages.size():
		binder._flip(0 if page == 0 else 1)
		assert_int(binder.current_index).is_equal(0)
		assert_bool(binder.get_node("%Copy").get_minimum_size().y <= binder.get_node("%TextArea").size.y).is_true()
	binder.step_page(1)
	assert_int(binder.current_index).is_equal(1)
	assert_int(binder.leaf).is_equal(0)
	window.remove_child(binder)
	remove_child(window)


func test_control_removes_worker_and_stows_each_material_once() -> void:
	var site := auto_free(Node3D.new()) as Node3D
	site.add_child(load("res://content/shared/construction/storage.tscn").instantiate())
	for id in ["access", "housekeeping", "ppe"]:
		var item = load("res://content/shared/hazards/%s/%s0.tscn" % [id, id]).instantiate()
		item.name = id
		site.add_child(item)
	var effects := {"initial/ppe": "restrict", "initial/access": "clear", "initial/housekeeping": "clear"}
	var store := site.get_node("Storage/MaterialStore")
	var count := store.get_child_count()
	for repeat in 2:
		Controls.project(site, null, {"effects": effects})
		assert_int(store.get_child_count()).is_equal(count + 2)
		assert_bool(site.get_node("ppe").visible).is_false()
		assert_bool(site.get_node("ppe/Collision").disabled).is_true()
		assert_bool(store.get_node("Returned_access").position != store.get_node("Returned_housekeeping").position).is_true()


func test_lockout_stops_noise_and_dust() -> void:
	for variant in ["exposure1", "exposure2"]:
		var site := auto_free(Node3D.new()) as Node3D
		var source = load("res://content/shared/hazards/exposure/%s.tscn" % variant).instantiate()
		source.name = "exposure"
		site.add_child(source)
		Controls.project(site, null, {"effects": {"initial/exposure": "restrict"}})
		if variant == "exposure1":
			assert_bool(source.visible).is_false()
		else:
			assert_bool(source.get_node("Motor").visible).is_false()
			assert_bool(source.get_node("SoundWaves").emitting).is_false()
