extends Control
## Projects the nozzle and fire onto the same touch surface as the movement stick.

signal completed
signal cancelled
signal squeeze_changed(active: bool)

const FireSource = preload("res://content/shared/hazards/weather/fire_source.gd")
const Extinguisher = preload("res://content/shared/construction/held_extinguisher.gd")
const STEP_TITLES := ["Twist the pin", "Pull the pin", "Aim at the base", "Squeeze the handle", "Sweep side to side"]
const STEP_HINTS := [
	"Trace the arc clockwise",
	"Slide the pin to the left",
	"Drag the hose tip to the green ring",
	"Press and hold to spray",
	"Keep holding and sweep across the base",
]

var joystick: Control
var _aim_finger := -1
var _sweep_edge := 0

@onready var step_pills: HBoxContainer = $TopBar/StepPills
@onready var close_btn: Button = $TopBar/CloseBtn
@onready var step_title: Label = $BottomHint/Stack/StepTitle
@onready var step_hint: Label = $BottomHint/Stack/StepHint
@onready var progress_bar: ProgressBar = $BottomHint/Stack/Progress

var step := 0
var progress := 0.0
var _active := false
var _dragging := false
var _holding := false
var _fire: FireSource
var _held: Extinguisher
var _cursor := Vector2.ZERO
var _drag_offset := Vector2.ZERO
var _start_heat := 0.0
var _on_base := false
var _last_haptic_bucket := -1
var _time := 0.0


func _ready() -> void:
	close_btn.pressed.connect(func():
		close_minigame()
		cancelled.emit()
	)
	_refresh_ui()


func open_minigame(fire: FireSource, held: Extinguisher) -> void:
	_fire = fire
	_held = held
	_held.reset_pose()
	_on_base = false
	_aim_finger = -1
	_sweep_edge = 0
	step = 0
	progress = 0.0
	_active = true
	_dragging = false
	_holding = false
	_last_haptic_bucket = -1
	visible = true
	_refresh_ui()
	queue_redraw()


func close_minigame() -> void:
	_aim_finger = -1
	visible = false
	_active = false
	_dragging = false
	_holding = false
	if _held:
		_set_spray(false)
	_held = null
	_fire = null


func _set_spray(active: bool) -> void:
	_held.set_squeezing(active)
	squeeze_changed.emit(active)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _active:
		_aim_finger = -1
		_handle_press(false, Vector2.ZERO)


func _haptic(ms: int) -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(ms)


func _tick_haptic(bucket: int, ms: int = 16) -> void:
	if bucket != _last_haptic_bucket:
		_last_haptic_bucket = bucket
		_haptic(ms)


func _advance_step() -> void:
	_haptic(45)
	step += 1
	progress = 0.0
	_holding = false
	_last_haptic_bucket = -1
	if step >= STEP_TITLES.size():
		close_minigame()
		completed.emit()
		return
	if step == 4:
		_start_heat = _fire.intensity
		_on_base = true
	else:
		_dragging = false
		if step == 2:
			_cursor = size * Vector2(0.4, 0.4)
			_aim_hose()
		if step == 3:
			_cursor = _target()
			_aim_hose()
	_refresh_ui()
	queue_redraw()


func _refresh_ui() -> void:
	if not is_node_ready():
		return
	var idx := clampi(step, 0, STEP_TITLES.size() - 1)
	step_title.text = STEP_TITLES[idx]
	step_hint.text = STEP_HINTS[idx]
	progress_bar.value = progress * 100.0
	for i in step_pills.get_child_count():
		var pill := step_pills.get_child(i) as PanelContainer
		var lbl := pill.get_child(0) as Label
		var sb := pill.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if i < step:
			sb.bg_color = Color(0.10, 0.56, 0.32, 0.95)
			sb.border_color = Color(0.42, 0.96, 0.64, 1.0)
			lbl.add_theme_color_override("font_color", Color(0.96, 1.0, 0.97, 1.0))
		elif i == step:
			sb.bg_color = Color(0.92, 0.24, 0.10, 0.98)
			sb.border_color = Color(1.0, 0.84, 0.24, 1.0)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92, 1.0))
		else:
			sb.bg_color = Color(0.18, 0.07, 0.07, 0.82)
			sb.border_color = Color(0.52, 0.22, 0.20, 0.72)
			lbl.add_theme_color_override("font_color", Color(0.84, 0.72, 0.70, 0.9))
		pill.add_theme_stylebox_override("panel", sb)


