extends GdUnitTestSuite


func test_extinguisher_shoulders_and_reach() -> void:
	var hud = auto_free(load("res://content/hud.tscn").instantiate())
	add_child(hud)
	var player = auto_free(load("res://content/player.tscn").instantiate())
	add_child(player)
	player.set_physics_process(false)
	var held = player.extinguisher
	var sk: Skeleton3D = player.skeleton
	var body: Node3D = player.get_node("Body")
	player.hands.hide()
	held.show()
	# Sample the authored hold pose before the reach solver runs.
	player.hand_animation.mixer_applied.disconnect(player._fit_extinguisher_hand)
	player.hand_animation.advance(0.0)
	var lengths := {}
	for bone in [player.left_forearm, player.left_hand, player.right_forearm, player.right_hand]:
		lengths[bone] = sk.get_bone_pose_position(bone).length()
	player.hand_animation.mixer_applied.connect(player._fit_extinguisher_hand)
	var rig_home: Vector3 = held.rig_home
	var nozzle_home: Vector3 = held.nozzle_home
	for pitch in [-80, -40, 0, 40, 80, 75, 0]:
		# Force both targets beyond reach, then return to the authored pose.
		var offset := Vector3.FORWARD * 0.5 if pitch == 75 else Vector3.ZERO
		held.rig_home = rig_home + offset
		held.nozzle_home = nozzle_home + offset
		player.camera.rotation_degrees.x = pitch
		var aim: Vector3 = player.camera.to_global(Vector3(0.2, 0.1, -3))
		held.reset_pose()
		for phase in ["twist", "pull", "spray"]:
			match phase:
				"twist": held.set_twist_progress(0.4)
				"pull": held.set_pull_progress(0.9)
				"spray":
					held.set_pull_progress(1.0)
					held.aim_at(aim)
					held.set_squeezing(true)
			player.hand_animation.advance(0.0)
			if not offset.is_zero_approx():
				assert_float(held.rig.position.z).is_greater(held.rig_home.z)
				if phase == "spray":
					assert_float(held.nozzle.position.z).is_greater(held.nozzle_home.z)
			assert_bool(player.arm_placement.is_visible_in_tree()).is_true()
			for shoulder in [player.left_arm, player.right_arm]:
				var origin := sk.get_bone_global_pose(shoulder).origin
				assert_bool(player.arm_placement.to_global(origin).distance_to(body.to_global(origin)) < 0.001).is_true()
			for bone in lengths:
				assert_bool(absf(sk.get_bone_pose_position(bone).length() - lengths[bone]) < 0.001).is_true()
			var left: Transform3D = body.global_transform * sk.get_bone_global_pose(player.left_hand)
			var right: Transform3D = body.global_transform * sk.get_bone_global_pose(player.right_hand)
			var center: Vector3 = player.handle.global_position.lerp(player.lever.global_position, 0.5)
			assert_bool((right * Vector3(-0.028, 0.097, 0)).distance_to(center) < 0.002).is_true()
			if phase == "spray":
				var collar: Vector3 = held.nozzle.to_global(Vector3(0, 0, -0.023))
				assert_bool((left * player.HOSE_GRASP).distance_to(collar) < 0.002).is_true()
				var tip: Node3D = held.foam_particles
				assert_bool((-tip.global_basis.z).dot(tip.global_position.direction_to(aim)) > 0.999).is_true()
			else:
				assert_bool((left * player.PIN_PINCH).distance_to(player.pin_ring.global_position) < 0.002).is_true()
	assert_bool(held.rig.position.is_equal_approx(rig_home)).is_true()
	assert_bool(held.nozzle.position.is_equal_approx(nozzle_home)).is_true()
	held.hide()
	assert_bool(player.arm_placement.get_parent() == player.hands).is_true()


