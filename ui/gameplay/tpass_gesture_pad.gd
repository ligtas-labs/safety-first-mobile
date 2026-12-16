extends Control
## Interactive osu!-style touch & haptic gesture canvas for the 5-step T-PASS
## fire extinguisher minigame: Twist -> Pull -> Aim -> Squeeze -> Sweep.

signal step_progressed(step_index: int, ratio: float)
signal step_completed(step_index: int)

var step := 0
var progress := 0.0
var _active_drag := false
var _pointer_pos := Vector2.ZERO
var _last_angle := 0.0
var _twist_accum := 0.0
var _sweep_last_x := 0.0
var _sweep_dir := 0
var _haptic_accum := 0.0
var _time := 0.0
var _aim_pos := Vector2(0.75, 0.35)


func reset_step(new_step: int) -> void:
	step = new_step
	progress = 0.0
	_active_drag = false
	_twist_accum = 0.0
	_sweep_dir = 0
	_haptic_accum = 0.0
	_aim_pos = Vector2(0.76, 0.32)
	queue_redraw()


func _vibrate(ms: int) -> void:
	if OS.has_feature("android"):
		Input.vibrate_handheld(ms)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if step == 3 and _active_drag:
		# SQUEEZE: hold pressure until 100%
		progress = minf(1.0, progress + delta * 0.72)
		_haptic_accum += delta
		if _haptic_accum >= 0.14:
			_haptic_accum = 0.0
			_vibrate(25)
		step_progressed.emit(step, progress)
		if progress >= 1.0:
			_active_drag = false
			_vibrate(60)
			step_completed.emit(step)
	elif step == 2 and _active_drag:
		var base_target := Vector2(size.x * 0.5, size.y * 0.74)
		if _pointer_pos.distance_to(base_target) <= 52.0:
			progress = minf(1.0, progress + delta * 1.15)
			_haptic_accum += delta
			if _haptic_accum >= 0.16:
				_haptic_accum = 0.0
				_vibrate(18)
			step_progressed.emit(step, progress)
			if progress >= 1.0:
				_active_drag = false
				_vibrate(55)
				step_completed.emit(step)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_active_drag = true
			_pointer_pos = event.position
			var c := size * 0.5
			_last_angle = (_pointer_pos - c).angle()
			_sweep_last_x = _pointer_pos.x
			if step == 3:
				_vibrate(22)
		else:
			_active_drag = false
		accept_event()
		queue_redraw()
		return

	if event is InputEventMouseMotion and _active_drag:
		_pointer_pos = event.position
		match step:
			0:
				# T - TWIST: trace circular osu!-style curved arrow around pin center
				var c := Vector2(size.x * 0.5, size.y * 0.52)
				var ang := (_pointer_pos - c).angle()
				var diff := wrapf(ang - _last_angle, -PI, PI)
				_last_angle = ang
				if absf(diff) > 0.01 and absf(diff) < 1.2:
					_twist_accum += absf(diff)
					var next_p := clampf(_twist_accum / (PI * 1.15), 0.0, 1.0)
					if int(next_p * 6.0) > int(progress * 6.0):
						_vibrate(16)
					progress = next_p
					step_progressed.emit(step, progress)
					if progress >= 1.0:
						_active_drag = false
						_vibrate(65)
						step_completed.emit(step)
			1:
				# P - PULL: drag finger horizontally along osu!-style straight pull slider
				var start_x := size.x * 0.22
				var end_x := size.x * 0.78
				var next_p := clampf((_pointer_pos.x - start_x) / maxf(end_x - start_x, 1.0), 0.0, 1.0)
				if next_p > progress:
					if int(next_p * 5.0) > int(progress * 5.0):
						_vibrate(18)
					progress = next_p
					step_progressed.emit(step, progress)
					if progress >= 1.0:
						_active_drag = false
						_vibrate(70)
						step_completed.emit(step)
			2:
				# A - AIM: drag reticle to base of fire
				_aim_pos = Vector2(clampf(_pointer_pos.x / maxf(size.x, 1.0), 0.08, 0.92), clampf(_pointer_pos.y / maxf(size.y, 1.0), 0.12, 0.90))
			4:
				# S - SWEEP: sweep back and forth across base of fire
				var dx := _pointer_pos.x - _sweep_last_x
				if absf(dx) > 6.0 and _pointer_pos.y > size.y * 0.42:
					var d := 1 if dx > 0.0 else -1
					var bonus := 1.45 if (_sweep_dir != 0 and d != _sweep_dir) else 1.0
					_sweep_dir = d
					_sweep_last_x = _pointer_pos.x
					var next_p := clampf(progress + (absf(dx) / maxf(size.x * 2.2, 1.0)) * bonus, 0.0, 1.0)
					if int(next_p * 8.0) > int(progress * 8.0):
						_vibrate(18)
					progress = next_p
					step_progressed.emit(step, progress)
					if progress >= 1.0:
						_active_drag = false
						_vibrate(85)
						step_completed.emit(step)
		accept_event()
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0:
		return

	# Subtle workshop floor horizon
	draw_rect(Rect2(0.0, h * 0.72, w, h * 0.28), Color(0.11, 0.14, 0.19, 0.95))
	draw_line(Vector2(0.0, h * 0.72), Vector2(w, h * 0.72), Color(0.28, 0.35, 0.44, 0.7), 2.0)

	# Draw flame on Aim / Squeeze / Sweep steps (shrinks as Sweep progresses!)
	if step >= 2:
		var flame_scale := 1.0 if step < 4 else maxf(0.06, 1.0 - progress)
		_draw_flame(Vector2(w * 0.5, h * 0.74), flame_scale)

	# Draw red extinguisher valve/pin graphic on Twist / Pull / Squeeze
	if step <= 1 or step == 3:
		_draw_extinguisher_valve(Vector2(w * 0.5, h * 0.56))

	# Draw step-specific osu!-style interactive gesture guide!
	match step:
		0:
			_draw_twist_slider(Vector2(w * 0.5, h * 0.52), minf(w, h) * 0.30)
		1:
			_draw_pull_slider(Vector2(w * 0.22, h * 0.52), Vector2(w * 0.78, h * 0.52))
		2:
			_draw_aim_reticle(Vector2(w * 0.5, h * 0.74), Vector2(_aim_pos.x * w, _aim_pos.y * h))
		3:
			_draw_squeeze_pad(Vector2(w * 0.5, h * 0.52))
		4:
			_draw_sweep_track(Vector2(w * 0.18, h * 0.74), Vector2(w * 0.82, h * 0.74))


