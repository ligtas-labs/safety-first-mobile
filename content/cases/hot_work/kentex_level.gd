extends "res://systems/levels/hirac_bridge.gd"
## Standalone practice. The run, worksheet drafts and reviews live only in this scene.

const Rubric = preload("res://content/cases/hot_work/kentex_rubric_v1.gd")
const FIRE_PHOTO := "reassessment/event_fire"
const Generator = preload("res://systems/hazards/hazard_generator.gd")
const Changes = preload("res://systems/hazards/changing_hazards.gd")
const FireSource = preload("res://content/shared/hazards/weather/fire_source.tscn")
const SiteControls = preload("res://systems/hazards/site_controls.gd")
const Matrix = preload("res://content/cases/hot_work/hot_work_case.gd").DATA.risk_matrix

const EFFECT_LABELS := {
	"restrict": "Work restricted",
	"separate": "Keep clear",
	"isolate": "Power isolated",
	"clear": "Offcuts cleared",
}

enum Step { MOVE, LOOK, OFFICE, LOCKER, ENTRY, INSPECT, SUBMITTED, EMERGENCY, REASSESS, COMPLETE }

@export var level_definition: LevelDefinition

var run: Dictionary
var _step := Step.MOVE
var _using_tpass := false
var _look_before_tpass: Vector2
@onready var _prop := $Site/ExtinguisherStation/Extinguisher
@onready var _pickup := $Site/ExtinguisherStation/Extinguisher/EquipmentCollision
@onready var _held := $Player/Camera3D/HeldExtinguisher
@onready var _tpass := $Practice/TpassMinigame
@onready var _score := $Results/Score
@onready var _assembly: Area3D = $Site/AssemblyZone

var _pending_decision := ""
var _report_ready := false
var _look_start: Vector3
var _required_ppe: Array[String] = []

@onready var _spawn: Marker3D = $Site/PlayerSpawn
@onready var _window: StaticBody3D = $Site/Office/OfficeWindow
@onready var _locker: StaticBody3D = $Site/Locker
@onready var _gate: StaticBody3D = $Site/Gate
@onready var _gate_shape: CollisionShape3D = $Site/Gate/Collision
@onready var _entrance: Node3D = $Site/Structure/GroundFloor/Doors/MainEntranceDoor
@onready var _driveway_end: Node3D = $Site/Exterior/Gates/RightGate/EndFrame
@onready var _tasks: TaskManager = $Simulation/TaskManager
@onready var _guide := $Player/TaskGuide3D
@onready var _panel: PanelContainer = $Practice/GuidePanel
@onready var _toggle: Button = $Practice/GuidePanel/Stack/HeaderRow/Toggle
@onready var _paper: VBoxContainer = $Practice/GuidePanel/Stack/Body/Paper/PaperStack
@onready var _objective: Label = _paper.get_node("Objective")
@onready var _folder := $Practice/DocumentFolder
@onready var _station := $Practice/PpeStation
@onready var _decision: VBoxContainer = $Practice/Shade/Card/Body
@onready var _hazards: HazardManager = $Simulation/HazardManager
@onready var _events: EventsManager = $Simulation/EventsManager
@onready var _banner := $Practice/EventBanner
@onready var _fire_spot: Marker3D = $Site/FireSpot
@onready var _alarm: Node3D = $Site/Hazards/GroundFloor/SafetyEquipment/FireAlarm01
@onready var _extinguisher_station: Node3D = $Site/ExtinguisherStation
@onready var _check_report: Button = $CameraLayer/SubmitAssessment


func _ready() -> void:
	run = Generator.start(level_definition, [])
	_required_ppe.assign(run.required_ppe)
	var initial := Generator.worksheet(level_definition, run, false, Matrix)
	# Keep the shared fire definition and its answer IDs intact.
	var changed := Generator.worksheet(level_definition, run, true, Matrix).duplicate(true)
	for entry: Dictionary in changed.hazards:
		if entry.hazard_id == &"event_fire":
			entry.work_activity = "Authorized post-fire factory inspection"
			entry.hazard = "Charred combustible materials near the welding workstation"
			for option: Dictionary in entry.hazard_options:
				if option.id == "choice_0":
					option.label = entry.hazard
	_attempt = Attempt.new(initial, changed, Rubric.package())
	_attempt.attempt_id = run.id
	_session = _attempt.active
	super()

	_player.global_transform = _spawn.global_transform
	_player.set_equipped_ppe(run.ppe)
	_player.inspected.connect(_interact)
	_player.contextual_interact = _try_interact
	_bind_interface()
	_bind_station()
	_show_field()


