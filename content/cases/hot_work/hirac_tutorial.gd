extends Node3D

const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")
const HiracSession := preload("res://systems/assessment/hirac_session.gd")

const Attempt = preload("res://systems/assessment/hirac_attempt.gd")
var _attempt = Attempt.new(HotWorkCase.DATA, HotWorkCase.reassessment_data())
var _session = _attempt.active
var _reviewing := false
var _worksheet_opener: Button
var _capture_in_progress := false
var _previous_window_size := Vector2i.ZERO
var _previous_content_scale_size := Vector2i.ZERO
var _previous_orientation := DisplayServer.SCREEN_SENSOR

@onready var _player = $Player
@onready var _camera: Camera3D = $Player/Camera3D
@onready var _capture_ray: RayCast3D = $Player/Camera3D/CaptureRay
@onready var _controls = $HUD/MobileControls
@onready var _camera_layer = $CameraLayer
var _camera_visible_before_book := false
@onready var _worksheet = $WorksheetLayer/HiracWorksheet
@onready var _assessment = $WorksheetLayer/AssessmentPanel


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


func _ready() -> void:
	_player.position = $Spawn.position
	_player.look_at(Vector3($Workshop/SparksTarget.position.x, _player.position.y, $Workshop/SparksTarget.position.z))
	_camera.look_at($Workshop/SparksTarget.global_position)
	_capture_ray.add_exception(_player)
	_controls.reserved_controls.assign(_camera_layer.reserved_controls())
	_controls.hazard_book.opened.connect(_suspend_camera)
	_controls.hazard_book.closed.connect(_restore_camera)
	_camera_layer.camera_selected.connect(_set_camera_hands)
	_set_camera_hands(_camera_layer.camera_equipped)
	_camera_layer.capture_requested.connect(_take_photo)
	_camera_layer.worksheet_requested.connect(_open_initial_worksheet)
	_camera_layer.reassessment_requested.connect(_open_reassessment_worksheet)
	_camera_layer.submit_requested.connect(_submit_from_hud)
	_worksheet.general_requested.connect(_show_general)
	_worksheet.priority_move_requested.connect(_move_priority)
	_worksheet.rating_order_requested.connect(_use_rating_order)
	_worksheet.draft_changed.connect(func(draft): _session.update_draft(draft))
	_assessment.worksheet_requested.connect(_panel_worksheet)
	_assessment.submit_requested.connect(_request_submission)
	_assessment.confirmed.connect(_submit_stage)
	_assessment.close_requested.connect(_close_worksheet)
	_worksheet.hazard_requested.connect(_switch_hazard)
	_worksheet.close_requested.connect(_close_worksheet)


func _suspend_camera() -> void:
	_camera_visible_before_book = _camera_layer.visible
	_camera_layer.hide()


func _restore_camera() -> void:
	if _camera_visible_before_book and not _worksheet.visible and not _assessment.visible and not _capture_in_progress:
		_camera_layer.show()


func _physics_process(_delta: float) -> void:
	if _controls.book_is_open:
		return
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
	if _controls.book_is_open:
		return
	if _attempt.stage == "complete":
		return
	if not _camera_layer.camera_equipped or _worksheet.visible or _assessment.visible or _capture_in_progress:
		return
	var hazard_id := _aimed_hazard_id()
	if _session.identify_hazard(hazard_id).is_empty():
		_camera_layer.show_message("No hazard in the center of the view. Aim again.")
		return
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
	if _session.general_selected or _session.current_draft().is_empty():
		_show_general()


func _switch_hazard(hazard_id: StringName) -> void:
	var draft: Dictionary = _session.select_hazard(hazard_id)
	if not draft.is_empty():
		_worksheet.show_hazard(draft)


func _close_worksheet() -> void:
	_reviewing = false
	_session = _attempt.active
	_worksheet.hide()
	_assessment.hide()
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
	_worksheet.update_general(_session.priority_state())

func _use_rating_order() -> void:
	_session.use_rating_order()
	_worksheet.update_general(_session.priority_state())


func _worksheet_data() -> Dictionary:
	return _attempt.initial_data if _reviewing else _attempt.current_data()

func _open_initial_worksheet(opener: Button) -> void:
	if _controls.book_is_open:
		return
	if _capture_in_progress: return
	_reviewing = _attempt.stage != "initial"
	_session = _attempt.initial
	_open_worksheet(opener)

func _open_reassessment_worksheet(opener: Button) -> void:
	if _controls.book_is_open:
		return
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
	_assessment.open(_attempt.stage, guidance)

func _submit_from_hud(opener: Button) -> void:
	if _controls.book_is_open:
		return
	if _attempt.stage == "complete" or _capture_in_progress: return
	_open_assessment(opener)
	_request_submission()

func _panel_worksheet(review_initial: bool) -> void:
	_reviewing = review_initial
	_session = _attempt.initial if _reviewing else _attempt.active
	_open_worksheet(_worksheet_opener)

func _request_submission() -> void:
	if _attempt.stage == "complete": return
	var gap: Dictionary = _attempt.completion_gap()
	if gap.is_empty():
		_assessment.show_confirmation()
	else:
		var message: String = gap.message
		if gap.has("hazard_id"):
			var number: int = _session.identified_hazard_ids().find(gap.hazard_id) + 1
			message = "Hazard %d: %s Open the worksheet to complete it." % [number, message]
		_assessment.show_notice("Assessment incomplete", message)

func _submit_stage() -> void:
	if _assessment.mode != "confirmation" or not _assessment.visible: return
	var was_initial: bool = _attempt.stage == "initial"
	var gap: Dictionary = _attempt.complete()
	if not gap.is_empty():
		_request_submission()
		return
	_session = _attempt.active
	_camera_layer.set_assessment_available(_attempt.stage != "complete")
	if was_initial:
		_camera_layer.set_reassessment_available(true)
		$Workshop/WalkwayBox.show()
		$Workshop/WalkwayBox/Collision.set_deferred("disabled", false)
		_assessment.show_transition(_attempt.changed_data.transition_message)
	else:
		_assessment.show_notice("Reassessment submitted", "Both assessments are submitted and available for review.")

## Detached handoff for LIG-85; no durable save or scoring is performed here.
func attempt_evidence() -> Dictionary:
	return _attempt.evidence()
