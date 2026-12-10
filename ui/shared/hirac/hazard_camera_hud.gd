extends CanvasLayer

signal capture_requested
signal worksheet_requested(opener: Button)
signal camera_selected(equipped: bool)

@export var ready_shutter_style: StyleBox
@export var ready_aim_color := Color(0.3, 0.9, 0.45, 1)
@export var neutral_aim_color := Color(1, 0.89, 0.63, 1)

var camera_equipped := false
var _hazard_in_frame := false
var _neutral_shutter_style: StyleBox

@onready var capture_button: Button = $TakePhoto
@onready var _worksheet_button: Button = $OpenWorksheet
@onready var _empty_slot: Button = $ItemSelector/EmptyHands
@onready var _camera_slot: Button = $ItemSelector/Camera


func _ready() -> void:
	$CapturePreview.hide()
	$CapturePreview/Flash.color = Color.WHITE
	_neutral_shutter_style = capture_button.get_theme_stylebox("normal")
	_empty_slot.pressed.connect(_select_camera.bind(false))
	_camera_slot.pressed.connect(_select_camera.bind(true))
	capture_button.pressed.connect(func() -> void:
		if camera_equipped:
			capture_requested.emit()
	)
	_worksheet_button.pressed.connect(func() -> void: worksheet_requested.emit(_worksheet_button))
	_select_camera(false)
	_empty_slot.grab_focus()


func reserved_controls() -> Array[Control]:
	return [capture_button, _worksheet_button, _empty_slot, _camera_slot, $CapturePreview]


## Animate the case's authored photo; never read pixels from the game viewport.
func play_capture(photo: Texture2D) -> void:
	var preview: Control = $CapturePreview
	var frame: Control = $CapturePreview/PhotoFrame
	var flash: ColorRect = $CapturePreview/Flash
	$CapturePreview/PhotoFrame/Photo.texture = photo
	for button: Button in [capture_button, _worksheet_button, _empty_slot, _camera_slot]:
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
	for button: Button in [capture_button, _worksheet_button, _empty_slot, _camera_slot]:
		button.disabled = false


func show_message(message: String) -> void:
	$CameraMessage.text = message


func reset_message() -> void:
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


func _select_camera(equipped: bool) -> void:
	camera_equipped = equipped
	set_hazard_in_frame(false)
	_empty_slot.set_pressed_no_signal(not equipped)
	_camera_slot.set_pressed_no_signal(equipped)
	for control: CanvasItem in [$Reticle, capture_button, $ShutterLabel, $Title, $CameraMessage]:
		control.visible = equipped
	reset_message()
	camera_selected.emit(equipped)
