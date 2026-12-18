extends "res://systems/simulation/hirac_bridge.gd"

signal preview_closed

const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")

func _init() -> void:
	_attempt = Attempt.new(HotWorkCase.DATA, HotWorkCase.reassessment_data())
	_session = _attempt.active


func _ready() -> void:
	$Preview/Exit.visible = preview_closed.has_connections()
	$Preview/Exit.pressed.connect(preview_closed.emit)
	_player.position = $Spawn.position
	_player.look_at(Vector3($Workshop/SparksTarget.position.x, _player.position.y, $Workshop/SparksTarget.position.z))
	_camera.look_at($Workshop/SparksTarget.global_position)
	super()


func _aimed_hazard_id() -> StringName:
	_capture_ray.force_raycast_update()
	var target := _capture_ray.get_collider() as Node
	# During reassessment the changed box, not the unchanged cable alone,
	# must be in the camera's center. Both refer to the same hazard ID.
	if _attempt.stage == "reassessment" and target != $Workshop/WalkwayBox:
		return &""
	return super()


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



func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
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
