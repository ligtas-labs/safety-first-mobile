extends SceneTree
const Case = preload("res://content/cases/hot_work/hot_work_case.gd")

func _initialize() -> void:
	_run.call_deferred()

func choose(option: OptionButton, index: int) -> void:
	option.select(index)
	option.item_selected.emit(index)

func answer(worksheet) -> void:
	choose(worksheet.get_node("%Hazard"), 1)
	choose(worksheet.get_node("%PossibleHarm"), 1)
	(worksheet.get_node("%ExposedChoices").get_child(0) as CheckBox).button_pressed = true
	worksheet.get_node("%AnalysisTab").pressed.emit()
	choose(worksheet.get_node("%ExistingControl"), 1)
	choose(worksheet.get_node("%Likelihood"), 3)
	choose(worksheet.get_node("%Severity"), 4)
	worksheet.get_node("%ControlTab").pressed.emit()
	choose(worksheet.get_node("%Measure"), 1)
	(worksheet.get_node("%ReasonChoices").get_child(0) as CheckBox).button_pressed = true

func _run() -> void:
	var tutorial = load("res://content/cases/hot_work/hirac_tutorial.tscn").instantiate()
	root.add_child(tutorial)
	await process_frame
	var hud = tutorial._camera_layer
	var sheet = tutorial._worksheet
	var panel = tutorial._assessment
	var submit: Button = hud.get_node("SubmitAssessment")
	var original_button: Button = hud.get_node("ItemSelector/OpenWorksheet")
	var camera: Button = hud.get_node("ItemSelector/Camera")
	camera.pressed.emit()
	tutorial._camera.look_at(tutorial.get_node("Workshop/SparksTarget").global_position)
	await physics_frame
	tutorial.get_node("CameraLayer/TakePhoto").pressed.emit()
	await tutorial.get_node("CameraLayer/CapturePreview").hidden
	await process_frame
	assert(tutorial._worksheet.visible)
	assert(sheet.visible and tutorial.identified_hazard_ids() == [Case.SPARK_HAZARD_ID])
	assert(sheet._photos[0] == Case.DATA.hazards[0].photos[0])
	answer(sheet)
	var initial_answers: Dictionary = tutorial._session.draft_for(Case.SPARK_HAZARD_ID)
	assert(initial_answers.likelihood_id == 3 and initial_answers.severity_id == 4)
	assert(initial_answers.control_option_id != null and initial_answers.control_reason_id != null)
	sheet.get_node("%Close").pressed.emit()
	submit.pressed.emit()
	assert(panel.mode == "confirmation")
	panel.get_node("%Confirm").pressed.emit()
	await process_frame
	assert(tutorial._attempt.stage == "reassessment")
	assert(tutorial.attempt_evidence().initial.missed == [Case.CABLE_HAZARD_ID])
	assert(tutorial.attempt_evidence().initial.identified == [Case.SPARK_HAZARD_ID])
	assert(tutorial.identified_hazard_ids().is_empty())
	panel.get_node("%Resume").pressed.emit()
	tutorial._camera.look_at(tutorial.get_node("Workshop/WalkwayBox").global_position)
	await physics_frame
	tutorial.get_node("CameraLayer/TakePhoto").pressed.emit()
	await tutorial.get_node("CameraLayer/CapturePreview").hidden
	await process_frame
	assert(tutorial._worksheet.visible)
	assert(sheet.visible and tutorial.identified_hazard_ids() == [Case.CABLE_HAZARD_ID])
	assert(sheet._photos[0] == tutorial._attempt.changed_data.hazards[0].photos[0])
	assert(tutorial._session.current_draft().likelihood_id == 0)
	answer(sheet)
	var reassessment_answers: Dictionary = tutorial._session.current_draft()
	assert(reassessment_answers.hazard_id == Case.CABLE_HAZARD_ID)
	sheet.get_node("%Close").pressed.emit()
	submit.pressed.emit()
	assert(panel.mode == "confirmation")
	panel.get_node("%Confirm").pressed.emit()
	assert(tutorial._attempt.stage == "complete")
	var evidence: Dictionary = tutorial.attempt_evidence()
	assert(not evidence.attempt_id.is_empty())
	assert(evidence.initial.fixture_version == Case.DATA.fixture_version)
	assert(evidence.reassessment.fixture_version == Case.reassessment_data().fixture_version)
	assert(evidence.initial.missed == [Case.CABLE_HAZARD_ID])
	assert(evidence.reassessment.identified == [Case.CABLE_HAZARD_ID])
	assert(evidence.reassessment.missed.is_empty())
	assert(evidence.initial.drafts[Case.SPARK_HAZARD_ID] == initial_answers)
	assert(evidence.reassessment.drafts[Case.CABLE_HAZARD_ID] == reassessment_answers)
	tutorial._result.get_node("%Close").pressed.emit()
	await physics_frame
	await process_frame
	var shutter: Button = hud.get_node("TakePhoto")
	assert(shutter.disabled and not submit.disabled)
	hud.get_node("ItemSelector/EmptyHands").pressed.emit()
	camera.pressed.emit()
	await physics_frame
	await process_frame
	assert(shutter.disabled and hud.get_node("Reticle").get_child(0).color == hud.neutral_aim_color)
	shutter.pressed.emit()
	assert(not hud.get_node("CameraMessage").text.contains("No hazard"))
	assert(tutorial.attempt_evidence() == evidence)
	hud.get_node("ItemSelector/OpenReassessment").pressed.emit()
	assert(sheet.visible and sheet.read_only and sheet._draft == reassessment_answers)
	sheet.get_node("%Close").pressed.emit()
	original_button.pressed.emit()
	assert(sheet.visible and sheet.read_only)
	assert(sheet._draft == initial_answers)
	assert(sheet._photos.size() == 2 and sheet._photos[0] == Case.DATA.hazards[0].photos[0])
	assert(not sheet.get_node("%OutdatedPhoto").visible)
	sheet.get_node("%NextPhoto").pressed.emit()
	assert(sheet.get_node("%HazardPhoto").texture == Case.DATA.hazards[0].photos[1])
	assert(sheet.get_node("%Hazard").disabled)
	assert(tutorial.attempt_evidence().initial.missed == [Case.CABLE_HAZARD_ID])
	print("Missed cable end-to-end: camera captured workbench; initial cable missed; changed box captured; cable reassessed; original answers and both photos preserved; one attempt.")
	tutorial.queue_free()
	await process_frame
	quit()