func _bind_interface() -> void:
	_score.close_requested.connect(_close_results)
	_score.worksheet_requested.connect(_review_results)
	_score.retry_requested.connect(_retry)
	_camera_layer.extinguisher_selected.connect(_equip_extinguisher)
	_tpass.completed.connect(_finish_tpass)
	_tpass.cancelled.connect(_cancel_tpass)
	_tpass.squeeze_changed.connect(_spray)
	_assembly.body_entered.connect(_assemble)
	get_node("/root/AudioManager/alarm").finished.connect(_repeat_alarm)
	$Practice/Pause.hide()
	$Practice/Interact.hide()
	$Practice/DevDebugger.hide()
	$Practice.show()
	_panel.position.y = 12
	_panel.minimum_size_changed.connect(_fit_guide)
	_paper.get_node("PaperTitle").text = "Factory orientation"
	_toggle.toggled.connect(_toggle_guide)
	_controls.reserved_controls.append(_panel)
	_controls.hazard_book.opened.connect(_hide_field)
	_controls.hazard_book.closed.connect(_show_field)

	_check_report.text = "Check report"
	_check_report.tooltip_text = "Check your answers. Submit at the Site Office window."
	_check_report.accessibility_name = _check_report.text
	_camera_layer.set_reassessment_available(false)
	_camera_layer.set_extinguisher_unlocked(false)
	_camera_layer.set_documents_unlocked(false)
	_sync_tools()
	_decision.get_node("Title").text = "May work proceed?"
	_decision.get_node("Message").text = "Deferring for review restricts work at all identified hazards."
	_decision.get_node("Actions/Action0").text = "Proceed"
	_decision.get_node("Actions/Action1").text = "Defer for review"
	_decision.get_node("Actions/Action2").text = "Inspect more"
	_decision.get_node("Actions/Action0").pressed.connect(_finish_decision.bind(false))
	_decision.get_node("Actions/Action1").pressed.connect(_finish_decision.bind(true))
	_decision.get_node("Actions/Action2").pressed.connect(_cancel_decision)
	$CameraLayer/ItemSelector.alignment = BoxContainer.ALIGNMENT_CENTER
	$CameraLayer/ItemSelector/Documents.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	$CameraLayer/ItemSelector/Documents.text = "Site Files"
	_camera_layer.documents_requested.connect(_open_files)
	_folder.document_viewed.connect(_review)
	_folder.closed.connect(_show_field)
	# Long factory titles must not expand the binder beyond the viewport.
	for tab: Button in _folder.tabs_row.get_children():
		tab.clip_text = true


func _toggle_guide(expanded: bool) -> void:
	$Practice/GuidePanel/Stack/Body.visible = expanded
	_update_objective()


func _fit_guide() -> void:
	# Shrink after text wraps so the panel never reserves the joystick area.
	_panel.size.y = _panel.get_combined_minimum_size().y


func _hide_field() -> void:
	_panel.hide()
	_guide.clear_target()
	_camera_layer.hide()


func _open_modal() -> void:
	_hide_field()
	_player.set_input_enabled(false)
	$HUD.hide()


func _show_field() -> void:
	$HUD.show()
	_player.set_input_enabled(true)
	_report_ready = _can_submit()
	if _report_ready and _camera_layer.camera_equipped:
		$CameraLayer/ItemSelector/EmptyHands.pressed.emit()
	_panel.visible = not _camera_layer.camera_equipped
	$Site/Office/OfficeWindow/Highlight.visible = not _tasks.is_office_briefed(run) or _report_ready
	_camera_layer.visible = _tasks.is_office_briefed(run)
	_controls.show_feedback("")
	_update_objective()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _close_overlay():
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_close_overlay()


func _close_overlay() -> bool:
	if _score.visible:
		if _score.get_node("%ConfirmRetry").visible:
			_score.get_node("%ConfirmRetry").hide()
		else:
			_close_results()
		return true
	if _using_tpass:
		_tpass.close_btn.pressed.emit()
		return true
	if _folder.visible:
		if $Practice/DocumentFolder/FullRecord.visible:
			$Practice/DocumentFolder/FullRecord.hide()
		else:
			_folder.close_binder()
	elif _station.visible:
		_close_station()
	elif $Practice/Shade.visible:
		_cancel_decision()
	elif $WorksheetLayer.visible:
		_close_worksheet()
	else:
		return _controls.handle_book_back()
	return true


func _physics_process(delta: float) -> void:
	super(delta)
	if not _player.is_input_enabled():
		return
	var pos: Vector3 = _player.global_position
	match _step:
		Step.MOVE:
			var travel := _spawn.to_local(pos)
			if Vector2(travel.x, travel.z).length() >= 0.5:
				_look_start = _camera.global_basis.z
				_step = Step.LOOK
		Step.LOOK:
			if _camera.global_basis.z.angle_to(_look_start) >= deg_to_rad(8.0):
				_step = Step.OFFICE
		Step.ENTRY:
			var local := _entrance.to_local(pos)
			if local.z < 0 and absf(local.x) < _gate_half_width():
				_step = Step.INSPECT
				_sync_tools()
	_update_objective()


