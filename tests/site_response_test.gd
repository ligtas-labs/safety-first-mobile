extends SceneTree

func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var game = load("res://content/cases/work_at_height/work_at_height.tscn").instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.entered = true
	game.run.intro_seen = true
	root.add_child(game)
	await process_frame
	game._action(0)
	game._player.position = Vector3(-5.0, 1, 15.2)
	assert(game._at_muster())
	game._player.position.z = 13.0
	assert(not game._at_muster())
	game._player.position = Vector3(-2.6, 1, 8.8)
	game.events_manager.trigger_event("fire", true)
	game.events_manager.pickup_extinguisher()
	game.nearby = "Use extinguisher (T-PASS)"
	game._interact()
	if not game._controls.is_visible_in_tree():
		printerr("Movement hidden in T-PASS")
		quit(1)
		return
	var hud = game.tpass_minigame
	hud.step = 3
	var move := InputEventScreenTouch.new()
	move.index = 0
	move.pressed = true
	move.position = game._controls.base.get_global_rect().get_center() + Vector2(22, 0)
	game._controls._input(move)
	hud._gui_input(move)
	assert(not hud._holding)
	var aim := move.duplicate()
	aim.index = 1
	aim.position = hud.size * 0.6
	hud._gui_input(aim)
	assert(hud._holding)
	var start: Vector3 = game._player.position
	for i in 12:
		await physics_frame
	assert(game._player.position.distance_to(start) > 0.04)
	move.pressed = false
	game._controls._input(move)
	hud._gui_input(move)
	assert(hud._holding)
	aim.pressed = false
	hud._gui_input(aim)
	assert(not hud._holding)
	hud.close_btn.pressed.emit()
	assert(game.mode == "" and not game._controls.movement_only)
	game.nearby = "Use extinguisher (T-PASS)"
	game._interact()
	var center: Vector2 = hud.size * Vector2(0.61, 0.43)
	var arc_radius := minf(hud.size.x, hud.size.y) * 0.22
	var last := center + Vector2.LEFT * arc_radius
	hud._handle_press(true, last)
	for i in range(1, 14):
		var point := center + Vector2.LEFT.rotated(i * 0.26) * arc_radius
		hud._handle_drag(point, point - last)
		last = point
	assert(hud.step == 1)
	hud._handle_press(true, center)
	hud._handle_drag(center, Vector2(-hud.size.x * 0.32, 0))
	assert(hud.step == 2)
	var fire = game.hazard_manager.active_fire_node()
	var base: Vector3 = fire.flames_root.global_position
	var target: Vector2 = game._camera.unproject_position(base)
	hud._handle_press(true, target)
	assert(hud.step == 2, "Tapping the fire bypassed hose aiming")
	var sprayer = game.held_extinguisher.foam_particles
	var tip: Vector2 = game._camera.unproject_position(sprayer.global_position)
	hud._handle_press(true, tip)
	hud._handle_drag(target, target - tip)
	assert(hud.step == 3)
	assert((-sprayer.global_basis.z).dot(sprayer.global_position.direction_to(base)) > 0.999)
	hud._handle_press(true, target)
	hud._process(0.7)
	assert(hud.step == 4 and sprayer.emitting)
	var width: float = game._camera.unproject_position(base + game._camera.global_basis.x * 0.5).x - target.x
	var initial_heat: float = fire.intensity
	hud._handle_drag(target + Vector2(width, -width * 2), Vector2.RIGHT)
	assert(fire.intensity == initial_heat)
	hud._handle_drag(target, Vector2.DOWN)
	var left := target - Vector2.RIGHT * width
	hud._handle_drag(left, left - target)
	assert(fire.intensity < initial_heat and hud.visible)
	var remaining: float = fire.intensity
	hud._handle_drag(left, Vector2.LEFT)
	assert(fire.intensity == remaining)
	for side in [1, -1, 1]:
		hud._handle_drag(target + Vector2.RIGHT * width * side, Vector2.RIGHT * width * 2 * side)
		assert(hud.visible == (not fire.is_extinguished), "Fire and sweep finished on different gestures")
		if fire.is_extinguished:
			break
	assert(fire.is_extinguished and not sprayer.emitting)
	assert(game.events_manager.event_stage == "evacuate")
	assert(not game._controls.movement_only and not hud.visible)
	game.events_manager.resolve_event()
	game.events_manager.trigger_event("earthquake", true)
	game.cinematic_manager.skip()
	game._player.position = Vector3(0, 1, 10)
	var aftershock := false
	for i in 150:
		game._process(.05)
		if i > 80 and game.events_manager.quake_shake_remaining > 0:
			aftershock = true
			break
	assert(aftershock and game._props_shaken)
	game._player.position = Vector3(-7, 1, 16)
	game._process(.01)
	assert(game.events_manager.active_event.is_empty())
	assert(not game._props_shaken and game._camera.h_offset == 0 and game._camera.v_offset == 0)
	game.free()
	if not await _sandbox_sweeps():
		quit(1)
		return
	print("Site response passed")
	quit()


func _sandbox_sweeps() -> bool:
	var sandbox = load("res://gyms/game_test_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	var hud = sandbox.tpass
	var fire = sandbox.get_node("Fire")
	for heat in [0.3, 1.65]:
		sandbox.reset()
		await physics_frame
		await physics_frame
		sandbox.player.position = Vector3(-4, 1, 4)
		for i in 6:
			await physics_frame
		assert(hud.visible)
		fire.intensity = heat
		hud.step = 1
		hud._advance_step()
		var target: Vector2 = hud._target()
		hud._handle_press(true, hud._tip())
		hud._handle_drag(target, target - hud._tip())
		var lever: Vector2 = hud._project(sandbox.held.top_lever.global_position)
		hud._handle_press(true, lever)
		hud._process(0.7)
		var width: float = hud._width() * 1.1
		var strokes := 0
		for side in [-1, 1, -1, 1]:
			strokes += 1
			hud._handle_drag(lever + Vector2.RIGHT * width * side, Vector2.RIGHT * width * side)
			assert(hud.visible == fire.flames_root.visible)
			if fire.is_extinguished:
				break
		assert(strokes == (1 if heat == 0.3 else 4))
		assert(fire.is_extinguished and sandbox.events.event_stage == "evacuate")
		assert(not sandbox.held.foam_particles.emitting)
	sandbox.queue_free()
	await process_frame
	return true