func test_case_emergency_response() -> void:
	var game = load("res://content/cases/work_at_height/work_at_height.tscn").instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.entered = true
	game.run.intro_seen = true
	add_child(game)
	auto_free(game)
	await get_tree().process_frame
	game._action(0)
	game._player.position = Vector3(-5.0, 1, 15.2)
	assert_bool(game._at_muster()).is_true()
	game._player.position.z = 13.0
	assert_bool(not game._at_muster()).is_true()
	game._player.position = game.events_manager.FIRE_POS + Vector3(0, 1, 3)
	game.events_manager.trigger_event("fire", true)
	game.events_manager.pickup_extinguisher()
	game.nearby = "Use extinguisher (T-PASS)"
	game._interact()
	assert_bool(game._controls.is_visible_in_tree()).is_true()
	var hud = game.tpass_minigame
	hud.step = 3
	var move := InputEventScreenTouch.new()
	move.index = 0
	move.pressed = true
	move.position = game._controls.base.get_global_rect().get_center() + Vector2(22, 0)
	game._controls._input(move)
	hud._gui_input(move)
	assert_bool(not hud._holding).is_true()
	var aim := move.duplicate()
	aim.index = 1
	aim.position = hud.size * 0.6
	hud._gui_input(aim)
	assert_bool(hud._holding).is_true()
	var start: Vector3 = game._player.position
	for i in 12:
		await get_tree().physics_frame
	assert_bool(game._player.position.distance_to(start) > 0.04).is_true()
	move.pressed = false
	game._controls._input(move)
	hud._gui_input(move)
	assert_bool(hud._holding).is_true()
	aim.pressed = false
	hud._gui_input(aim)
	assert_bool(not hud._holding).is_true()
	hud.close_btn.pressed.emit()
	assert_bool(game.mode == "" and not game._controls.movement_only).is_true()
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
	assert_bool(hud.step == 1).is_true()
	hud._handle_press(true, center)
	hud._handle_drag(center, Vector2(-hud.size.x * 0.32, 0))
	assert_bool(hud.step == 2).is_true()
	var fire = game.hazard_manager.active_fire_node()
	var base: Vector3 = fire.flames_root.global_position
	var target: Vector2 = game._camera.unproject_position(base)
	hud._handle_press(true, target)
	assert_bool(hud.step == 2).override_failure_message("Tapping the fire bypassed hose aiming").is_true()
	var sprayer = game.held_extinguisher.foam_particles
	var tip: Vector2 = game._camera.unproject_position(sprayer.global_position)
	hud._handle_press(true, tip)
	hud._handle_drag(target, target - tip)
	assert_bool(hud.step == 3).is_true()
	assert_bool((-sprayer.global_basis.z).dot(sprayer.global_position.direction_to(base)) > 0.999).is_true()
	hud._handle_press(true, target)
	hud._process(0.7)
	assert_bool(hud.step == 4 and sprayer.emitting).is_true()
	var width: float = game._camera.unproject_position(base + game._camera.global_basis.x * 0.5).x - target.x
	var initial_heat: float = fire.intensity
	hud._handle_drag(target + Vector2(width, -width * 2), Vector2.RIGHT)
	assert_bool(fire.intensity == initial_heat).is_true()
	hud._handle_drag(target, Vector2.DOWN)
	var left := target - Vector2.RIGHT * width
	hud._handle_drag(left, left - target)
	assert_bool(fire.intensity < initial_heat and hud.visible).is_true()
	var remaining: float = fire.intensity
	hud._handle_drag(left, Vector2.LEFT)
	assert_bool(fire.intensity == remaining).is_true()
	for side in [1, -1, 1]:
		hud._handle_drag(target + Vector2.RIGHT * width * side, Vector2.RIGHT * width * 2 * side)
		assert_bool(hud.visible == (not fire.is_extinguished)).override_failure_message("Fire and sweep finished on different gestures").is_true()
		if fire.is_extinguished:
			break
	assert_bool(fire.is_extinguished and not sprayer.emitting).is_true()
	assert_bool(game.events_manager.event_stage == "evacuate").is_true()
	assert_bool(not game._controls.movement_only and not hud.visible).is_true()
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
	assert_bool(aftershock and game._props_shaken).is_true()
	game._player.position = Vector3(-7, 1, 16)
	game._process(.01)
	assert_bool(game.events_manager.active_event.is_empty()).is_true()
	assert_bool(not game._props_shaken and game._camera.h_offset == 0 and game._camera.v_offset == 0).is_true()


func test_aftershocks_recur_until_the_emergency_ends() -> void:
	var events = auto_free(preload("res://systems/events/events_manager.gd").new())
	events.trigger_event("earthquake")
	var pulses := 0
	for tick in 240:
		var quiet: bool = events.quake_shake_remaining <= 0
		events.tick(0.05, false)
		if quiet and events.quake_shake_remaining > 0:
			pulses += 1
	assert_int(pulses).is_greater_equal(2)
	events.resolve_event()
	events.tick(4.0, false)
	assert_float(events.quake_shake_remaining).is_equal(0.0)


func test_pause_freezes_quake_until_resume() -> void:
	var game = auto_free(load("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.entered = true
	add_child(game)
	game._action(0)
	game.events_manager.trigger_event("earthquake", true)
	game.cinematic_manager.skip()
	game.events_manager.quake_shake_remaining = 2.0
	game._process(0.1)
	var remaining: float = game.events_manager.quake_shake_remaining
	game.pause_game()
	for screen in ["pause", "progress", "settings", "conditions", "exit", "drill_pause"]:
		game.mode = screen
		game._process(0.5)
		assert_float(game.events_manager.quake_shake_remaining).is_equal(remaining)
		assert_bool(game._props_shaken).is_false()
		assert_float(game._camera.h_offset).is_zero()
	game.mode = "pause"
	game._action(0)
	game._process(0.1)
	assert_float(game.events_manager.quake_shake_remaining).is_less(remaining)