func _gate_half_width() -> float:
	return (_gate_shape.shape as BoxShape3D).size.x * 0.5


func _near_locker() -> bool:
	return _player.global_position.distance_to($Site/Locker/Collision.global_position) < 2.8


func _update_objective() -> void:
	if _step == Step.EMERGENCY:
		_update_response_guide()
		return
	var pos: Vector3 = _player.global_position
	var at_window: bool = _player.inspect_ray.get_collider() == _window
	var action := "Inspect"
	var title := ""
	var detail := ""
	match _step:
		Step.MOVE:
			title = "Move"
			detail = "Drag the lower-left joystick forward to walk."
		Step.LOOK:
			title = "Look around"
			detail = "Drag across the right side to turn your view."
		Step.OFFICE:
			title = "Site Office"
			detail = "Follow the arrows to the office. Aim at the service window."
			if _near_locker():
				detail = "Check in at the office window before using the PPE locker."
			elif at_window:
				action = "Check in"
				detail = "Tap Check in to meet the engineer and collect your site files."
		Step.LOCKER:
			title = "PPE locker"
			detail = "Files collected. Follow the arrows to the locker. Reopen Site Files below."
			if _near_locker():
				action = "PPE"
				detail = "Tap PPE to choose the required safety gear."
		Step.ENTRY:
			title = "Enter the factory"
			detail = "PPE complete. Walk through the main entrance."
		Step.COMPLETE:
			title = "Practice complete"
			detail = "Open Results to review the two worksheets or retry."
		Step.REASSESS:
			title = _photo_progress()
			if _report_ready:
				detail = "Return to the office window and submit your final report."
			elif _all_identified():
				detail = "Finish the reassessment. Use Check report to find missing answers."
			else:
				detail = "Drill clearance granted for inspection only. Photograph the charred material near the welder."
		Step.INSPECT:
			title = _photo_progress()
			detail = "Equip the camera. Center each hazard and press the shutter."
			if _report_ready:
				detail = "Follow the arrows back to the office. Aim at the window and tap Submit."
			elif _all_identified():
				if SiteRecords.remaining(run) > 0:
					detail = "Open Site Files and review every record. Reviewed %s." % SiteRecords.progress(run)
				else:
					detail = "Finish each worksheet tab. Use Check report to find missing answers."
	if at_window and _tasks.is_office_briefed(run):
		action = "Submit" if _report_ready else "Files"
		if _report_ready and not _within_window_range():
			action = "Closer"
			detail = "Step closer to the service window to submit."
	var gate_pos := _gate.to_local(pos)
	if not run.entered and absf(gate_pos.x) <= _gate_half_width() and absf(gate_pos.z) < 2.5:
		title = "Entry restricted"
		detail = "Equip required PPE at the locker." if _tasks.is_office_briefed(run) else "Check in at the office first. PPE is required."
	_controls.set_action_label(action, action != "Inspect")
	_toggle.text = ("\u25be  " if _toggle.button_pressed else "\u25b8  ") + title
	_objective.text = detail
	_update_trail(pos)


func _update_trail(pos: Vector3) -> void:
	if _camera_layer.camera_equipped:
		_guide.clear_target()
	elif _report_ready:
		var target := _tasks.compute_guide_target(run, pos, _locker.global_position, _window, [], true)
		# Guide the return through the entrance before turning toward the office.
		var inside := _entrance.to_local(pos)
		if inside.z < 0 and absf(inside.x) > 1.0:
			_guide.set_target(_entrance.global_position - _entrance.global_basis.z)
		elif _gate.to_local(pos).z < 0.5:
			_guide.set_target(_gate.global_position + _gate.global_basis.z)
		else:
			_guide.set_target(target.target)
	elif _step == Step.REASSESS and not _all_identified():
		_guide.set_target(_fire_spot.global_position)
	elif _step == Step.ENTRY:
		_guide.set_target(_entrance.global_position - _entrance.global_basis.z)
	elif _step == Step.OFFICE or _step == Step.LOCKER:
		var target := _tasks.compute_guide_target(run, pos, _locker.global_position, _window)
		# Clear the open gate leaf before turning across the yard.
		if pos.z > _driveway_end.global_position.z - 0.5:
			_guide.set_target(Vector3(_spawn.global_position.x, pos.y, _locker.global_position.z))
		elif target.active:
			_guide.set_target(target.target)
	else:
		_guide.clear_target()


func _try_interact() -> bool:
	# Player uses this fallback when the ray hits the locker body instead of an item.
	_interact(_player.inspect_ray.get_collider() as Node)
	return true


