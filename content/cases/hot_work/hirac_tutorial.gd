extends Node3D

signal exit_requested
signal attempt_completed

var account_launch := false

const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")
const HiracSession := preload("res://systems/assessment/hirac_session.gd")

const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")
const RiskAssessment = preload("res://systems/assessment/risk_assessment.gd")
const CheckpointStore = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const LEVEL_ID := "hot-work"
var _attempt = Attempt.new(HotWorkCase.DATA, HotWorkCase.reassessment_data(), Rubric.package())
var _session = _attempt.active
var _reviewing := false
var _displayed_attempt: RefCounted
var _worksheet_opener: Button
var _capture_in_progress := false
var _checkpoint_scope := ""
var _checkpoint_store: RefCounted
var _checkpoint_dirty := false
var _return_to_result := false
var _previous_window_size := Vector2i.ZERO
var _previous_content_scale_size := Vector2i.ZERO
var _previous_orientation := DisplayServer.SCREEN_SENSOR

@onready var _player = $Player
@onready var _camera: Camera3D = $Player/Camera3D
@onready var _capture_ray: RayCast3D = $Player/Camera3D/CaptureRay
@onready var _controls = $HUD/MobileControls
@onready var _camera_layer = $CameraLayer
@onready var _worksheet = $WorksheetLayer/HiracWorksheet
@onready var _assessment = $WorksheetLayer/AssessmentPanel
@onready var _result = $WorksheetLayer/AssessmentResult


## Call before adding the level. The launcher supplies a verified owner scope.
func configure_checkpoint(scope: String, store: RefCounted, resume_id := "") -> bool:
	if is_inside_tree() or scope.is_empty() or store == null:
		return false
	if not resume_id.is_empty():
		var saved: Dictionary = store.load_checkpoint(scope, LEVEL_ID, resume_id)
		var restored: RefCounted
		if saved.get("format") == 1:
			restored = Attempt.restore(HotWorkCase.legacy_initial_data(), HotWorkCase.reassessment_data(true), saved)
		else:
			restored = Attempt.restore(HotWorkCase.DATA, HotWorkCase.reassessment_data(), saved, Rubric.package())
		if restored == null:
			return false
		_attempt = restored
		_session = _attempt.active
	_checkpoint_scope = scope
	_checkpoint_store = store
	return true


func save_checkpoint() -> bool:
	if _checkpoint_store == null or _attempt.stage == "complete":
		return true
	_checkpoint_dirty = not _checkpoint_store.save_checkpoint(_checkpoint_scope, LEVEL_ID, _attempt.checkpoint())
	_worksheet.show_unsaved(_checkpoint_dirty)
	return not _checkpoint_dirty


func _enter_tree() -> void:
	if OS.has_feature("android"):
		_previous_orientation = DisplayServer.screen_get_orientation()
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	if get_viewport() == get_tree().root:
		_previous_content_scale_size = get_window().content_scale_size
		get_window().content_scale_size = Vector2i(844, 390)
	if not OS.has_feature("android") and get_viewport() == get_tree().root and DisplayServer.get_name() != "headless":
		_previous_window_size = get_window().size
		get_window().size = Vector2i(844, 390)


func _exit_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(_previous_orientation)
	elif _previous_window_size != Vector2i.ZERO:
		get_window().size = _previous_window_size
	if _previous_content_scale_size != Vector2i.ZERO:
		get_window().content_scale_size = _previous_content_scale_size


func _configure_standalone_demo() -> void:
	# Running this scene on its own saves under a demo scope separate from student records.
	if get_tree().current_scene == self and _checkpoint_store == null and ClassDB.class_exists("SQLite"):
		_checkpoint_scope = "demo:hot-work"
		_checkpoint_store = CheckpointStore.new()


