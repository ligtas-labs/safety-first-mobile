extends CanvasLayer

signal capture_requested
signal worksheet_requested(opener: Button)
signal reassessment_requested(opener: Button)
signal submit_requested(opener: Button)
signal camera_selected(equipped: bool)
signal documents_requested
signal extinguisher_selected(equipped: bool)

const ACTIVE_WORKSHEET_ICON = preload("res://ui/shared/hirac/worksheet_active_1011288.png")
const SUBMITTED_WORKSHEET_ICON = preload("res://ui/shared/hirac/worksheet_submitted_9208045.png")

@export var portrait_lift: float
@export var ready_shutter_style: StyleBox
@export var ready_aim_color := Color(0.3, 0.9, 0.45, 1)
@export var neutral_aim_color := Color(1, 0.89, 0.63, 1)

var camera_equipped := false
var extinguisher_equipped := false
var _hazard_in_frame := false
var _neutral_shutter_style: StyleBox

@onready var capture_button: Button = $TakePhoto
@onready var _worksheet_button: Button = $ItemSelector/OpenWorksheet
@onready var _reassessment_button: Button = $ItemSelector/OpenReassessment
@onready var _submit_button: Button = $SubmitAssessment
@onready var _empty_slot: Button = $ItemSelector/EmptyHands
@onready var _camera_slot: Button = $ItemSelector/Camera
@onready var _documents_slot: Button = $ItemSelector/Documents
@onready var _extinguisher_slot: Button = $ItemSelector/Extinguisher
@onready var _bottom_margin: float = -$ItemSelector.offset_bottom
@onready var _buttons: Array[Button] = [
	capture_button, _worksheet_button, _reassessment_button, _submit_button, _empty_slot, _camera_slot, _documents_slot, _extinguisher_slot, $PreviousResult,
]


func _ready() -> void:
	get_viewport().size_changed.connect(_position_items)
	_position_items()
	$CapturePreview.hide()
	$CapturePreview/Flash.color = Color.WHITE
	_neutral_shutter_style = capture_button.get_theme_stylebox("normal")
	_empty_slot.pressed.connect(func(): _select_tool(&"hands"))
	_camera_slot.pressed.connect(func(): _select_tool(&"camera"))
	_documents_slot.pressed.connect(func(): documents_requested.emit())
	_extinguisher_slot.pressed.connect(func(): _select_tool(&"extinguisher"))
	capture_button.pressed.connect(func() -> void:
		if camera_equipped and not capture_button.disabled:
			capture_requested.emit()
	)
	_worksheet_button.pressed.connect(func() -> void: worksheet_requested.emit(_worksheet_button))
	_reassessment_button.pressed.connect(func() -> void: reassessment_requested.emit(_reassessment_button))
	_submit_button.pressed.connect(func() -> void: submit_requested.emit(_submit_button))
	_select_tool(&"hands")
	_empty_slot.grab_focus()


func _position_items() -> void:
	if not is_inside_tree(): return
	var viewport_size := get_viewport().get_visible_rect().size
	var lift := portrait_lift if viewport_size.x < viewport_size.y else 0.0
	$ItemSelector.position.y = viewport_size.y - _bottom_margin - $ItemSelector.size.y - lift


func restore_focus(opener: Button) -> void:
	if is_instance_valid(opener) and opener.is_visible_in_tree() and not opener.disabled:
		opener.grab_focus()
	else:
		_worksheet_button.grab_focus()


func set_assessment_available(available: bool, result_available := false) -> void:
	_submit_button.disabled = not available and not result_available
	_submit_button.text = "Results" if result_available else "Submit"
	_submit_button.tooltip_text = "Review assessment result" if result_available else "Submit assessment"
	_submit_button.accessibility_name = _submit_button.tooltip_text
	capture_button.disabled = not available
	if not available:
		set_hazard_in_frame(false)
	reset_message()


func set_reassessment_available(available: bool) -> void:
	_reassessment_button.visible = available
	_worksheet_button.get_node("Icon").texture = SUBMITTED_WORKSHEET_ICON if available else ACTIVE_WORKSHEET_ICON


func reserved_controls() -> Array[Control]:
	var controls: Array[Control] = [$CapturePreview]
	controls.append_array(_buttons)
	return controls


## Animate the case's authored photo; never read pixels from the game viewport.
func play_capture(photo: Texture2D) -> void:
	get_node("/root/AudioManager").cue("shutter")
	var preview: Control = $CapturePreview
	var frame: Control = $CapturePreview/PhotoFrame
	var flash: ColorRect = $CapturePreview/Flash
	var previous: Dictionary[Button, bool] = {}
	$CapturePreview/PhotoFrame/Photo.texture = photo
	for button in _buttons:
		previous[button] = button.disabled
		button.disabled = true
	frame.pivot_offset = frame.size / 2.0
	frame.scale = Vector2(1.08, 1.08)
	frame.modulate.a = 0.0
	flash.modulate.a = 1.0
	preview.show()
	var tween := create_tween()
	tween.tween_property(flash, "modulate:a", 0.0, 0.16)
	tween.parallel().tween_property(frame, "modulate:a", 1.0, 0.16)
	tween.parallel().tween_property(frame, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.5)
	tween.tween_property(frame, "modulate:a", 0.0, 0.15)
	await tween.finished
	preview.hide()
	for button in _buttons:
		button.disabled = previous[button]


func show_message(message: String) -> void:
	$CameraMessage.text = message


func reset_message() -> void:
	if capture_button.disabled:
		show_message("Assessments submitted. Open a worksheet to review.")
		return
	show_message("Hazard in frame." if _hazard_in_frame else "Center the hazard and take a photo.")


func set_hazard_in_frame(in_frame: bool) -> void:
	if _hazard_in_frame == in_frame:
		return
	_hazard_in_frame = in_frame
	var style := ready_shutter_style if in_frame else _neutral_shutter_style
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		capture_button.add_theme_stylebox_override(state, style)
	for mark: ColorRect in $Reticle.get_children():
		mark.color = ready_aim_color if in_frame else neutral_aim_color
	reset_message()


func set_documents_unlocked(unlocked: bool) -> void:
	if _documents_slot != null:
		_documents_slot.visible = unlocked


func set_extinguisher_unlocked(unlocked: bool, auto_equip: bool = false) -> void:
	if _extinguisher_slot != null:
		_extinguisher_slot.visible = unlocked
	if not unlocked and extinguisher_equipped:
		_select_tool(&"hands")
	elif unlocked and auto_equip:
		_select_tool(&"extinguisher")


func _select_camera(equipped: bool) -> void:
	_select_tool(&"camera" if equipped else &"hands")


func _select_tool(tool_id: StringName) -> void:
	camera_equipped = tool_id == &"camera"
	extinguisher_equipped = tool_id == &"extinguisher"
	set_hazard_in_frame(false)
	_empty_slot.set_pressed_no_signal(tool_id == &"hands")
	_camera_slot.set_pressed_no_signal(camera_equipped)
	_extinguisher_slot.set_pressed_no_signal(extinguisher_equipped)
	for control: CanvasItem in [$Reticle, capture_button, $ShutterLabel, $Title, $CameraMessage]:
		control.visible = camera_equipped
	reset_message()
	camera_selected.emit(camera_equipped)
	extinguisher_selected.emit(extinguisher_equipped)