func _interact(target: Node) -> void:
	if not _player.is_input_enabled():
		return
	if _step == Step.EMERGENCY:
		if _can_pull_alarm(target):
			_report_fire()
		elif _can_collect(target):
			_events.pickup_extinguisher()
			_prop.hide()
			_pickup.get_node("MainCollision").set_deferred("disabled", true)
			_player.inspect_ray.target_position.z = -3.4
			_camera_layer.set_documents_unlocked(false)
			$CameraLayer/ItemSelector/OpenWorksheet.hide()
			$CameraLayer/ItemSelector/EmptyHands.show()
			_camera_layer.set_extinguisher_unlocked(true, true)
			_camera_layer.show()
			_set_fire_stage("extinguish", _fire_spot, "Training drill: T-PASS",
				"Aim at the training fire and tap T-PASS.")
		elif _can_use_tpass(target):
			_open_tpass()
		return
	if target == _window and _step >= Step.OFFICE:
		if _report_ready:
			_open_assessment(_check_report)
			_request_submission()
			return
		if not _tasks.is_office_briefed(run):
			run.office_briefed = true
			$Site/Office/OfficeWindow/FolderProp.hide()
			$Site/Office/OfficeWindow/Highlight.hide()
			_camera_layer.set_documents_unlocked(true)
			_step = Step.LOCKER
		_open_files()
	elif _near_locker() and _step == Step.LOCKER:
		_open_station()
	else:
		_toggle.button_pressed = true


func _open_files() -> void:
	if _step == Step.EMERGENCY or not _tasks.is_office_briefed(run) or not _player.is_input_enabled():
		return
	_open_modal()
	# Inspect fires on touch-down. Let the matching mouse press finish before
	# the binder backdrop can interpret it as a click outside the page.
	_folder.open_binder.call_deferred(level_definition.documents, run.records, _step in [Step.REASSESS, Step.COMPLETE], _folder.current_index)


func _review(record_id: String) -> void:
	SiteRecords.review(run, record_id)


func _bind_station() -> void:
	var bar: Control = _station.inspect_bar.get_node("Controls")
	var preview = _station.preview
	bar.get_node("PrevItem").pressed.connect(preview.step_item.bind(-1))
	bar.get_node("NextItem").pressed.connect(preview.step_item.bind(1))
	bar.get_node("ToggleEquip").toggled.connect(_toggle_item)
	bar.get_node("EquipAction").pressed.connect(_equip)
	_station.get_node("Layout/TopBar/Row/CloseTop").pressed.connect(_close_station)
	preview.inspected_changed.connect(_refresh_item)
	_station.portrait.apply_uniform(str(run.id).hash())
	preview.set_inspected_piece(StringName(_required_ppe.front()))
	for option: Button in _station.gear.get_children():
		option.toggled.connect(_dress.bind(option.name))


func _open_station() -> void:
	_open_modal()
	_station.preview.set_closeup_mode(true)
	_station.show.call_deferred()


func _close_station() -> void:
	_station.hide()
	_show_field()


func _toggle_item(equipped: bool) -> void:
	var option: Button = _station.gear.get_node(str(_station.preview.inspected_piece))
	option.button_pressed = equipped


func _dress(enabled: bool, piece: StringName) -> void:
	_station.portrait.set_piece_equipped(piece, enabled)
	_station.preview.set_piece_equipped(piece, enabled)
	_station.preview.set_inspected_piece(piece)


func _refresh_item(piece: StringName, closeup: bool) -> void:
	_station.refresh_preview(piece, closeup, run.entered, _required_ppe)


func _equip() -> void:
	if not _station.visible or _step != Step.LOCKER or not _tasks.is_office_briefed(run):
		return
	var chosen: Array = _station.selection()
	var missing := PackedStringArray()
	for id in _required_ppe:
		if not chosen.has(id):
			missing.append(_station.preview.LABELS.get(id, id))
	run.events.append({"ppe": chosen, "missing": Array(missing)})
	if not missing.is_empty():
		_station.inspect_bar.get_node("Caption").text = "Still required: " + ", ".join(missing)
		return
	run.ppe = chosen
	run.entered = true
	_player.set_equipped_ppe(run.ppe)
	_gate_shape.set_deferred("disabled", true)
	_gate.hide()
	_step = Step.ENTRY
	_close_station()


func _sync_tools() -> void:
	var inspecting := _step in [Step.INSPECT, Step.REASSESS]
	var finished := _step == Step.COMPLETE
	var ready := _step == Step.REASSESS and _all_identified()
	_camera_layer.set_assessment_available(inspecting, finished)
	_camera_layer.set_reassessment_available(ready)
	_check_report.visible = _step == Step.INSPECT or ready or finished
	_check_report.text = "Results" if finished else "Check report"
	$CameraLayer/ItemSelector/Camera.visible = inspecting
	$CameraLayer/ItemSelector/EmptyHands.visible = inspecting
	$CameraLayer/ItemSelector/OpenWorksheet.visible = _step in [Step.INSPECT, Step.SUBMITTED] or ready
	$CameraLayer/Title.text = _photo_progress()