func _ready() -> void:
	_configure_standalone_demo.call_deferred()
	_player.position = $Spawn.position
	_player.look_at(Vector3($Workshop/SparksTarget.position.x, _player.position.y, $Workshop/SparksTarget.position.z))
	_camera.look_at($Workshop/SparksTarget.global_position)
	_capture_ray.add_exception(_player)
	_controls.reserved_controls.assign(_camera_layer.reserved_controls())
	_camera_layer.camera_selected.connect(_set_camera_hands)
	_set_camera_hands(_camera_layer.camera_equipped)
	_camera_layer.capture_requested.connect(_take_photo)
	_camera_layer.worksheet_requested.connect(_open_initial_worksheet)
	_camera_layer.reassessment_requested.connect(_open_reassessment_worksheet)
	_camera_layer.submit_requested.connect(_submit_from_hud)
	_worksheet.general_requested.connect(_show_general)
	_worksheet.priority_move_requested.connect(_move_priority)
	_worksheet.rating_order_requested.connect(_use_rating_order)
	_worksheet.draft_changed.connect(_apply_worksheet_draft)
	_assessment.worksheet_requested.connect(_panel_worksheet)
	_assessment.submit_requested.connect(_request_submission)
	_assessment.confirmed.connect(_submit_stage)
	_assessment.close_requested.connect(_close_worksheet)
	_result.close_requested.connect(_close_worksheet)
	_result.worksheet_requested.connect(_review_result_worksheet)
	_result.retry_requested.connect(_retry_attempt)
	_result.get_node("%Leave").visible = account_launch
	_result.get_node("%Leave").pressed.connect(_request_leave)
	_worksheet.hazard_requested.connect(_switch_hazard)
	_worksheet.close_requested.connect(_close_worksheet)
	_worksheet.retry_save_requested.connect(save_checkpoint)
	_camera_layer.get_node("LeaveLevel").visible = account_launch
	_camera_layer.get_node("LeaveLevel").pressed.connect(_request_leave)
	$CameraLayer/PreviousResult.pressed.connect(_open_previous_result)
	$WorksheetLayer/LeaveConfirmation.confirmed.connect(func(): exit_requested.emit())
	if _attempt.stage != "initial":
		_show_changed_conditions()
	_update_assessment_action()
	if account_launch and _attempt.stage == "complete":
		_open_result.call_deferred()


func _apply_worksheet_draft(draft: Dictionary) -> void:
	if not _reviewing and _attempt.apply_worksheet_draft(_attempt.stage, draft):
		save_checkpoint()


func _physics_process(_delta: float) -> void:
	if _camera_layer.camera_equipped and not _worksheet.visible and not _assessment.visible and not _capture_in_progress:
		_camera_layer.set_hazard_in_frame(not _aimed_hazard_id().is_empty())


func _aimed_hazard_id() -> StringName:
	if _attempt.stage == "complete":
		return &""
	_capture_ray.force_raycast_update()
	var target := _capture_ray.get_collider() as Node
	# During reassessment the changed box, not the unchanged cable alone,
	# must be in the camera's center. Both refer to the same hazard ID.
	if _attempt.stage == "reassessment" and target != $Workshop/WalkwayBox:
		return &""
	var hazard_id: StringName = &""
	if target != null and target.has_meta(&"hazard_id"):
		hazard_id = target.get_meta(&"hazard_id")
	return hazard_id if _session.is_configured_hazard(hazard_id) else &""


func _take_photo() -> void:
	if _attempt.stage == "complete":
		return
	if not _camera_layer.camera_equipped or _worksheet.visible or _assessment.visible or _capture_in_progress:
		return
	var hazard_id := _aimed_hazard_id()
	if _session.identify_hazard(hazard_id).is_empty():
		_camera_layer.show_message("No hazard in the center of the view. Aim again.")
		return
	save_checkpoint()
	_capture_in_progress = true
	_player.set_input_enabled(false)
	$HUD.hide()
	var photo: Texture2D
	for hazard: Dictionary in _worksheet_data().hazards:
		if hazard.hazard_id == hazard_id:
			var photos: Array = hazard.get("photos", [])
			photo = photos[0] if not photos.is_empty() else hazard.get("photo")
			break
	await _camera_layer.play_capture(photo)
	_capture_in_progress = false
	_open_worksheet(_camera_layer.capture_button)


