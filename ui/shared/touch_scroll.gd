extends ScrollContainer
## Mobile-friendly kinetic touch scrolling for ScrollContainer.
## Lets users drag anywhere across list items, cards, and buttons (not only the scrollbar),
## prevents Godot's built-in focus-snap and double-drag conflicts, tracks sub-pixel finger
## movement cleanly for sticky fingers, and triggers subtle Android haptic ticks.

const DRAG_DEADZONE := 12.0
const FRICTION := 6.8
const MIN_VELOCITY := 18.0
const MAX_VELOCITY := 2400.0
const VELOCITY_WINDOW_MS := 85
const STICKY_PAUSE_MS := 65
const DETENT_STEP_PX := 160.0

var _touch_index := -1
var _press_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _scrolling := false
var _started_on_slider := false
var _scroll_f := Vector2.ZERO
var _velocity := Vector2.ZERO
var _samples: Array[Dictionary] = []
var _last_move_ms := 0
var _scroll_accum := 0.0
var _edge_buzzed_v := false
var _edge_buzzed_h := false
var _drag_handled_release := false


func _ready() -> void:
	# Disable focus-jump and built-in touch-drag so they never fight our kinetic drag handler.
	# Mouse wheel and native scrollbar dragging continue to work normally.
	follow_focus = false
	scroll_deadzone = 10000
	if mouse_filter == MOUSE_FILTER_IGNORE:
		mouse_filter = MOUSE_FILTER_PASS


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_reset_touch()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _touch_index == -1 and _point_in_content_area(st.position):
				_touch_index = st.index
				_press_pos = st.position
				_last_pos = st.position
				_scroll_f = Vector2(float(scroll_horizontal), float(scroll_vertical))
				_scrolling = false
				_velocity = Vector2.ZERO
				_samples.clear()
				_last_move_ms = Time.get_ticks_msec()
				_scroll_accum = 0.0
				_edge_buzzed_v = false
				_edge_buzzed_h = false
				_started_on_slider = _is_point_on_slider(st.position)
		elif st.index == _touch_index:
			var was_scrolling := _scrolling
			_touch_index = -1
			_scrolling = false
			if was_scrolling:
				_finalize_release_velocity()
				_drag_handled_release = true
				get_viewport().set_input_as_handled()
		return

	# Swallow emulated mouse release/motion right after or during a touch-scroll.
	if _drag_handled_release and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			_drag_handled_release = false
			get_viewport().set_input_as_handled()
			return

	if _scrolling and event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != _touch_index:
			return
		var total_delta := sd.position - _press_pos
		if not _scrolling:
			if not _should_begin_scroll(total_delta):
				return
			_scrolling = true
			_last_pos = sd.position
			_scroll_f = Vector2(float(scroll_horizontal), float(scroll_vertical))
			_samples.clear()
			_last_move_ms = Time.get_ticks_msec()
			_cancel_pressed_children()
			_haptic(8)
			get_viewport().set_input_as_handled()
			return

		var step := sd.position - _last_pos
		_last_pos = sd.position
		var now_ms := Time.get_ticks_msec()
		if step.length_squared() > 0.25:
			_last_move_ms = now_ms
			_samples.append({"t": now_ms, "d": step})
			_prune_samples(now_ms)
		_apply_scroll_delta(step, true)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _scrolling or _velocity.length() < MIN_VELOCITY:
		if not _scrolling:
			_velocity = Vector2.ZERO
		return
	if not is_visible_in_tree():
		_velocity = Vector2.ZERO
		return
	var moved := _apply_scroll_delta(-_velocity * delta, false)
	var decay := exp(-FRICTION * delta)
	_velocity *= decay
	if not moved.x:
		_velocity.x = 0.0
	if not moved.y:
		_velocity.y = 0.0
	if _velocity.length() < MIN_VELOCITY:
		_velocity = Vector2.ZERO


func _prune_samples(now_ms: int) -> void:
	var cutoff := now_ms - VELOCITY_WINDOW_MS
	while not _samples.is_empty() and int(_samples[0].t) < cutoff:
		_samples.pop_front()


func _finalize_release_velocity() -> void:
	var now_ms := Time.get_ticks_msec()
	_prune_samples(now_ms)
	# If the finger paused/stuck before lifting, stop cleanly instead of jumping.
	if _samples.is_empty() or (now_ms - _last_move_ms) > STICKY_PAUSE_MS:
		_velocity = Vector2.ZERO
		return
	var total := Vector2.ZERO
	for sample in _samples:
		total += sample.d as Vector2
	var span_s := maxf(float(now_ms - int(_samples[0].t)) / 1000.0, 0.025)
	var vel := -total / span_s
	if not _can_scroll_horizontal():
		vel.x = 0.0
	if not _can_scroll_vertical():
		vel.y = 0.0
	if vel.length() > MAX_VELOCITY:
		vel = vel.normalized() * MAX_VELOCITY
	_velocity = vel if vel.length() >= MIN_VELOCITY else Vector2.ZERO