func _photo_progress() -> String:
	if _step == Step.REASSESS:
		return "Post-fire photo   %d / 1" % int(_all_identified())
	return "Hazards   %d / %d" % [_attempt.initial.identified_hazard_ids().size(), run.selection.size()]


func _all_identified() -> bool:
	if _step == Step.REASSESS:
		return run.photos.has(FIRE_PHOTO) and _attempt.active.identified_hazard_ids() == [&"event_fire"]
	var found: Array = _attempt.initial.identified_hazard_ids()
	for id in run.selection:
		if not found.has(StringName(id)) or not run.photos.has("initial/" + str(id)):
			return false
	return true


func _set_camera_hands(equipped: bool) -> void:
	if _step == Step.EMERGENCY:
		return
	super(equipped)
	_controls.inspection_enabled = not equipped
	_controls.inspect_button.visible = not equipped
	_panel.visible = not equipped and _player.is_input_enabled()
	if equipped:
		_guide.clear_target()


func _aimed_hazard_id() -> StringName:
	if _step not in [Step.INSPECT, Step.REASSESS] or not run.entered:
		return &""
	# The shared ray tests walls and hazard bodies together. Only its first hit counts.
	var id := super()
	if _step == Step.REASSESS:
		var fire := _hazards.active_fire_node()
		if (id == &"event_fire" and _response_complete() and _capture_ray.get_collider() == fire
				and _capture_ray.global_position.distance_to(_capture_ray.get_collision_point()) <= _capture_ray.target_position.length()):
			return id
		return &""
	if id.is_empty() or not run.selection.has(str(id)):
		return &""
	return id if _capture_ray.get_collider() == $Site.get_node(str(id)) else &""


func _take_photo() -> void:
	if _step not in [Step.INSPECT, Step.REASSESS] or not _camera_layer.camera_equipped or not _player.is_input_enabled():
		return
	var id := _aimed_hazard_id()
	if not id.is_empty() and run.photos.has(run.state + "/" + str(id)):
		_camera_layer.show_message("Already photographed. Open the worksheet to review.")
		return
	await super()


func _on_photo_captured(id: StringName, image: Image) -> bool:
	var key: String = run.state + "/" + str(id)
	if run.photos.has(key):
		return false
	if _step == Step.REASSESS:
		if key != FIRE_PHOTO or not _capture_in_progress or _aimed_hazard_id() != id:
			return false
	elif _step != Step.INSPECT or not run.selection.has(str(id)):
		return false
	var path := PhotoStore.save_photo(run.id, run.state, id, image)
	if path.is_empty():
		return false
	run.photos[key] = path
	run.events.append({"photo": id, "stage": run.state})
	return true


func _after_hazard_identified() -> void:
	if _step == Step.REASSESS:
		_sync_tools()
	else:
		$CameraLayer/Title.text = _photo_progress()


func _open_initial_worksheet(opener: Button) -> void:
	if _step == Step.INSPECT or (_step == Step.REASSESS and _all_identified()):
		super(opener)


func _open_reassessment_worksheet(opener: Button) -> void:
	if _step == Step.REASSESS and _all_identified():
		super(opener)


func _open_worksheet(opener: Button) -> void:
	if _step == Step.REASSESS and not _all_identified():
		return
	if _step not in [Step.INSPECT, Step.SUBMITTED, Step.REASSESS, Step.COMPLETE] or _capture_in_progress:
		return
	if _step == Step.SUBMITTED and not _reviewing:
		return
	_hide_field()
	super(opener)


func _panel_worksheet(review_initial: bool) -> void:
	if _step == Step.COMPLETE or (_assessment.visible and (_step == Step.INSPECT or (_step == Step.REASSESS and _all_identified()))):
		super(review_initial)


func _open_assessment(opener: Button) -> void:
	if _step not in [Step.INSPECT, Step.REASSESS] or _capture_in_progress:
		return
	_hide_field()
	super(opener)


func _close_worksheet() -> void:
	if _step == Step.EMERGENCY:
		return
	super()
	$WorksheetLayer.hide()
	if _step == Step.COMPLETE:
		_show_results()
	elif _step == Step.SUBMITTED:
		_start_fire()
	else:
		_show_field()


func _can_submit() -> bool:
	if _step == Step.REASSESS:
		return (_response_complete() and _all_identified() and not _capture_in_progress
			and _attempt.completion_gap().is_empty())
	# Shared validation checks identified entries only. This tutorial requires every one.
	return (_step == Step.INSPECT and _attempt.stage == "initial" and run.entered
		and _tasks.is_office_briefed(run) and _all_identified()
		and SiteRecords.remaining(run) == 0 and _attempt.completion_gap().is_empty())


func _at_window() -> bool:
	_player.inspect_ray.force_raycast_update()
	return _player.inspect_ray.get_collider() == _window and _within_window_range()


func _within_window_range() -> bool:
	return _player.global_position.distance_to(_window.global_position) < 2.6