func _open_worksheet(opener: Button) -> void:
	if _capture_in_progress:
		return
	_assessment.hide()
	_result.hide()
	_worksheet_opener = opener
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	_worksheet.configure_stage(_attempt.stage, _reviewing)
	var outdated: Array[StringName] = []
	if _reviewing:
		for hazard: Dictionary in _attempt.changed_data.hazards:
			outdated.append(hazard.hazard_id)
	_worksheet.open(_worksheet_data(), _session.current_draft(), identified_hazard_ids(), _session.priority_state(), outdated)
	_worksheet.show_unsaved(_checkpoint_dirty)
	if _session.general_selected or _session.current_draft().is_empty():
		_show_general()


func _switch_hazard(hazard_id: StringName) -> void:
	var draft: Dictionary = _session.select_hazard(hazard_id)
	if not draft.is_empty():
		_worksheet.show_hazard(draft)
		if not _reviewing:
			save_checkpoint()


func _close_worksheet() -> void:
	_displayed_attempt = null
	_reviewing = false
	_session = _attempt.active
	_worksheet.hide()
	_assessment.hide()
	_result.hide()
	if _return_to_result:
		_return_to_result = false
		_open_result()
		return
	$HUD.show()
	_player.set_input_enabled(true)
	_camera_layer.show()
	_camera_layer.set_hazard_in_frame(not _aimed_hazard_id().is_empty())
	_camera_layer.reset_message()
	_camera_layer.restore_focus(_worksheet_opener)


func _set_camera_hands(equipped: bool) -> void:
	$Player/Camera3D/Hands.visible = not equipped


## Assessment compares these IDs with the case's expected hazards for this attempt.
func identified_hazard_ids() -> Array[StringName]:
	return _session.identified_hazard_ids()


func _show_general() -> void:
	_session.select_general()
	_worksheet.update_general(_session.priority_state())
	_worksheet.show_general()

func _move_priority(id: StringName, direction: int) -> void:
	_session.move_priority(id, direction)
	save_checkpoint()
	_worksheet.update_general(_session.priority_state())

func _use_rating_order() -> void:
	_session.use_rating_order()
	save_checkpoint()
	_worksheet.update_general(_session.priority_state())


func _worksheet_data() -> Dictionary:
	return _attempt.initial_data if _reviewing else _attempt.current_data()

func _open_initial_worksheet(opener: Button) -> void:
	if _capture_in_progress: return
	_reviewing = _attempt.stage != "initial"
	_session = _attempt.initial
	_open_worksheet(opener)

func _open_reassessment_worksheet(opener: Button) -> void:
	if _capture_in_progress or _attempt.stage == "initial": return
	_reviewing = false
	_session = _attempt.active
	_open_worksheet(opener)

func _open_assessment(opener: Button) -> void:
	if _capture_in_progress: return
	_worksheet_opener = opener
	_reviewing = false
	_session = _attempt.active
	_worksheet.hide()
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	var guidance: String = _attempt.changed_data.capture_prompt if _attempt.stage == "reassessment" and _session.identified_hazard_ids().is_empty() else ""
	if _attempt.stage == "complete":
		guidance = _assessment_summary()
	_assessment.open(_attempt.stage, guidance)

func _submit_from_hud(opener: Button) -> void:
	if _capture_in_progress: return
	if _attempt.stage == "complete":
		_worksheet_opener = opener
		_open_result()
		return
	_open_assessment(opener)
	_request_submission()

func _panel_worksheet(review_initial: bool) -> void:
	_reviewing = review_initial
	_session = _attempt.initial if _reviewing else _attempt.active
	_open_worksheet(_worksheet_opener)

func _request_submission() -> void:
	if _attempt.stage == "complete": return
	var empty_reassessment: bool = _attempt.stage == "reassessment" and _attempt.active.identified_hazard_ids().is_empty()
	var gap: Dictionary = _attempt.completion_gap(empty_reassessment)
	if gap.is_empty():
		var priority := PackedStringArray()
		for id: StringName in _session.priority_order():
			var number: int = _session.identified_hazard_ids().find(id) + 1
			priority.append("Hazard %d" % number)
		_assessment.show_confirmation(empty_reassessment, priority)
	else:
		var message: String = gap.message
		if gap.has("hazard_id"):
			var number: int = _session.identified_hazard_ids().find(gap.hazard_id) + 1
			message = "Hazard %d: %s Open the worksheet to complete it." % [number, message]
		_assessment.show_notice("Assessment incomplete", message)

