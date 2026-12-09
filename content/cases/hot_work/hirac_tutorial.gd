extends Node3D

const HotWorkCase := preload("res://content/cases/hot_work/hot_work_case.gd")
const HiracSession := preload("res://systems/assessment/hirac_session.gd")

var _session := HiracSession.new(HotWorkCase.DATA)
var _worksheet_opener: Button

@onready var _camera: Camera3D = $Camera3D
@onready var _hazard_anchor: Marker3D = $HazardAnchor
@onready var _marker_layer: CanvasLayer = $MarkerLayer
@onready var _marker: Button = $MarkerLayer/HazardMarker
@onready var _open_button: Button = $MarkerLayer/OpenWorksheet
@onready var _worksheet = $WorksheetLayer/HiracWorksheet


func _enter_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


func _exit_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)


func _ready() -> void:
	_camera.look_at(Vector3(0.0, 1.0, 0.0))
	get_viewport().size_changed.connect(_position_marker)
	_marker.resized.connect(_position_marker)
	_position_marker()
	_open_button.grab_focus()
	_open_button.pressed.connect(_open_worksheet.bind(_open_button))
	_marker.pressed.connect(_open_worksheet.bind(_marker, HotWorkCase.SPARK_HAZARD_ID))
	_worksheet.draft_changed.connect(_session.update_draft)
	_worksheet.hazard_requested.connect(_switch_hazard)
	_worksheet.close_requested.connect(_close_worksheet)


func _position_marker() -> void:
	var anchor_position := _camera.unproject_position(_hazard_anchor.global_position)
	_marker.position = anchor_position - _marker.size * 0.5


func _open_worksheet(opener: Button, hazard_id: StringName = &"") -> void:
	_worksheet_opener = opener
	_marker_layer.hide()
	var draft := _session.current_draft() if hazard_id.is_empty() else _session.select_hazard(hazard_id)
	_worksheet.open(HotWorkCase.DATA, draft)


func _switch_hazard(hazard_id: StringName) -> void:
	_worksheet.show_hazard(_session.select_hazard(hazard_id))


func _close_worksheet() -> void:
	_worksheet.hide()
	_marker_layer.show()
	_worksheet_opener.grab_focus()