func _request_submission() -> void:
	if _step not in [Step.INSPECT, Step.REASSESS] or not _assessment.is_visible_in_tree():
		return
	if not _all_identified():
		_assessment.show_notice("Inspection incomplete", "%s. Photograph each hazard before submitting." % _photo_progress())
	elif _step == Step.INSPECT and SiteRecords.remaining(run) > 0:
		_assessment.show_notice("Review Site Files", "Reviewed %s. Open each record before submitting." % SiteRecords.progress(run))
	elif not _attempt.completion_gap().is_empty():
		super()
	elif not _at_window() or _camera_layer.camera_equipped:
		_assessment.show_notice("Report ready", "Return to the Site Office. Select empty hands and aim at the service window to submit.")
	elif _can_submit():
		_assessment.show_confirmation()


func _submit_stage() -> void:
	if _assessment.mode != "confirmation" or not _assessment.is_visible_in_tree():
		return
	if not _at_window() or not _can_submit():
		_request_submission()
		return
	_assessment.hide()
	$WorksheetLayer.hide()
	$Practice/Shade.show()
	_decision.get_node("Actions/Action2").grab_focus()


func _cancel_decision() -> void:
	$Practice/Shade.hide()
	_close_worksheet()


func _finish_decision(defer: bool) -> void:
	if not $Practice/Shade.visible or not _can_submit():
		return
	if not _at_window():
		_cancel_decision()
		return
	$Practice/Shade.hide()
	$WorksheetLayer.show()
	_assessment.show()
	if _step == Step.REASSESS:
		_finish_reassessment(defer)
		return
	for id in run.selection:
		var key := "initial/" + str(id)
		if PhotoStore.load_photo(run.photos[key]) == null:
			run.photos.erase(key)
			_assessment.show_notice("Photo unavailable", "Photograph %s again. Your answers are saved in this run." % level_definition.hazards[id].tab_label)
			return

	# Lock answers now. Commit the decision and incident together after feedback.
	var gap: Dictionary = _attempt.complete()
	if not gap.is_empty():
		_assessment.show_notice("Assessment incomplete", gap.message)
		return
	_step = Step.SUBMITTED
	_report_ready = false
	_session = _attempt.active
	run.initial = _attempt.initial.priority_state()
	_pending_decision = "Defer for review" if defer else "Proceed"
	SiteControls.record(level_definition, run, _attempt.initial, "initial", defer)
	SiteControls.project($Site, $Simulation/ObjectPool, run)
	_sync_tools()
	var feedback := PackedStringArray()
	for id in run.selection:
		var effect: String = run.effects.get("initial/" + str(id), "")
		var label: String = level_definition.hazards[id].tab_label
		_place_barrier(id)
		var result: String = EFFECT_LABELS.get(effect, "No control applied")
		feedback.append("%s - %s" % [label, result])
	_assessment.show_notice("Initial report submitted", "\n".join(feedback))


func _place_barrier(id: String) -> void:
	# The default +Z offset faces the front wall. Use the open side of each target.
	var barrier := $Site.get_node_or_null("Control_initial_" + id) as StaticBody3D
	if barrier == null:
		return
	var target := $Site.get_node(id) as StaticBody3D
	var bounds := target.get_node("CollisionShape3D").shape as BoxShape3D
	var direction := Vector3.BACK if id == "housekeeping" else Vector3.FORWARD
	var rail := barrier.get_node("Collision").shape as BoxShape3D
	if id == "hot_work":
		# Face the aisle beside FireSpot, keeping the feet clear of the fire and toolbox.
		var foot_depth: float = barrier.get_node("FootL").get_aabb().size.z
		barrier.position = $Site/FireSpot.position + Vector3((bounds.size.x + foot_depth) * 0.5, 0, -foot_depth)
		barrier.basis = Basis.looking_at(Vector3.RIGHT, Vector3.UP, true)
		return
	var offset := (bounds.size.z - rail.size.z) * 0.5
	if id == "electrical":
		offset = (bounds.size.z + barrier.get_node("FootL").get_aabb().size.z) * 0.5
	barrier.position = target.position + direction * offset
	barrier.basis = Basis.looking_at(direction, Vector3.UP, true)


func _start_fire() -> void:
	if _step != Step.SUBMITTED or _pending_decision.is_empty() or run.event_id != "fire":
		return
	# Attempt.complete() already sealed the initial worksheet. Only advance the run.
	run = Changes.decide(run, _pending_decision, level_definition.changes[run.variant])
	_pending_decision = ""
	_step = Step.EMERGENCY
	_hide_field()
	$Site/Office/OfficeWindow/Highlight.hide()
	_controls.open_book_button.hide()
	_controls.inspect_button.get_node("Caption").add_theme_font_size_override("font_size", 11)
	_hazards.setup($Simulation/ObjectPool, $Site, null, FireSource, null)
	_hazards.spawn_fire_at(_fire_spot.global_position)
	get_node("/root/AudioManager").start_fire(_fire_spot.global_position)
	_events.configure_for_attempt(run.id)
	run.urgent_event_triggered = true
	_guide.main_gate = _gate
	_guide.west_gate = _entrance
	_guide.upper_exit = $Site/AlarmReturn
	_set_fire_stage("pull_alarm", _alarm, "Fire in hot-work area",
		"Follow the arrows. Aim at a fire alarm and tap Pull fire alarm.")