func _submit_stage() -> void:
	if _assessment.mode != "confirmation" or not _assessment.visible: return
	var was_initial: bool = _attempt.stage == "initial"
	var submitted: RefCounted = _attempt
	if _checkpoint_store != null:
		submitted = _attempt.copy_for_submission()
		if submitted == null:
			_assessment.show_notice("Could not save assessment", "Your answers are still open. Try submitting again.")
			return
	var gap: Dictionary = submitted.complete(_assessment.confirming_empty_reassessment)
	if not gap.is_empty():
		_assessment.show_notice("Assessment incomplete", gap.message)
		return
	if _checkpoint_store != null and not _checkpoint_store.save_checkpoint(
		_checkpoint_scope, LEVEL_ID, submitted.checkpoint()
	):
		_checkpoint_dirty = true
		_assessment.show_notice("Could not save assessment", "Your answers are still open. Try submitting again.")
		return
	_checkpoint_dirty = false
	_attempt = submitted
	_session = _attempt.active
	_update_assessment_action()
	if was_initial:
		_show_changed_conditions()
		_assessment.show_transition(_attempt.changed_data.transition_message)
	else:
		_open_result()
		attempt_completed.emit()


func _update_assessment_action() -> void:
	_camera_layer.set_assessment_available(_attempt.stage != "complete", _attempt.stage == "complete")
	$CameraLayer/PreviousResult.visible = _checkpoint_store != null and not _attempt.retry_of_id.is_empty()


func _open_previous_result() -> void:
	var saved: Dictionary = _checkpoint_store.load_checkpoint(_checkpoint_scope, LEVEL_ID, _attempt.retry_of_id)
	var parent := Attempt.restore(HotWorkCase.DATA, HotWorkCase.reassessment_data(), saved, Rubric.package())
	if parent == null or parent.stage != "complete" or parent.attempt_id != _attempt.retry_of_id:
		_open_assessment($CameraLayer/PreviousResult)
		_assessment.show_notice("Previous result unavailable", "The original assessment could not be opened. Your retry is still available.")
		return
	_worksheet_opener = $CameraLayer/PreviousResult
	_open_result(parent)


func _open_result(previous: RefCounted = null) -> void:
	_displayed_attempt = previous if previous != null else _attempt
	_assessment.hide()
	_worksheet.hide()
	$HUD.hide()
	_camera_layer.hide()
	_player.set_input_enabled(false)
	var labels := {}
	for hazard: Dictionary in _displayed_attempt.initial_data.hazards:
		labels[String(hazard.hazard_id)] = hazard.tab_label
	var result: Dictionary = _displayed_attempt.assessment_result()
	_add_answer_labels(result)
	var confirmation: Dictionary = {}
	var state := ""
	var code := ""
	if _checkpoint_store != null and account_launch and not result.is_empty():
		state = "pending"
		for entry: Dictionary in _checkpoint_store.list_checkpoints(_checkpoint_scope, LEVEL_ID):
			if entry.checkpoint.attempt_id == _displayed_attempt.attempt_id:
				state = entry.status
				if state == "confirmed":
					confirmation = entry.receipt.assessment.duplicate(true)
				code = entry.receipt.get("code", "")
				break
	if not confirmation.is_empty():
		_add_answer_labels(confirmation)
	_result.open(result, confirmation, labels, previous != null)
	if state == "attention":
		_result.get_node("%Status").text = "Provisional · Needs attention\n" + _upload_guidance(code)
	elif state == "pending" and code == "sign_in_required":
		_result.get_node("%Status").text = "Provisional · Pending upload\nSign in again with this account to resume."
	elif state == "pending":
		_result.get_node("%Status").text = "Provisional · Pending upload"


func _upload_guidance(code: String) -> String:
	match code:
		"attempt_payload_conflict":
			return "A different submission already uses this attempt ID. Keep the saved result and contact support."
		"retry_parent_unavailable":
			return "The original attempt is unavailable. Ask your instructor to check its sync status."
		"incomplete_answer", "missing_stage":
			return "The saved worksheet is incomplete. Review both worksheets and start a new attempt."
		_:
			return "The server rejected this upload (%s). Keep this result and report the code to support." % code