func _process(delta: float) -> void:
	if not visible or not _active:
		return
	_time += delta
	if step >= 2:
		if step == 3:
			_cursor = _target()
		if step == 4:
			progress = clampf(1.0 - _fire.intensity / _start_heat, 0.0, 1.0)
			progress_bar.value = progress * 100.0
		_aim_hose()
	if step == 3 and _holding:
		progress = minf(1.0, progress + delta * 1.6)
		_tick_haptic(int(progress * 8.0), 22)
		progress_bar.value = progress * 100.0
		if progress >= 1.0:
			_advance_step()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	# Avoid double-counting emulated touch/mouse pairs when emulate_touch_from_mouse is enabled.
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and not st.canceled:
			if _aim_finger >= 0 or (joystick and joystick.get_global_rect().has_point(st.position + global_position)):
				return
			_aim_finger = st.index
		elif st.index == _aim_finger:
			_aim_finger = -1
		else:
			return
		_handle_press(st.pressed and not st.canceled, st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != _aim_finger or not _dragging:
			return
		_handle_drag(sd.position, sd.relative)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_press(mb.pressed, mb.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_handle_drag(mm.position, mm.relative)
		accept_event()


func _handle_press(pressed: bool, pos: Vector2) -> void:
	_dragging = pressed
	if step == 2 and pressed:
		_dragging = pos.distance_to(_tip()) <= maxf(36.0, size.y * 0.095)
	elif step == 3:
		_holding = pressed
		_drag_offset = _target() - pos
		_set_spray(pressed)
		if pressed:
			_haptic(30)
		else:
			progress = 0.0
			progress_bar.value = 0
	elif step == 4:
		_set_spray(pressed)
		if pressed:
			_drag_offset = Vector2.ZERO if absf(pos.y - _target().y) <= _radius() else _cursor - pos
		else:
			_on_base = false


func _handle_drag(pos: Vector2, rel: Vector2) -> void:
	if not _dragging or size.x <= 1.0 or size.y <= 1.0:
		return
	match step:
		0: # Twist the pin
			var center := Vector2(size.x * 0.61, size.y * 0.43)
			var dist := pos.distance_to(center)
			var radius := minf(size.x, size.y) * 0.22
			if absf(dist - radius) < radius * 0.72:
				var turn := (pos - rel - center).angle_to(pos - center)
				progress = clampf(progress + clampf(turn, 0, 0.6) / PI, 0.0, 1.0)
				_held.set_twist_progress(progress)
				_tick_haptic(int(progress * 6.0), 14)
				progress_bar.value = progress * 100.0
				if progress >= 1.0:
					_advance_step()
		1: # Pull pin horizontally
			if rel.x < -0.25:
				progress = clampf(progress + absf(rel.x) / (size.x * 0.28), 0.0, 1.0)
				_held.set_pull_progress(progress)
				_tick_haptic(int(progress * 5.0), 16)
				progress_bar.value = progress * 100.0
				if progress >= 1.0:
					_advance_step()
		2:
			_cursor = pos
			_aim_hose()
			var distance := pos.distance_to(_target())
			progress_bar.value = 100.0 * clampf(1.0 - distance / (size.y * 0.5), 0.0, 1.0)
			if distance <= _radius():
				_advance_step()
		3:
			_drag_offset = _target() - pos
		4:
			# Allow a horizontal stroke from the lever or direct control on the guide.
			if absf(pos.y - _target().y) <= _radius() and absf(_drag_offset.y) > _radius():
				_drag_offset = Vector2.ZERO
			_cursor = (pos + _drag_offset).clamp(Vector2.ZERO, size)
			_aim_hose()
			_sweep()


func _project(point: Vector3) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * _held.camera.unproject_position(point)


func _tip() -> Vector2:
	return _project(_held.foam_particles.global_position)


func _target() -> Vector2:
	return _project(_fire.flames_root.global_position)


func _width() -> float:
	var edge := _fire.flames_root.global_position + _held.camera.global_basis.x * 0.42
	return _target().distance_to(_project(edge))


func _radius() -> float:
	return clampf(_width() * 0.7, 19.0, size.y * 0.09)


func _aim_hose() -> void:
	var depth := -_held.camera.to_local(_fire.flames_root.global_position).z
	_held.aim_at(_held.camera.project_position(get_global_transform_with_canvas() * _cursor, depth))


func _sweep() -> void:
	var offset := _cursor - _target()
	var half_width := _width()
	if absf(offset.y) > _radius():
		_on_base = false
		return
	if absf(offset.x) <= half_width * 0.5:
		_on_base = true
	if not _on_base or absf(offset.x) < half_width:
		return
	var edge := 1 if offset.x > 0.0 else -1
	if edge == _sweep_edge:
		return
	_sweep_edge = edge
	_haptic(18)
	if _fire.apply_extinguish(0.42):
		_advance_step()


func _draw() -> void:
	if not visible or not _active:
		return
	var w := size.x
	var h := size.y
	match step:
		0:
			var c := Vector2(w * 0.61, h * 0.43)
			var rad := minf(w, h) * 0.22
			var start_a := -PI * 0.85
			var end_a := PI * 0.35
			draw_arc(c, rad, start_a, end_a, 32, Color(1, 1, 1, 0.35), 14.0, true)
			var cur_a := lerpf(start_a, end_a, progress)
			draw_arc(c, rad, start_a, cur_a, 28, Color(1.0, 0.78, 0.12, 0.95), 12.0, true)
			var ball := c + Vector2(cos(cur_a), sin(cur_a)) * rad
			var pulse := 1.0 + 0.22 * sin(_time * 7.0)
			draw_circle(ball, 15.0, Color(1.0, 0.78, 0.12, 1.0))
			draw_arc(ball, 20.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.94, 0.62, 0.9), 2.5, true)
			var tip := c + Vector2(cos(end_a), sin(end_a)) * rad
			draw_circle(tip, 8.0, Color(0.24, 0.90, 0.56, 0.95))
		1:
			# Horizontal Pull Pin arrow
			var p0 := Vector2(w * 0.64, h * 0.50)
			var p1 := Vector2(w * 0.28, h * 0.50)
			draw_line(p0, p1, Color(1, 1, 1, 0.35), 14.0, true)
			var cur := p0.lerp(p1, progress)
			draw_line(p0, cur, Color(1.0, 0.78, 0.12, 0.95), 12.0, true)
			draw_colored_polygon(PackedVector2Array([p1 + Vector2(-18, 0), p1 + Vector2(6, -13), p1 + Vector2(6, 13)]), Color(0.24, 0.90, 0.56, 0.95))
			draw_circle(cur, 15.0, Color(1.0, 0.78, 0.12, 1.0))
		2:
			var tip := _tip()
			var target := _target()
			var gold := Color("ffcb35")
			var green := Color("43ee99")
			var pulse := 1.0 + 0.08 * sin(_time * 6.0)
			draw_arc(target, _radius(), 0, TAU, 36, green, 3.0, true)
			draw_circle(target, 4.0, green)
			var end := _cursor if _dragging else target
			draw_dashed_line(tip, end, Color(1, 0.9, 0.5, 0.94), 2.5, 7.0)
			draw_arc(tip, 23.0 * pulse, 0, TAU, 32, gold, 3.0, true)
			if _dragging:
				draw_circle(_cursor, 7.0, gold)
		3:
			var c := _project(_held.top_lever.global_position)
			var rad := 44.0
			draw_circle(c, rad, Color(0.95, 0.34, 0.08, 0.52 if _holding else 0.30))
			draw_arc(c, rad, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(1.0, 0.82, 0.18, 0.98), 7.0, true)
			draw_arc(c, rad + 6.0, 0.0, TAU, 28, Color(1, 1, 1, 0.55), 2.0, true)
		4:
			var p0 := _target() - Vector2.RIGHT * _width()
			var p1 := _target() + Vector2.RIGHT * _width()
			draw_line(p0, p1, Color(0.86, 0.96, 1.0, 0.35), 14.0, true)
			draw_colored_polygon(PackedVector2Array([p0 + Vector2(-16, 0), p0 + Vector2(6, -12), p0 + Vector2(6, 12)]), Color(0.55, 0.92, 1.0, 0.9))
			draw_colored_polygon(PackedVector2Array([p1 + Vector2(16, 0), p1 + Vector2(-6, -12), p1 + Vector2(-6, 12)]), Color(0.55, 0.92, 1.0, 0.9))
			draw_circle(_cursor, 5.0, Color.WHITE)
			draw_arc(_cursor, 12.0, 0, TAU, 24, Color("79e8ff"), 2.5, true)