func _set_fire_stage(stage: String, target: Node3D, title: String, detail: String) -> void:
	# The default fire trigger skips the factory's alarm step.
	if _events.event_stage != stage:
		_events.restore_response("fire", stage)
	run.response_stage = stage
	_tasks.set_urgent_task("fire", title, detail, target.global_position, true)
	_banner.show_event("fire", title, detail)
	_update_response_guide()


func _update_response_guide() -> void:
	if _using_tpass or not _tasks.has_urgent_task():
		return
	_guide.set_target(_tasks.urgent_target)
	var hit := _player.inspect_ray.get_collider() as Node
	if _events.event_stage == "grab_extinguisher":
		var near := _can_collect(hit)
		_controls.set_action_label("Collect" if near else "Inspect", near)
	elif _events.event_stage == "extinguish":
		var aimed := _can_use_tpass(hit)
		_controls.set_action_label("T-PASS" if aimed else "Inspect", aimed)
	elif _events.event_stage == "pull_alarm":
		var ready := _can_pull_alarm(_player.inspect_ray.get_collider() as Node)
		_controls.set_action_label("Pull fire alarm" if ready else "Inspect", ready)


func _can_pull_alarm(target: Node) -> bool:
	# Player refreshes its 2.5 m first-hit ray before dispatching Inspect.
	return (_events.event_stage == "pull_alarm" and target is StaticBody3D
		and target.get_meta(&"fire_alarm", false) == true and target.is_in_group("inspectable")
		and _player.inspect_ray.get_collider() == target
		and _player.global_position.distance_to(target.global_position) <= 2.5)


func _report_fire() -> void:
	if _events.event_stage != "pull_alarm":
		return
	_player.inspect_ray.target_position.z = -2.6
	_set_fire_stage("grab_extinguisher", _extinguisher_station, "Emergency reported",
		"Fire alarm activated. Follow the arrows to the extinguisher station.")
	get_node("/root/AudioManager").cue("alarm")


func _repeat_alarm() -> void:
	# The shared alarm is a one-shot clip. Replay it only during this response.
	if _events.event_stage in ["grab_extinguisher", "extinguish", "evacuate"]:
		get_node("/root/AudioManager").cue("alarm")


func _can_collect(hit: Node) -> bool:
	return (_events.event_stage == "grab_extinguisher" and not _events.has_extinguisher
		and hit == _pickup and _player.inspect_ray.get_collider() == hit
		and _player.global_position.distance_to(_prop.global_position) <= 2.6)


func _equip_extinguisher(equipped: bool) -> void:
	var holding := equipped and _events.has_extinguisher
	_held.visible = holding
	$Player/Camera3D/Hands.visible = not holding
	if holding:
		_held.reset_pose()
	else:
		_held.set_squeezing(false)


func _can_use_tpass(hit: Node) -> bool:
	return (_events.event_stage == "extinguish" and not _using_tpass
		and _events.has_extinguisher and _held.visible and _camera_layer.extinguisher_equipped
		and hit != null and hit == _hazards.active_fire_node() and not hit.is_extinguished
		and _player.inspect_ray.get_collider() == hit
		and _player.global_position.distance_to(_fire_spot.global_position) <= 3.4)


func _open_tpass() -> void:
	_using_tpass = true
	_look_before_tpass = Vector2(_player.rotation.y, _camera.rotation.x)
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	_guide.clear_target()
	_banner.hide()
	var fire := _hazards.active_fire_node()
	var offset: Vector3 = fire.flames_root.global_position - _camera.global_position
	_player.rotation.y = atan2(-offset.x, -offset.z)
	_camera.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	_tpass.open_minigame(fire, _held)


func _spray(active: bool) -> void:
	if active and _using_tpass:
		get_node("/root/AudioManager").cue("spray")
	else:
		get_node("/root/AudioManager/spray").stop()


func _leave_tpass() -> void:
	_using_tpass = false
	_spray(false)
	_held.set_squeezing(false)
	_player.rotation.y = _look_before_tpass.x
	_camera.rotation.x = _look_before_tpass.y
	_player.set_input_enabled(true)
	$HUD.show()


func _cancel_tpass() -> void:
	if not _using_tpass:
		return
	_leave_tpass()
	_held.reset_pose()
	_camera_layer.show()
	_banner.show()
	_update_response_guide()