func _add_answer_labels(result: Dictionary) -> void:
	var criteria := {}
	for criterion in Rubric.criteria():
		criteria[criterion.id] = criterion
	for item: Dictionary in result.get("items", []):
		if not item.has("field") or not item.has("hazard"):
			continue
		var field: Dictionary = _displayed_attempt.worksheet_field(item.stage, StringName(item.hazard), item.field)
		if field.is_empty():
			continue
		var choices: Array = field.get("value", []) if field.get("value") is Array else [field.get("value")]
		var names := PackedStringArray()
		var best := PackedStringArray()
		var criterion: Dictionary = criteria.get(item.get("id", ""), {})
		var scores: Dictionary = criterion.get("scores", {})
		for option: Dictionary in field.get("options", []):
			if option.id in choices:
				names.append(option.label)
			var id := str(option.id)
			if item.has("best_option_ids"):
				if id in item.best_option_ids:
					best.append(option.label)
			elif scores.get(id, 0) == item.possible or id in criterion.get("sets", [[]])[0]:
				best.append(option.label)
		item["answer_label"] = ", ".join(names)
		if item.earned != null and item.earned < item.possible and not best.is_empty():
			item["best_label"] = ", ".join(best) if field.value is Array else " or ".join(best)
		if item.field == "severity_id":
			var likelihood: Dictionary = _displayed_attempt.worksheet_field(item.stage, StringName(item.hazard), "likelihood_id")
			if likelihood.is_empty():
				continue
			var data: Dictionary = _displayed_attempt.initial_data if item.stage == "initial" else _displayed_attempt.changed_data
			var risk := RiskAssessment.evaluate(likelihood.value, field.value, data.risk_matrix)
			if not risk.is_empty():
				item["risk_label"] = "%d × %d = %d · %s risk" % [likelihood.value, field.value, risk.score, risk.label]


func refresh_confirmation(attempt_id: String, _assessment_data: Dictionary) -> void:
	if is_node_ready() and _result.visible and attempt_id == _displayed_attempt.attempt_id:
		_open_result(null if _displayed_attempt == _attempt else _displayed_attempt)


func _request_leave() -> void:
	if _checkpoint_dirty:
		$WorksheetLayer/LeaveConfirmation.popup_centered()
	else:
		exit_requested.emit()


func _review_result_worksheet(review_initial: bool) -> void:
	_return_to_result = true
	_panel_worksheet(review_initial)


func _retry_attempt() -> void:
	var retry: RefCounted = _attempt.corrective_retry()
	if retry == null:
		return
	if _checkpoint_store != null and not _checkpoint_store.save_checkpoint(
		_checkpoint_scope, LEVEL_ID, retry.checkpoint()
	):
		_result.hide()
		_assessment.show_notice("Could not save retry", "Your completed assessment is still available under Results.")
		return
	_attempt = retry
	_session = _attempt.active
	_checkpoint_dirty = false
	$Workshop/WalkwayBox.hide()
	$Workshop/WalkwayBox/Collision.set_deferred("disabled", true)
	_camera_layer.set_reassessment_available(false)
	_update_assessment_action()
	_player.position = $Spawn.position
	_player.velocity = Vector3.ZERO
	_player.look_at(Vector3($Workshop/SparksTarget.position.x, _player.position.y, $Workshop/SparksTarget.position.z))
	_camera.look_at($Workshop/SparksTarget.global_position)
	_close_worksheet()


func _assessment_summary() -> String:
	var result: Dictionary = _attempt.assessment_result()
	if result.is_empty():
		return "Both worksheets are available for review."
	return "Provisional result · %s\nOverall rating %.2f / 4\nBoth worksheets are available for review." % [
		"Pass" if result.passes else "Retry", result.overall_rating,
	]

func _show_changed_conditions() -> void:
	_camera_layer.set_reassessment_available(true)
	$Workshop/WalkwayBox.show()
	$Workshop/WalkwayBox/Collision.set_deferred("disabled", false)


## Detached submitted worksheet evidence for grading and synchronization.
func attempt_evidence() -> Dictionary:
	return _attempt.evidence()
