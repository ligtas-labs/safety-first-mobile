extends SubViewportContainer

const Appearance := preload("res://systems/characters/character_appearance.gd")
const Variation := preload("res://systems/characters/character_variation.gd")

signal item_rotated(piece: StringName, orientation: Basis)
signal inspected_changed(piece: StringName, closeup: bool)

const ITEMS: Array[StringName] = [
	&"Helmet",
	&"Boots",
	&"Vest",
	&"Gloves",
	&"Glasses",
	&"Earplugs",
	&"Mask",
	&"Harness",
]

const LABELS := {
	&"Helmet": "Hard hat",
	&"Boots": "Safety boots",
	&"Vest": "Hi-vis vest",
	&"Gloves": "Gloves",
	&"Glasses": "Safety glasses",
	&"Earplugs": "Ear protection",
	&"Mask": "Respirator",
	&"Harness": "Harness",
}

const DESCRIPTIONS := {
	&"Helmet": "Check shell, brim, and suspension",
	&"Boots": "Check tread and ankle support",
	&"Vest": "Keep fastened and visible",
	&"Gloves": "Inspect cuffs and coated palms",
	&"Glasses": "Check wraparound lens and temples",
	&"Earplugs": "Check cups and headband seal",
	&"Mask": "Inspect facepiece seal and straps",
	&"Harness": "Check D-ring, buckles, and webbing",
}

const DEFAULT_VISITOR_YAW := -22.0
const DEFAULT_CLOSEUP_YAW := -24.0
const DEFAULT_CLOSEUP_PITCH := -12.0
const DEFAULT_CLOSEUP_DISTANCE := 1.09
const MIN_CLOSEUP_DISTANCE := 0.52
const MAX_CLOSEUP_DISTANCE := 1.45
const DEFAULT_FULL_SIZE := 1.98
const MIN_FULL_SIZE := 1.15
const MAX_FULL_SIZE := 2.35

@onready var stage: SubViewport = $Stage
@onready var camera: Camera3D = $Stage/Camera
@onready var visitor: Node3D = $Stage/Visitor
@onready var closeup_root: Node3D = $Stage/Closeup
@onready var closeup_pivot: Node3D = $Stage/Closeup/Pivot

@export var portrait_only := false
var closeup_active := false
var inspected_piece: StringName = &"Helmet"

var _dragging := false
var _touches: Dictionary = {}
var _prev_pinch_dist := 0.0
var _haptic_zoom_accum := 0.0
var _visitor_yaw := DEFAULT_VISITOR_YAW
var _closeup_yaw := DEFAULT_CLOSEUP_YAW
var _closeup_pitch := DEFAULT_CLOSEUP_PITCH
var _closeup_distance := DEFAULT_CLOSEUP_DISTANCE
var _full_size := DEFAULT_FULL_SIZE


func _ready() -> void:
	stretch_shrink = 1
	resized.connect(refresh_viewport, CONNECT_DEFERRED)
	apply_uniform(0)
	for piece in ITEMS:
		set_piece_equipped(piece, false)
	visibility_changed.connect(refresh_viewport)
	_apply_view()


func apply_uniform(seed_value: int) -> void:
	var profile := Variation.generate("Visitor", seed_value, "locker")
	profile.skin_tone = get_node("/root/SettingsManager").skin_tone_color()
	profile.gloves = visitor.get_node("Gloves").visible
	profile.boots = visitor.get_node("Boots").visible
	Appearance.apply_profile(visitor, profile)
	visitor.get_node("AnimationPlayer").play("Survey")
	refresh_viewport()


func set_piece_equipped(piece: StringName, enabled: bool) -> void:
	if ITEMS.has(piece):
		Appearance.set_gear(visitor, piece, enabled)
		var mounted: bool = visitor.get_node("Helmet").visible
		closeup_pivot.get_node("Earplugs/Model").visible = not mounted
		closeup_pivot.get_node("Earplugs/Mounted").visible = mounted
	refresh_viewport()


func set_inspected_piece(piece: StringName) -> void:
	if not ITEMS.has(piece):
		return
	inspected_piece = piece
	_closeup_yaw = DEFAULT_CLOSEUP_YAW
	_closeup_pitch = DEFAULT_CLOSEUP_PITCH
	_closeup_distance = DEFAULT_CLOSEUP_DISTANCE
	_apply_view()
	inspected_changed.emit(inspected_piece, closeup_active)