func _draw_flame(base: Vector2, scale: float) -> void:
	var flicker := sin(_time * 16.0) * 6.0 * scale
	var fh := 95.0 * scale
	var fw := 54.0 * scale
	var outer := PackedVector2Array([
		base + Vector2(-fw, 0.0),
		base + Vector2(-fw * 0.65, -fh * 0.55),
		base + Vector2(flicker, -fh),
		base + Vector2(fw * 0.65, -fh * 0.52),
		base + Vector2(fw, 0.0),
	])
	var inner := PackedVector2Array([
		base + Vector2(-fw * 0.5, 0.0),
		base + Vector2(-flicker * 0.5, -fh * 0.62),
		base + Vector2(fw * 0.5, 0.0),
	])
	draw_colored_polygon(outer, Color(0.98, 0.34, 0.06, 0.92))
	draw_colored_polygon(inner, Color(1.0, 0.84, 0.20, 0.96))


func _draw_extinguisher_valve(center: Vector2) -> void:
	# Red tank shoulder + dark lever + safety pin ring (clamped cleanly inside pad bounds)
	var tank_top := center.y + 16.0
	var tank_h := maxf(18.0, size.y - tank_top - 6.0)
	draw_rect(Rect2(center.x - 42.0, tank_top, 84.0, tank_h), Color(0.78, 0.14, 0.14, 1.0))
	draw_rect(Rect2(center.x - 18.0, center.y - 10.0, 36.0, 28.0), Color(0.22, 0.25, 0.30, 1.0))
	# Upper handle (depresses during Squeeze!)
	var squeeze_drop := 12.0 * progress if step == 3 else 0.0
	draw_line(center + Vector2(-10.0, -8.0), center + Vector2(54.0, -28.0 + squeeze_drop), Color(0.14, 0.16, 0.20, 1.0), 10.0, true)
	draw_line(center + Vector2(-10.0, 4.0), center + Vector2(52.0, 4.0), Color(0.18, 0.20, 0.25, 1.0), 9.0, true)
	# Pin ring
	var pin_shift := progress * 70.0 if step == 1 else 0.0
	draw_arc(center + Vector2(-28.0 + pin_shift, -2.0), 14.0, 0.0, TAU, 20, Color(0.99, 0.78, 0.14, 1.0), 4.0, true)


