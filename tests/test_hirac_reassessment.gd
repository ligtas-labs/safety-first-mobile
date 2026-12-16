extends SceneTree
const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
static func fill(session, data: Dictionary, id: StringName) -> void:
	var draft = session.identify_hazard(id)
	for hazard in data.hazards:
		if hazard.hazard_id != id: continue
		for field in ["hazard", "possible_harm", "existing_control", "control"]:
			draft[field + "_option_id"] = hazard[field + "_options"][0].id
		draft.exposed_group_ids = [hazard.exposed_group_options[0].id]
		draft.control_reason_id = hazard.control_options[0].reasons[0].id
	draft.likelihood_id = 3
	draft.severity_id = 4
	session.update_draft(draft)
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var attempt = Attempt.new(Case.DATA, Case.reassessment_data())
	assert(not attempt.complete().is_empty())
	attempt.active.identify_hazard(Case.SPARK_HAZARD_ID)
	assert(not attempt.complete().is_empty())
	fill(attempt.active, Case.DATA, Case.SPARK_HAZARD_ID)
	var full = attempt.active.current_draft()
	for field in ["hazard_option_id", "possible_harm_option_id", "existing_control_option_id", "control_option_id", "control_reason_id", "likelihood_id", "severity_id", "exposed_group_ids"]:
		var partial = full.duplicate(true)
		partial[field] = [] if field == "exposed_group_ids" else (0 if field in ["likelihood_id", "severity_id"] else null)
		attempt.active.update_draft(partial)
		assert(not attempt.complete().is_empty())
		assert(attempt.stage == "initial" and not attempt.initial.read_only)
		attempt.active.update_draft(full)
	assert(attempt.complete().is_empty())
	assert(attempt.initial.read_only)
	assert(attempt.active.identified_hazard_ids().is_empty())
	var original = attempt.initial.draft_for(Case.SPARK_HAZARD_ID)
	var edit = original.duplicate(true)
	edit.likelihood_id = 1
	attempt.initial.update_draft(edit)
	assert(attempt.initial.draft_for(Case.SPARK_HAZARD_ID) == original)
	assert(attempt.evidence().initial.missed == [Case.CABLE_HAZARD_ID])
	fill(attempt.active, attempt.changed_data, Case.CABLE_HAZARD_ID)
	assert(attempt.complete().is_empty())
	assert(attempt.active.read_only)
	assert(attempt.evidence().initial.drafts[Case.SPARK_HAZARD_ID] == original)
	var missed = Attempt.new(Case.DATA, Case.reassessment_data())
	fill(missed.active, Case.DATA, Case.SPARK_HAZARD_ID)
	assert(missed.complete().is_empty())
	assert(not missed.complete().is_empty())
	assert(missed.stage == "reassessment")
	assert(missed.complete(true).is_empty())
	assert(missed.stage == "complete")
	assert(missed.evidence().reassessment.identified.is_empty())
	assert(missed.evidence().reassessment.missed == [Case.CABLE_HAZARD_ID])
	var recaptured = Attempt.new(Case.DATA, Case.reassessment_data())
	var without_photo: Dictionary = Case.reassessment_data().duplicate(true)
	without_photo.hazards[0].erase("photos")
	var fallback = Attempt.new(Case.DATA, without_photo)
	assert(fallback.changed_data.hazards[0].photos == Case.DATA.hazards[1].photos)
	assert(not without_photo.hazards[0].has("photos"))
	var fallback_draft: Dictionary = fallback.active.identify_hazard(Case.CABLE_HAZARD_ID)
	var fallback_sheet = load("res://ui/shared/hirac/hirac_worksheet.tscn").instantiate()
	root.add_child(fallback_sheet)
	fallback_sheet.open(fallback.changed_data, fallback_draft, fallback.active.identified_hazard_ids())
	assert(fallback_sheet._photos[0] == Case.DATA.hazards[1].photos[0])
	fallback_sheet.queue_free()
	var explicit_photo = Attempt.new(Case.DATA, Case.reassessment_data())
	assert(explicit_photo.changed_data.hazards[0].photos == Case.reassessment_data().hazards[0].photos)
	fill(recaptured.active, Case.DATA, Case.CABLE_HAZARD_ID)
	assert(recaptured.complete().is_empty())
	assert(recaptured.active.identified_hazard_ids().is_empty())
	assert(not recaptured.complete().is_empty())
	# The changed hazard requires a fresh photo, using the same stable ID.
	recaptured.active.identify_hazard(Case.CABLE_HAZARD_ID)
	assert(recaptured.active.identified_hazard_ids() == [Case.CABLE_HAZARD_ID])
	print("Reassessment submission, omissions, fresh drafts and locking: passed")
	var tutorial = load("res://content/cases/hot_work/hirac_tutorial.tscn").instantiate()
	root.add_child(tutorial)
	await process_frame
	var opener: Button = tutorial.get_node("CameraLayer/ItemSelector/OpenWorksheet")
	opener.pressed.emit()
	assert(not tutorial._worksheet.get_node("%OutdatedPhoto").visible)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	submit(tutorial)
	tutorial._assessment.get_node("%Resume").pressed.emit()
	assert(tutorial._attempt.stage == "initial")
	fill(tutorial._session, Case.DATA, Case.CABLE_HAZARD_ID)
	fill(tutorial._session, Case.DATA, Case.SPARK_HAZARD_ID)
	tutorial._session.select_hazard(Case.CABLE_HAZARD_ID)
	submit(tutorial)
	await process_frame
	assert(tutorial.get_node("Workshop/WalkwayBox").visible)
	assert(not tutorial.get_node("Workshop/WalkwayBox/Collision").disabled)
	tutorial._assessment.get_node("%Resume").pressed.emit()
	tutorial.get_node("CameraLayer/ItemSelector/OpenReassessment").pressed.emit()
	assert(tutorial.identified_hazard_ids().is_empty())
	assert(tutorial._worksheet.get_node("%Hazards").get_child_count() == 0)
	await capture("reassessment", tutorial)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	opener.pressed.emit()
	assert(tutorial._worksheet.read_only)
	assert(tutorial._worksheet.get_node("%OutdatedPhoto").visible)
	tutorial._worksheet.get_node("%Hazards").get_child(1).pressed.emit()
	assert(not tutorial._worksheet.get_node("%OutdatedPhoto").visible)
	tutorial._worksheet.get_node("%Hazards").get_child(0).pressed.emit()
	assert(tutorial._worksheet.get_node("%OutdatedPhoto").visible)
	assert(tutorial._worksheet.get_node("%Likelihood").disabled)
	assert(tutorial._worksheet.get_node("%Hazard").disabled)
	assert(tutorial._worksheet.get_node("%ExposedChoices").get_child(0).disabled)
	tutorial._worksheet.get_node("%AnalysisTab").pressed.emit()
	await capture("initial-review", tutorial)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	tutorial.get_node("CameraLayer/ItemSelector/OpenReassessment").pressed.emit()
	assert(not tutorial._worksheet.read_only)
	assert(not tutorial._worksheet.get_node("%OutdatedPhoto").visible)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	tutorial.get_node("CameraLayer/ItemSelector/Camera").pressed.emit()
	var cable_target: Node3D = tutorial.get_node("Workshop/CableTarget")
	tutorial._camera.global_position = cable_target.global_position + Vector3(0, 1.8, 0.3)
	tutorial._camera.look_at(cable_target.global_position)
	await physics_frame
	tutorial.get_node("CameraLayer/TakePhoto").pressed.emit()
	assert(not tutorial.get_node("CameraLayer/CapturePreview").visible)
	assert(tutorial.identified_hazard_ids().is_empty())
	tutorial._camera.global_position = tutorial._player.global_position + Vector3(0, 1.5, 0)
	tutorial._camera.look_at(tutorial.get_node("Workshop/WalkwayBox").global_position)
	await physics_frame
	tutorial.get_node("CameraLayer/TakePhoto").pressed.emit()
	await tutorial.get_node("CameraLayer/CapturePreview").hidden
	await process_frame
	assert(tutorial._worksheet.visible)
	assert(tutorial._session.current_draft().likelihood_id == 0)
	assert(Case.CABLE_HAZARD_ID in tutorial.identified_hazard_ids())
	assert(tutorial._worksheet._photos[0] == tutorial._attempt.changed_data.hazards[0].photos[0])
	assert(not tutorial._worksheet.get_node("%OutdatedPhoto").visible)
	assert(tutorial.identified_hazard_ids() == [Case.CABLE_HAZARD_ID])
	assert(tutorial._worksheet.get_node("%Hazards").get_child_count() == 1)
	fill(tutorial._session, tutorial._attempt.changed_data, Case.CABLE_HAZARD_ID)
	var box_draft = tutorial._session.draft_for(Case.CABLE_HAZARD_ID)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	tutorial.get_node("CameraLayer/TakePhoto").pressed.emit()
	await tutorial.get_node("CameraLayer/CapturePreview").hidden
	await process_frame
	assert(tutorial._worksheet.visible)
	assert(tutorial.identified_hazard_ids() == [Case.CABLE_HAZARD_ID])
	assert(tutorial._worksheet.get_node("%Hazards").get_child_count() == 1)
	assert(tutorial._session.draft_for(Case.CABLE_HAZARD_ID) == box_draft)
	await capture("box-photo", tutorial)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	tutorial._camera.global_position = cable_target.global_position + Vector3(0, 1.8, 0.3)
	tutorial._camera.look_at(cable_target.global_position)
	await physics_frame
	tutorial.get_node("CameraLayer/TakePhoto").pressed.emit()
	assert(not tutorial.get_node("CameraLayer/CapturePreview").visible)
	assert(not tutorial._worksheet.visible)
	assert(tutorial._session.draft_for(Case.CABLE_HAZARD_ID) == box_draft)
	fill(tutorial._session, tutorial._attempt.changed_data, Case.CABLE_HAZARD_ID)
	submit(tutorial)
	assert(tutorial._attempt.stage == "complete")
	tutorial._assessment.get_node("%Resume").pressed.emit()
	tutorial.get_node("CameraLayer/ItemSelector/OpenReassessment").pressed.emit()
	assert(tutorial._worksheet.read_only)
	tutorial._worksheet.get_node("%Close").pressed.emit()
	opener.pressed.emit()
	assert(tutorial._worksheet._photos[0] == Case.DATA.hazards[1].photos[0])
	assert(tutorial.attempt_evidence().initial.drafts[Case.CABLE_HAZARD_ID].likelihood_id == 3)
	print("Reassessment coordinator, read-only UI and original photos: passed")
	quit()

func capture(label: String, tutorial) -> void:
	if "--screenshots" not in OS.get_cmdline_user_args(): return
	for dimensions in [Vector2i(844, 390), Vector2i(568, 320), Vector2i(400, 700)]:
		root.content_scale_size = dimensions
		root.size = dimensions
		for i in range(6): await process_frame
		root.get_texture().get_image().save_png("res://.godot/phase4-%s-%dx%d.png" % [label, dimensions.x, dimensions.y])


func submit(tutorial) -> void:
	tutorial.get_node("CameraLayer/SubmitAssessment").pressed.emit()
	var panel = tutorial.get_node("WorksheetLayer/AssessmentPanel")
	assert(panel.visible)
	if panel.mode == "confirmation":
		panel.get_node("%Confirm").pressed.emit()
