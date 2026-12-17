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
	hud._handle_press(true, hud.size * Vector2(0.5, 0.62))
	assert(hud.step == 3)
	hud._handle_press(true, center)
	hud._process(0.7)
	assert(hud.step == 4)
	for x in [0.3, 0.7, 0.3, 0.7]:
		hud._handle_drag(hud.size * Vector2(x, 0.62), Vector2(40, 0))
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
	print("Site response passed")
	quit()