func _draw_twist_slider(center: Vector2, radius: float) -> void:
	var start_a := -PI * 0.85
	var end_a := PI * 0.35
	draw_arc(center, radius, start_a, end_a, 32, Color(0.95, 0.97, 1.0, 0.26), 14.0, true)
	var cur_a := lerpf(start_a, end_a, progress)
	draw_arc(center, radius, start_a, cur_a, 28, Color(0.99, 0.74, 0.08, 0.96), 12.0, true)
	# Animated approach ring + osu! follow ball
	var ball := center + Vector2(cos(cur_a), sin(cur_a)) * radius
	var pulse := 1.0 + 0.22 * sin(_time * 6.0)
	draw_circle(ball, 16.0, Color(0.99, 0.74, 0.08, 1.0))
	draw_arc(ball, 20.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.92, 0.55, 0.85), 2.5, true)
	# Arrowhead at end of curve
	var tip := center + Vector2(cos(end_a), sin(end_a)) * radius
	draw_circle(tip, 8.0, Color(0.24, 0.86, 0.54, 0.95))


func _draw_pull_slider(p0: Vector2, p1: Vector2) -> void:
	draw_line(p0, p1, Color(0.95, 0.97, 1.0, 0.26), 16.0, true)
	var cur := p0.lerp(p1, progress)
	draw_line(p0, cur, Color(0.99, 0.74, 0.08, 0.96), 14.0, true)
	# Arrowhead at p1
	draw_colored_polygon(PackedVector2Array([p1 + Vector2(18, 0), p1 + Vector2(-4, -14), p1 + Vector2(-4, 14)]), Color(0.24, 0.86, 0.54, 0.95))
	draw_circle(cur, 17.0, Color(0.99, 0.74, 0.08, 1.0))
	draw_arc(cur, 23.0 + 3.0 * sin(_time * 6.0), 0.0, TAU, 24, Color(1.0, 0.92, 0.55, 0.9), 2.5, true)


func _draw_aim_reticle(target: Vector2, reticle: Vector2) -> void:
	var on_target := reticle.distance_to(target) <= 52.0
	var t_col := Color(0.24, 0.88, 0.54, 0.95) if on_target else Color(0.99, 0.74, 0.08, 0.92)
	draw_arc(target, 36.0, 0.0, TAU, 28, t_col, 4.0, true)
	if progress > 0.01:
		draw_arc(target, 42.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 28, Color(0.24, 0.88, 0.54, 1.0), 5.0, true)
	# Draggable nozzle crosshair
	draw_arc(reticle, 20.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.95), 3.0, true)
	draw_line(reticle + Vector2(-26, 0), reticle + Vector2(26, 0), Color(1.0, 1.0, 1.0, 0.9), 2.0)
	draw_line(reticle + Vector2(0, -26), reticle + Vector2(0, 26), Color(1.0, 1.0, 1.0, 0.9), 2.0)


func _draw_squeeze_pad(center: Vector2) -> void:
	var r := 42.0 - 6.0 * progress
	draw_circle(center, r, Color(0.99, 0.74, 0.08, 0.30 if not _active_drag else 0.78))
	draw_arc(center, r, 0.0, TAU, 32, Color(0.99, 0.74, 0.08, 1.0), 4.0, true)
	if progress > 0.01:
		draw_arc(center, r + 10.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(0.24, 0.88, 0.54, 1.0), 6.0, true)


func _draw_sweep_track(p0: Vector2, p1: Vector2) -> void:
	draw_line(p0, p1, Color(0.95, 0.97, 1.0, 0.25), 14.0, true)
	# Left & right osu! sweep arrows
	draw_colored_polygon(PackedVector2Array([p0 + Vector2(-16, 0), p0 + Vector2(6, -12), p0 + Vector2(6, 12)]), Color(0.99, 0.74, 0.08, 0.95))
	draw_colored_polygon(PackedVector2Array([p1 + Vector2(16, 0), p1 + Vector2(-6, -12), p1 + Vector2(-6, 12)]), Color(0.99, 0.74, 0.08, 0.95))
	# White foam jet from pointer when sweeping
	if _active_drag:
		var sx := clampf(_pointer_pos.x, p0.x, p1.x)
		draw_circle(Vector2(sx, p0.y), 22.0, Color(0.92, 0.96, 1.0, 0.75))
		draw_circle(Vector2(sx - 18.0, p0.y - 6.0), 14.0, Color(0.88, 0.94, 1.0, 0.55))
		draw_circle(Vector2(sx + 18.0, p0.y - 6.0), 14.0, Color(0.88, 0.94, 1.0, 0.55))
