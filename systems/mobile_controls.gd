extends Control

signal look_dragged(amount: Vector2)
signal inspect_pressed
signal book_opened

@export var inspection_enabled := true
var reserved_controls: Array[Control] = []
var _input_enabled := true

var movement_only := false
var move_input := Vector2.ZERO
var move_finger := -1
var look_finger := -1
var last_look_position := Vector2.ZERO

@onready var base: TextureRect = $Base
@onready var knob: TextureRect = $Base/Knob
@onready var inspect_button: TextureRect = $InspectButton
@onready var feedback: Label = $Feedback
@onready var joystick_zone: Control = $JoystickZone
@onready var open_book_button: Button = $OpenBook
@onready var hazard_book = $"../BookLayer/HazardBook"

var book_is_open := false

func _ready() -> void:
	inspect_button.visible = inspection_enabled
	# Touch ownership is handled here, while actual buttons retain GUI input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in find_children("*", "Control", true, false):
		if not child is BaseButton:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for texture_rect in [base, knob, inspect_button]:
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var caption: Label = $InspectButton/Caption
	caption.anchor_left = 0.0
	caption.anchor_top = 0.53
	caption.anchor_right = 1.0
	caption.anchor_bottom = 0.85
	caption.offset_left = 0.0
	caption.offset_top = 0.0
	caption.offset_right = 0.0
	caption.offset_bottom = 0.0
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	resized.connect(_layout_controls)
	visibility_changed.connect(_reset_touches)
	_layout_controls()
	
	open_book_button.pressed.connect(hazard_book.open_book)
	hazard_book.opened.connect(_open_hazard_book)
	hazard_book.closed.connect(_close_hazard_book)
	hazard_book.hide()


func _layout_controls() -> void:
	var diameter := minf(size.x, size.y) * 0.28
	var margin := diameter * 0.22

	base.size = Vector2.ONE * diameter
	base.position = Vector2(margin, size.y - diameter - margin)
	knob.size = base.size * 0.45

	inspect_button.size = base.size * 0.72
	inspect_button.position = size - inspect_button.size - Vector2.ONE * margin

	feedback.position = Vector2(0, margin)
	feedback.size = Vector2(size.x, 40)
	_reset_touches()


func _input(event: InputEvent) -> void:
	if book_is_open or not _input_enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position

		if event.pressed and not event.canceled:
			if open_book_button.is_visible_in_tree() and open_book_button.get_rect().has_point(point):
				return
			for control in reserved_controls:
				if control.is_visible_in_tree() and control.get_global_rect().has_point(event.position):
					return
			if not movement_only and inspection_enabled and inspect_button.is_visible_in_tree() and Rect2(inspect_button.position, inspect_button.size).has_point(point):
				inspect_pressed.emit()
			elif move_finger == -1 and Rect2(base.position, base.size).has_point(point):
				move_finger = event.index
				_update_joystick(point)
			elif not movement_only and look_finger == -1 and not Rect2(joystick_zone.position, joystick_zone.size).has_point(point):
				look_finger = event.index
				last_look_position = event.position
		else:
			if event.index == move_finger:
				move_finger = -1
				_center_knob()
			if event.index == look_finger:
				look_finger = -1

	elif event is InputEventScreenDrag:
		if event.index == move_finger:
			var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			_update_joystick(point)
		elif event.index == look_finger:
			var look_delta: Vector2 = event.position - last_look_position
			last_look_position = event.position
			look_dragged.emit(look_delta)


func _update_joystick(point: Vector2) -> void:
	var center := base.position + base.size * 0.5
	var travel := (base.size.x - knob.size.x) * 0.5
	if travel <= 0.0:
		return

	var offset := (point - center).limit_length(travel)
	knob.position = (base.size - knob.size) * 0.5 + offset
	move_input = offset / travel
	if move_input.length() < 0.12:
		move_input = Vector2.ZERO


func _center_knob() -> void:
	move_input = Vector2.ZERO
	knob.position = (base.size - knob.size) * 0.5


func _reset_touches() -> void:
	move_finger = -1
	look_finger = -1
	_center_knob()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_reset_touches()


func show_feedback(message: String) -> void:
	feedback.text = message


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	_reset_touches()


func set_action_label(text: String, highlighted: bool = false) -> void:
	var caption := get_node_or_null("InspectButton/Caption") as Label
	if caption != null:
		caption.text = text
	if inspect_button != null:
		inspect_button.modulate = Color(1.0, 0.92, 0.65, 1.0) if highlighted else Color.WHITE


func _open_hazard_book() -> void:
	book_is_open = true
	_reset_touches()
	hide()
	book_opened.emit()


func handle_book_back() -> bool:
	if not book_is_open:
		return false
	hazard_book.request_back()
	# Closing the index still consumes this press.
	return true


func _close_hazard_book() -> void:
	book_is_open = false
	show()
	open_book_button.grab_focus()
