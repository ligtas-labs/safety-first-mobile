extends "res://systems/levels/hirac_bridge.gd"

signal preview_closed

signal exit_requested
signal attempt_completed

var _camera_visible_before_book := false
var account_launch := false

const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")

const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")
const RiskAssessment = preload("res://systems/assessment/risk_assessment.gd")
const CheckpointStore = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const LEVEL_ID := "hot-work"
var _displayed_attempt: RefCounted
var _checkpoint_scope := ""
var _checkpoint_store: RefCounted
var _checkpoint_dirty := false
var _return_to_result := false

@onready var _result = $WorksheetLayer/AssessmentResult


func _init() -> void:
	_attempt = Attempt.new(HotWorkCase.DATA, HotWorkCase.reassessment_data(), Rubric.package())
	_session = _attempt.active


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


func _configure_standalone_demo() -> void:
	# Running this scene on its own saves under a demo scope separate from student records.
	if get_tree().current_scene == self and _checkpoint_store == null and ClassDB.class_exists("SQLite"):
		_checkpoint_scope = "demo:hot-work"
		_checkpoint_store = CheckpointStore.new()


func _ready() -> void:
	$Preview/Exit.visible = preview_closed.has_connections()
	$Preview/Exit.pressed.connect(preview_closed.emit)
	_configure_standalone_demo.call_deferred()
	_player.position = $Spawn.position
	_player.look_at(Vector3($Workshop/SparksTarget.position.x, _player.position.y, $Workshop/SparksTarget.position.z))
	_camera.look_at($Workshop/SparksTarget.global_position)
	super()
	_controls.hazard_book.opened.connect(_suspend_camera)
	_controls.hazard_book.closed.connect(_restore_camera)
	_result.close_requested.connect(_close_worksheet)
	_result.worksheet_requested.connect(_review_result_worksheet)
	_result.retry_requested.connect(_retry_attempt)
	_result.get_node("%Leave").visible = account_launch
	_result.get_node("%Leave").pressed.connect(_request_leave)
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


func _move_priority(id: StringName, direction: int) -> void:
	_session.move_priority(id, direction)
	save_checkpoint()
	_worksheet.update_general(_session.priority_state())

func _use_rating_order() -> void:
	_session.use_rating_order()
	save_checkpoint()
	_worksheet.update_general(_session.priority_state())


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

func _suspend_camera() -> void:
	_camera_visible_before_book = _camera_layer.visible
	_camera_layer.hide()


func _restore_camera() -> void:
	if _camera_visible_before_book and not _worksheet.visible and not _assessment.visible and not _capture_in_progress:
		_camera_layer.show()


func _physics_process(delta: float) -> void:
	if not _controls.book_is_open:
		super(delta)


func _take_photo() -> void:
	if not _controls.book_is_open:
		super()


func _open_initial_worksheet(opener: Button) -> void:
	if not _controls.book_is_open:
		super(opener)


func _open_reassessment_worksheet(opener: Button) -> void:
	if not _controls.book_is_open:
		super(opener)


func _submit_from_hud(opener: Button) -> void:
	if _controls.book_is_open:
		return
	if _capture_in_progress: return
	if _attempt.stage == "complete":
		_worksheet_opener = opener
		_open_result()
		return
	_open_assessment(opener)
	_request_submission()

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


func _open_result(previous: RefCounted = null, preserve_review := false) -> void:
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
	_result.open(result, confirmation, labels, previous != null, preserve_review)
	_result.set_sync_state(state, _upload_guidance(code) if state == "attention" else "")
	if state == "blocked":
		_result.get_node("%Status").text = "Provisional · Upload blocked\nThe original attempt was rejected. Review its result and contact your instructor. Start a new independent attempt to submit fresh work."
	elif state == "pending" and code == "hirac_version_unavailable":
		_result.get_node("%Status").text = "Provisional · Pending upload\nThis activity version is unavailable on the server. Upload will be retried when you reconnect."
	elif state == "attention":
		_result.get_node("%Status").text = "Provisional · Needs attention\n" + _upload_guidance(code)
	elif state == "pending" and code == "invalid_confirmation":
		_result.get_node("%Status").text = "Provisional · Pending upload\nThe server confirmation could not be verified. Your saved result is retained and upload will be retried. If this continues, contact support."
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
		_open_result(null if _displayed_attempt == _attempt else _displayed_attempt, true)


func _request_leave() -> void:
	if _checkpoint_dirty:
		$WorksheetLayer/LeaveConfirmation.popup_centered()
	else:
		exit_requested.emit()


func _review_result_worksheet(review_initial: bool) -> void:
	_return_to_result = true
	_panel_worksheet(review_initial)


func _retry_attempt(independent := false) -> void:
	if _checkpoint_store != null and account_launch:
		var found := false
		for entry: Dictionary in _checkpoint_store.list_checkpoints(_checkpoint_scope, LEVEL_ID):
			if entry.checkpoint.attempt_id == _attempt.attempt_id:
				found = true
				if independent != (entry.status in ["attention", "blocked"]):
					_open_result(null, true)
					_result.get_node("%Note").text = "The upload status changed. Please review it and choose again."
					return
				break
		if not found:
			_result.get_node("%Note").text = "Could not check the saved result. Try again."
			return
	var retry: RefCounted = Attempt.new(HotWorkCase.DATA, HotWorkCase.reassessment_data(), Rubric.package()) if independent else _attempt.corrective_retry()
	if retry == null:
		return
	if _checkpoint_store != null and not _checkpoint_store.save_checkpoint(
		_checkpoint_scope, LEVEL_ID, retry.checkpoint()
	):
		_result.get_node("%Note").text = "Could not save retry. Free device storage and try again. Your completed assessment is saved."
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


func _capture_live_frame() -> Image:
	# The scored worksheet and its retries use the versioned case photos.
	return null


func _after_hazard_identified() -> void:
	save_checkpoint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_node_ready() and _controls.handle_book_back():
			return
		if account_launch:
			_request_leave()
		else:
			preview_closed.emit()


func _process(_delta: float) -> void:
	var label := $Preview/Goal
	label.visible = _camera_layer.visible and not _camera_layer.camera_equipped
	if not label.visible: return
	var count: int = _session.identified_hazard_ids().size()
	match _attempt.stage:
		"initial":
			label.text = "Photos %d / %d\nComplete HIRAC and submit" % [count, HotWorkCase.DATA.hazards.size()]
		"reassessment":
			label.text = "Changed condition  %d / 1\nReassess and submit" % count
		"complete":
			label.text = "Tutorial complete"
