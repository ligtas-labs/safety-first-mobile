extends Control
## In-world, NON-modal real-time 3D T-PASS interface (inspired by live extinguisher training UI).
## Floats transparently over the live 3D site so the trainee sees the real burning wood planks
## and the real 3D held extinguisher twisting, pulling pin, aiming, squeezing, and sweeping foam!

signal completed
signal cancelled
signal twist_changed(progress: float)
signal pull_changed(progress: float)
signal aim_changed(norm_xy: Vector2)
signal squeeze_changed(active: bool)
signal sweep_pulse(amount: float)

const STEP_TITLES := ["Twist the pin", "Pull the pin", "Aim at the base", "Squeeze the handle", "Sweep side to side"]
const STEP_HINTS := [
	"Trace the arc clockwise",
	"Slide the pin to the left",
	"Move the crosshair into the green ring",
	"Hold to spray and keep your finger down",
	"Drag across the fire while holding to spray",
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
var _aim_pos := Vector2(0.32, 0.34)
var _sweep_pos := Vector2(0.5, 0.62)
var _last_haptic_bucket := -1
var _time := 0.0


func _ready() -> void:
	close_btn.pressed.connect(func():
		close_minigame()
		cancelled.emit()
	)
	_refresh_ui()


func open_minigame() -> void:
	_aim_finger = -1
	_sweep_edge = 0
	step = 0
	progress = 0.0
	_active = true
	_dragging = false
	_holding = false
	_aim_pos = Vector2(0.32, 0.34)
	_sweep_pos = Vector2(0.5, 0.62)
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
	squeeze_changed.emit(false)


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
	var was_dragging := _dragging
	step += 1
	progress = 0.0
	_holding = false
	_last_haptic_bucket = -1
	if step >= STEP_TITLES.size():
		_dragging = false
		squeeze_changed.emit(false)
		visible = false
		_active = false
		completed.emit()
		return
	if step == 4:
		# Keep drag & foam flowing seamlessly from Squeeze into Sweep!
		_dragging = was_dragging
		squeeze_changed.emit(true)
	else:
		_dragging = false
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
	if step == 3:
		_holding = pressed
		squeeze_changed.emit(pressed)
		if pressed:
			_haptic(30)
	elif step == 2 and pressed:
		_update_aim(pos)
	elif step == 4:
		squeeze_changed.emit(pressed)


func _handle_drag(pos: Vector2, rel: Vector2) -> void:
	if not _dragging or size.x <= 1.0 or size.y <= 1.0:
		return
	match step:
		0: # Twist curved osu! arrow right over the held 3D pin
			var center := Vector2(size.x * 0.61, size.y * 0.43)
			var dist := pos.distance_to(center)
			var radius := minf(size.x, size.y) * 0.22
			if absf(dist - radius) < radius * 0.72:
				var turn := (pos - rel - center).angle_to(pos - center)
				progress = clampf(progress + clampf(turn, 0, 0.6) / PI, 0.0, 1.0)
				twist_changed.emit(progress)
				_tick_haptic(int(progress * 6.0), 14)
				progress_bar.value = progress * 100.0
				if progress >= 1.0:
					_advance_step()
		1: # Pull pin horizontally
			if rel.x < -0.25:
				progress = clampf(progress + absf(rel.x) / (size.x * 0.28), 0.0, 1.0)
				pull_changed.emit(progress)
				_tick_haptic(int(progress * 5.0), 16)
				progress_bar.value = progress * 100.0
				if progress >= 1.0:
					_advance_step()
		2: # Aim at base of the live 3D fire (center-lower screen)
			_update_aim(pos)
		4: # Sweep side-to-side across base of fire while discharging foam!
			_sweep_pos = Vector2(clampf(pos.x / size.x, 0.14, 0.86), clampf(pos.y / size.y, 0.35, 0.78))
			aim_changed.emit(Vector2((_sweep_pos.x - 0.5) * 2.0, (_sweep_pos.y - 0.58) * 1.4))
			var edge := -1 if _sweep_pos.x < 0.39 else (1 if _sweep_pos.x > 0.61 else 0)
			if edge != 0 and edge != _sweep_edge and absf(_sweep_pos.y - 0.62) < 0.15:
				_sweep_edge = edge
				progress += 0.25
				sweep_pulse.emit(0.42)
				_tick_haptic(int(progress * 10.0), 18)
				progress_bar.value = progress * 100.0
				if progress >= 1.0:
					_advance_step()


func _update_aim(pos: Vector2) -> void:
	_aim_pos = Vector2(clampf(pos.x / size.x, 0.12, 0.88), clampf(pos.y / size.y, 0.20, 0.82))
	aim_changed.emit(Vector2((_aim_pos.x - 0.5) * 2.0, (_aim_pos.y - 0.58) * 1.6))
	var target := Vector2(0.50, 0.62)
	var dist := _aim_pos.distance_to(target)
	progress = clampf(1.0 - dist / 0.24, 0.0, 1.0)
	progress_bar.value = progress * 100.0
	if dist < 0.09:
		_advance_step()


func _draw() -> void:
	if not visible or not _active:
		return
	var w := size.x
	var h := size.y
	match step:
		0:
			# Translucent osu!-style curved Twist arrow over the live 3D extinguisher pin!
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
			# Target ring at base of live 3D fire + draggable aim crosshair!
			var tgt := Vector2(w * 0.50, h * 0.62)
			var aim := Vector2(_aim_pos.x * w, _aim_pos.y * h)
			var pulse := 1.0 + 0.12 * sin(_time * 6.0)
			draw_arc(tgt, 34.0 * pulse, 0.0, TAU, 28, Color(0.24, 0.92, 0.56, 0.92), 3.0, true)
			draw_circle(tgt, 5.0, Color(0.24, 0.92, 0.56, 0.95))
			draw_arc(aim, 22.0, 0.0, TAU, 24, Color(1.0, 0.80, 0.16, 0.98), 3.0, true)
			draw_line(aim + Vector2(-28, 0), aim + Vector2(28, 0), Color(1.0, 0.80, 0.16, 0.95), 2.0)
			draw_line(aim + Vector2(0, -28), aim + Vector2(0, 28), Color(1.0, 0.80, 0.16, 0.95), 2.0)
		3:
			# Translucent pulsing Squeeze handle hold ring over right side!
			var c := Vector2(w * 0.68, h * 0.52)
			var rad := 44.0
			draw_circle(c, rad, Color(0.95, 0.34, 0.08, 0.52 if _holding else 0.30))
			draw_arc(c, rad, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(1.0, 0.82, 0.18, 0.98), 7.0, true)
			draw_arc(c, rad + 6.0, 0.0, TAU, 28, Color(1, 1, 1, 0.55), 2.0, true)
		4:
			# Side-to-side sweep guide right across the base of the real 3D flames!
			var p0 := Vector2(w * 0.24, h * 0.62)
			var p1 := Vector2(w * 0.76, h * 0.62)
			draw_line(p0, p1, Color(0.86, 0.96, 1.0, 0.35), 14.0, true)
			draw_colored_polygon(PackedVector2Array([p0 + Vector2(-16, 0), p0 + Vector2(6, -12), p0 + Vector2(6, 12)]), Color(0.55, 0.92, 1.0, 0.9))
			draw_colored_polygon(PackedVector2Array([p1 + Vector2(16, 0), p1 + Vector2(-6, -12), p1 + Vector2(-6, 12)]), Color(0.55, 0.92, 1.0, 0.9))
			var sp := Vector2(_sweep_pos.x * w, _sweep_pos.y * h)
			draw_circle(sp, 18.0, Color(0.92, 0.98, 1.0, 0.88))
			draw_arc(sp, 26.0, 0.0, TAU, 24, Color(0.45, 0.90, 1.0, 0.95), 2.5, true)