func _finish_tpass() -> void:
	if not _using_tpass or not _hazards.active_fire_node().is_extinguished:
		return
	_leave_tpass()
	# The final sweep quenches the fire. Keep its pooled body as evidence.
	_hazards.extinguish_fire()
	get_node("/root/AudioManager").stop_fire()
	_events.complete_tpass()
	_camera_layer.set_extinguisher_unlocked(false)
	_player.inspect_ray.target_position.z = -2.5
	_controls.inspection_enabled = false
	_controls.inspect_button.hide()
	_set_fire_stage("evacuate", _assembly, "Evacuate",
		"Use the main entrance. Follow the arrows to the green assembly area.")


func _assemble(body: Node3D) -> void:
	if body != _player or _events.event_stage != "evacuate" or not _assembly.overlaps_body(body):
		return
	var fire := _hazards.active_fire_node()
	if fire == null or not fire.is_extinguished:
		return
	_events.resolve_event()
	run.response_stage = "done"
	run.urgent_event_done = true
	get_node("/root/AudioManager/alarm").stop()
	_tasks.clear_urgent_task()
	_guide.clear_target()
	_step = Step.REASSESS
	_banner.dismiss()
	# Ignore only the initial virtual targets. The first physical wall still blocks a shot.
	for id in run.selection:
		_capture_ray.add_exception($Site.get_node(str(id)))
	_controls.open_book_button.show()
	_camera_layer.set_documents_unlocked(true)
	_set_camera_hands(false)
	_sync_tools()
	_show_field()


func _response_complete() -> bool:
	var fire := _hazards.active_fire_node()
	return (run.state == "reassessment" and _attempt.stage == run.state
		and run.urgent_event_done and run.response_stage == "done"
		and _events.active_event.is_empty() and fire != null and fire.is_extinguished)


func _finish_reassessment(defer: bool) -> void:
	if _step != Step.REASSESS or not _can_submit() or not _at_window():
		return
	if PhotoStore.load_photo(run.photos[FIRE_PHOTO]) == null:
		run.photos.erase(FIRE_PHOTO)
		_sync_tools()
		_assessment.show_notice("Photo unavailable", "Photograph the fire damage again. Your answers are preserved.")
		return
	# Only Attempt.complete grades the two snapshots, using the pinned local rubric.
	var decision := "Defer for review" if defer else "Proceed"
	var next := Changes.decide(run, decision, level_definition.changes[run.variant])
	if next.get("state") != "complete":
		return
	var gap: Dictionary = _attempt.complete()
	if not gap.is_empty():
		_assessment.show_notice("Reassessment incomplete", gap.message)
		return
	_step = Step.COMPLETE
	_report_ready = false
	run = next
	run.reassessment = _attempt.active.priority_state()
	SiteControls.record(level_definition, run, _attempt.active, "reassessment", defer)
	if run.effects.has(FIRE_PHOTO):
		# Project only the new effect. Keep the initial barriers and charred evidence.
		SiteControls.project($Site, $Simulation/ObjectPool, {"effects": {FIRE_PHOTO: run.effects[FIRE_PHOTO]}})
		var fire := _hazards.active_fire_node()
		var rail := $Site.get_node_or_null("Control_reassessment_" + str(fire.name)) as StaticBody3D
		if rail:
			# The welder occupies the front edge. Guard the opposite side from the initial rail.
			rail.position = fire.position + Vector3.LEFT * 2.05
			rail.basis = Basis.looking_at(Vector3.LEFT, Vector3.UP, true)
	_assessment.hide()
	$WorksheetLayer.hide()
	$Site/Office/OfficeWindow/Highlight.hide()
	_sync_tools()
	_show_results()


func _submit_from_hud(opener: Button) -> void:
	if _step == Step.COMPLETE:
		_show_results()
	else:
		super(opener)


func _show_results() -> void:
	_open_modal()
	var labels := {}
	for data in [_attempt.initial_data, _attempt.changed_data]:
		for entry in data.hazards:
			labels[entry.hazard_id] = entry.tab_label
	_score.open(_attempt.assessment_result(), {}, labels)
	# This practice session has no account persistence or sync.
	_score.get_node("%Status").text = "Provisional practice result"
	_score.get_node("%Note").text = "Fire drill complete. Team review pending. This result lasts until restart."
	_score.get_node("%ConfirmRetry").dialog_text = "Restart the drill with empty worksheets? This practice result will close."


func _review_results(initial: bool) -> void:
	if _step != Step.COMPLETE or not _score.visible:
		return
	_score.hide()
	_panel_worksheet(initial)


func _close_results() -> void:
	_score.hide()
	_show_field()


func _retry(_independent: bool) -> void:
	if _step == Step.COMPLETE and _score.visible:
		get_tree().reload_current_scene.call_deferred()


func _exit_tree() -> void:
	if _step == Step.EMERGENCY:
		get_node("/root/AudioManager/alarm").stop()
		get_node("/root/AudioManager").stop_fire()
	super()
