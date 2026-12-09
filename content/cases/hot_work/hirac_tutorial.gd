extends Node3D

const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")
const HiracSession := preload("res://systems/assessment/hirac_session.gd")

const LOOK_SENSITIVITY := 0.003
const MAX_PITCH := deg_to_rad(80.0)

var _session := HiracSession.new(HotWorkCase.DATA)
var _worksheet_opener: Button
var _aim_finger := -1

@onready var _camera: Camera3D = $Camera3D
@onready var _capture_ray: RayCast3D = $Camera3D/CaptureRay
@onready var _camera_layer: CanvasLayer = $CameraLayer
@onready var _aim_surface: Control = $CameraLayer/AimSurface
@onready var _shutter: Button = $CameraLayer/TakePhoto
@onready var _open_button: Button = $CameraLayer/OpenWorksheet
@onready var _camera_message: Label = $CameraLayer/CameraMessage
@onready var _worksheet = $WorksheetLayer/HiracWorksheet


func _enter_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


func _exit_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)


func _ready() -> void:
	_camera.look_at($Workshop/SparksTarget.global_position)
	_shutter.grab_focus()
	_aim_surface.gui_input.connect(_aim_input)
	_shutter.pressed.connect(_take_photo)
	_open_button.pressed.connect(_open_worksheet.bind(_open_button))
	_worksheet.draft_changed.connect(_session.update_draft)
	_worksheet.hazard_requested.connect(_switch_hazard)
	_worksheet.close_requested.connect(_close_worksheet)


func _aim_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _aim_finger == -1:
			_aim_finger = event.index
		elif event.index == _aim_finger and (not event.pressed or event.canceled):
			_aim_finger = -1
	elif event is InputEventScreenDrag and event.index == _aim_finger:
		var angles: Vector2 = event.relative * LOOK_SENSITIVITY
		_camera.rotation.y -= angles.x
		_camera.rotation.x = clampf(_camera.rotation.x - angles.y, -MAX_PITCH, MAX_PITCH)
		_camera_message.text = "Center the hazard and take a photo."


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_aim_finger = -1


func _take_photo() -> void:
	_capture_ray.force_raycast_update()
	var target := _capture_ray.get_collider() as Node
	var hazard_id: StringName = &""
	if target != null and target.has_meta(&"hazard_id"):
		hazard_id = target.get_meta(&"hazard_id")
	if _session.identify_hazard(hazard_id).is_empty():
		_camera_message.text = "No hazard in the center of the view. Aim again."
		return
	_open_worksheet(_shutter)


func _open_worksheet(opener: Button) -> void:
	_worksheet_opener = opener
	_aim_finger = -1
	_camera_layer.hide()
	_worksheet.open(HotWorkCase.DATA, _session.current_draft(), identified_hazard_ids())


func _switch_hazard(hazard_id: StringName) -> void:
	var draft := _session.select_hazard(hazard_id)
	if not draft.is_empty():
		_worksheet.show_hazard(draft)


func _close_worksheet() -> void:
	_worksheet.hide()
	_camera_layer.show()
	_camera_message.text = "Center the hazard and take a photo."
	_worksheet_opener.grab_focus()


## Assessment compares these IDs with the case's expected hazards for this attempt.
func identified_hazard_ids() -> Array[StringName]:
	return _session.identified_hazard_ids()