func _can_scroll_vertical() -> bool:
	if vertical_scroll_mode == SCROLL_MODE_DISABLED:
		return false
	var vbar := get_v_scroll_bar()
	return vbar != null and vbar.max_value > vbar.page + 1.0


func _can_scroll_horizontal() -> bool:
	if horizontal_scroll_mode == SCROLL_MODE_DISABLED:
		return false
	var hbar := get_h_scroll_bar()
	return hbar != null and hbar.max_value > hbar.page + 1.0


func _should_begin_scroll(total_delta: Vector2) -> bool:
	var can_v := _can_scroll_vertical()
	var can_h := _can_scroll_horizontal()
	if not can_v and not can_h:
		return false
	if _started_on_slider:
		return can_v and absf(total_delta.y) >= DRAG_DEADZONE * 1.35 and absf(total_delta.y) > absf(total_delta.x) * 1.5
	if can_v and absf(total_delta.y) >= DRAG_DEADZONE and (not can_h or absf(total_delta.y) >= absf(total_delta.x) * 0.7):
		return true
	if can_h and absf(total_delta.x) >= DRAG_DEADZONE and (not can_v or absf(total_delta.x) >= absf(total_delta.y) * 0.7):
		return true
	return false


func _apply_scroll_delta(finger_delta: Vector2, interactive: bool) -> Dictionary:
	var moved_x := false
	var moved_y := false

	if _can_scroll_vertical() and not is_zero_approx(finger_delta.y):
		var vbar := get_v_scroll_bar()
		var max_v := maxf(0.0, vbar.max_value - vbar.page)
		var prev_v := _scroll_f.y
		var next_v := clampf(prev_v - finger_delta.y, 0.0, max_v)
		_scroll_f.y = next_v
		scroll_vertical = roundi(next_v)
		var diff_v := absf(next_v - prev_v)
		moved_y = diff_v > 0.05
		if interactive:
			if moved_y:
				_edge_buzzed_v = false
				_scroll_accum += diff_v
				if _scroll_accum >= DETENT_STEP_PX:
					_scroll_accum = fmod(_scroll_accum, DETENT_STEP_PX)
					_haptic(6)
			elif not _edge_buzzed_v and (next_v <= 0.5 or next_v >= max_v - 0.5):
				_edge_buzzed_v = true
				_haptic(14)

	if _can_scroll_horizontal() and not is_zero_approx(finger_delta.x):
		var hbar := get_h_scroll_bar()
		var max_h := maxf(0.0, hbar.max_value - hbar.page)
		var prev_h := _scroll_f.x
		var next_h := clampf(prev_h - finger_delta.x, 0.0, max_h)
		_scroll_f.x = next_h
		scroll_horizontal = roundi(next_h)
		var diff_h := absf(next_h - prev_h)
		moved_x = diff_h > 0.05
		if interactive:
			if moved_x:
				_edge_buzzed_h = false
				_scroll_accum += diff_h
				if _scroll_accum >= DETENT_STEP_PX:
					_scroll_accum = fmod(_scroll_accum, DETENT_STEP_PX)
					_haptic(6)
			elif not _edge_buzzed_h and (next_h <= 0.5 or next_h >= max_h - 0.5):
				_edge_buzzed_h = true
				_haptic(14)

	return {"x": moved_x, "y": moved_y}


func _point_in_content_area(global_pos: Vector2) -> bool:
	var rect := get_global_rect()
	if not rect.has_point(global_pos):
		return false
	var vbar := get_v_scroll_bar()
	if vbar != null and vbar.visible and vbar.get_global_rect().has_point(global_pos):
		return false
	var hbar := get_h_scroll_bar()
	if hbar != null and hbar.visible and hbar.get_global_rect().has_point(global_pos):
		return false
	return true


func _is_point_on_slider(global_pos: Vector2) -> bool:
	for node in find_children("*", "Slider", true, false):
		var slider := node as Control
		if slider != null and slider.is_visible_in_tree() and slider.get_global_rect().has_point(global_pos):
			return true
	return false


func _cancel_pressed_children() -> void:
	for node in find_children("*", "BaseButton", true, false):
		var btn := node as BaseButton
		if btn == null or not btn.is_visible_in_tree():
			continue
		if btn.has_focus():
			btn.release_focus()
		if not btn.disabled and btn.get_draw_mode() == BaseButton.DRAW_PRESSED:
			btn.disabled = true
			btn.disabled = false


func _reset_touch() -> void:
	_touch_index = -1
	_scrolling = false
	_velocity = Vector2.ZERO
	_samples.clear()
	_drag_handled_release = false


func _haptic(duration_ms: int) -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(duration_ms)