func set_closeup_mode(enabled: bool) -> void:
	closeup_active = enabled
	if enabled:
		_closeup_yaw = DEFAULT_CLOSEUP_YAW
		_closeup_pitch = DEFAULT_CLOSEUP_PITCH
		_closeup_distance = DEFAULT_CLOSEUP_DISTANCE
	else:
		_visitor_yaw = DEFAULT_VISITOR_YAW
		_full_size = DEFAULT_FULL_SIZE
	_apply_view()
	inspected_changed.emit(inspected_piece, closeup_active)


func step_item(delta: int) -> void:
	var idx := ITEMS.find(inspected_piece)
	if idx < 0:
		idx = 0
	var next_idx := posmod(idx + delta, ITEMS.size())
	set_inspected_piece(ITEMS[next_idx])


func adjust_zoom(delta: float) -> void:
	# Full avatar view is rotate-only to prevent mobile lag; zoom applies only to selected PPE close-up.
	if not closeup_active:
		return
	var prev_val: float = _closeup_distance
	_closeup_distance = clampf(_closeup_distance - delta * 0.14, MIN_CLOSEUP_DISTANCE, MAX_CLOSEUP_DISTANCE)
	_haptic_zoom_accum += absf(_closeup_distance - prev_val)
	if _haptic_zoom_accum >= 0.075:
		_haptic_zoom_accum = 0.0
		if OS.has_feature("android") or OS.has_feature("ios"):
			Input.vibrate_handheld(10)
	_apply_view()


func caption_text() -> String:
	if not closeup_active:
		return LABELS.get(inspected_piece, str(inspected_piece))
	if inspected_piece == &"Earplugs" and visitor.get_node("Helmet").visible:
		return "Check ear cups and helmet clips"
	return DESCRIPTIONS.get(inspected_piece, "")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if closeup_active and _touches.size() == 2:
			var pts: Array = _touches.values()
			_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_prev_pinch_dist = 0.0
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if closeup_active and _touches.size() >= 2:
			var pts: Array = _touches.values()
			var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _prev_pinch_dist > 1.0:
				var delta_px: float = dist - _prev_pinch_dist
				adjust_zoom(delta_px * 0.015)
			_prev_pinch_dist = dist
		elif _touches.size() <= 1:
			_rotate_by(sd.relative)
		accept_event()
	elif event is InputEventMagnifyGesture:
		if closeup_active:
			var mg := event as InputEventMagnifyGesture
			adjust_zoom((mg.factor - 1.0) * 6.0)
		accept_event()
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			accept_event()
		elif closeup_active and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			adjust_zoom(1.0)
			accept_event()
		elif closeup_active and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust_zoom(-1.0)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var mm := event as InputEventMouseMotion
		_rotate_by(mm.relative)
		accept_event()


func _rotate_by(delta: Vector2) -> void:
	if closeup_active:
		_closeup_yaw = wrapf(_closeup_yaw + delta.x * 0.65, -180.0, 180.0)
		_closeup_pitch = clampf(_closeup_pitch + delta.y * 0.55, -65.0, 65.0)
	else:
		_visitor_yaw = wrapf(_visitor_yaw + delta.x * 0.65, -180.0, 180.0)
	_apply_view()
	if closeup_active: item_rotated.emit(inspected_piece, closeup_pivot.basis)


func _apply_view() -> void:
	if not is_node_ready():
		return
	visitor.visible = not closeup_active
	closeup_root.visible = closeup_active
	visitor.rotation_degrees = Vector3(0.0, _visitor_yaw, 0.0)
	closeup_pivot.rotation_degrees = Vector3(_closeup_pitch, _closeup_yaw, 0.0)
	for child in closeup_pivot.get_children():
		child.visible = child.name == String(inspected_piece)
	if closeup_active:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 34.0
		camera.position = Vector3(0.0, 0.02, _closeup_distance)
		camera.rotation_degrees = Vector3.ZERO
	else:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = _full_size
		camera.position = Vector3(0.0, 0.9, 3.0)
		camera.rotation_degrees = Vector3.ZERO
	refresh_viewport()


func refresh_viewport() -> void:
	if not is_node_ready():
		return
	var active := is_visible_in_tree() and not closeup_active and not portrait_only
	visitor.get_node("AnimationPlayer").active = active
	stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_ONCE
