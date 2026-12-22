extends SceneTree
const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")
var failed := false


func _initialize() -> void:
	call_deferred("walk")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func walk() -> void:
	var game = Map.instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.selection = game.Generator.select_hazards(game.LEVEL,1,23)
	root.add_child(game)
	check(game.has_node("Site/Facade/Storey3"), "four accessible storeys")
	var truck = preload("res://content/shared/hazards/traffic/traffic1.tscn").instantiate()
	check(truck.has_node("Pedestrian"), "visible pedestrian")
	truck.free()
	for flight in [game.get_node("Site/Stairs")]:
		var steps = flight.find_children("*", "MeshInstance3D", true, false)[0]
		var ramp = flight.get_node("Collision")
		var tread_centres := {}
		for vertex in steps.mesh.get_faces():
			var point: Vector3 = steps.global_transform * vertex
			var local: Vector3 = point - flight.global_position
			if absf(absf(local.x) - 1.19) > 0.002: continue
			var step := roundi(local.y / 0.2)
			if absf(local.y - step * 0.2) > 0.002: continue
			if step < 1 or step > 16: continue
			var centre := Vector3(0, step * 0.2, 4.25 - step * 0.5)
			if absf(absf(local.z - centre.z) - 0.25) > 0.002: continue
			var offset: float = ramp.to_local(flight.to_global(centre)).y - ramp.shape.size.y / 2
			check(absf(offset) < 0.05, "ramp out of alignment at tread %d" % step)
			tread_centres[step] = true
		check(tread_centres.size() == 16, "missing visible treads")
	for flight in [game.get_node("Site/WestFlight"), game.get_node("Site/Facade/Flight0"), game.get_node("Site/Facade/Flight2"), game.get_node("Site/Facade/Flight3")]:
		for step in 16:
			var tread = flight.get_node("Tread%d" % step)
			var surface = tread.global_position + Vector3.UP * 0.155
			var ramp = flight.get_node("SlopeCollision")
			check(absf(ramp.to_local(surface).y - 0.06) < 0.05, "concrete ramp alignment")
	game._action(0)
	game.pause_game()
	check(not game.body.get_node("Actions/Action2").visible, "no locker shortcut from pause")
	check(game.get_node("Practice/Menu").visible, "themed pause menu")
	game._show_conditions()
	check(game.mode == "conditions", "separate conditions panel")
	game._choose_weather("rainy")
	check(game.get_node("Atmosphere/Rain").visible, "weather preview")
	game._choose_weather("afternoon")
	game.conditions.get_node("Freeze").button_pressed = true
	game._show_pause()
	game._action(0)
	var patrol = game.get_node("Site/YardPatrol")
	var held_at = patrol.position
	for tick in 8: await physics_frame
	check(patrol.position == held_at, "inspection holds crew")
	game.pause_game()
	game._show_conditions()
	game.conditions.get_node("Freeze").button_pressed = false
	game._show_pause()
	game._action(0)
	var spawn = game._player.position
	for board in game.signs:
		var face = board.get_node("Face")
		game._player.global_position = board.global_position + Vector3.UP + board.global_basis.z * 1.55
		game._camera.look_at(face.global_position)
		game._update_prompt()
		check(game.nearby == "Read sign", "readable front of " + str(board.name))
		game._interact()
		check(game.mode == "sign" and game.body.get_node("Sign").texture == face.texture, "wrong picture")
		game._action(0)
	game._player.position = spawn
	game._camera.rotation = Vector3.ZERO
	var before_office = game._player.position
	await travel(game, Vector2.RIGHT, 0, 5.7)
	game._update_prompt()
	game._inspect_record(game.get_node("Site/Office/OfficeWindow"))
	check(game.mode == "documents", "Collect files before PPE")
	game.document_folder.close_binder()
	await travel(game, Vector2.LEFT, 0, 0)
	var locker := game.get_node("Site/Locker") as Node3D
	var approach := locker.to_global(Vector3(0, 0, 1.65))
	await travel(game, Vector2.LEFT, 0, approach.x)
	await travel(game, Vector2.UP, 2, approach.z)
	game._camera.look_at(locker.global_position + Vector3.UP)
	game._update_prompt()
	check(game.nearby == "Equip PPE", "locker prompt")
	game._camera.rotation = Vector3.ZERO
	game._interact()
	for id in game.required_ppe():
		game.gear.get_node(id).button_pressed = true
		check(game.gear.get_node(id).button_pressed, "preview " + id)
	game._action(0)
	game._action(0)
	game.pause_game()
	var before: Vector3 = game._player.position
	game._start_drill("Earthquake")
	check(game.mode == "response", "quake response")
	game._action(1)
	check(game.mode == "response", "wrong response stays in drill")
	game._action(0)
	game._action(0)
	check(game.drill != "", "evacuation started")
	game._player.rotation.y = 0
	await travel(game, Vector2.DOWN, 2, 10.8)
	await travel(game, Vector2.LEFT, 0, -7)
	game._controls.move_input = Vector2.DOWN
	for tick in 160:
		await physics_frame
		if game.mode == "muster": break
	game._controls.move_input = Vector2.ZERO
	check(game.mode == "muster", "assembly check")
	game._action(0)
	check(game._player.position == before and game.drill.is_empty(), "drill restores inspection")
	game.pause_game()
	game._start_drill("Fire")
	game._action(1)
	game.pause_game()
	game._action(1)
	check(game._player.position == before and game.drill.is_empty(), "cancel fire drill")
	game.pause_game()
	game._action(2)
	check(game.mode == "outfit" and game.gear.get_node("Helmet").button_pressed, "review worn items")
	game._action(0)
	await travel(game, Vector2.RIGHT, 0, 0)
	await travel(game, Vector2.UP, 2, 9.0)
	check(game._player.position.z < 10, "Walk through clear gate")
	await travel(game, Vector2.RIGHT, 0, 8)
	await travel(game, Vector2.UP, 2, 5)
	await physics_frame
	game._controls.move_input = Vector2.UP
	for frame in 220:
		await physics_frame
	game._controls.move_input = Vector2.ZERO
	print("Landing ", game._player.position)
	check(game._player.position.y > 4 and game._player.position.z < -4, "cannot ascend")
	await travel(game, Vector2.UP, 2, -6.5)
	# Follow the scaffold to its ground access ladder and return.
	await travel(game, Vector2.LEFT, 0, -10.0)
	await travel(game, Vector2.DOWN, 2, -6.1)
	game._update_prompt()
	check(game.nearby == "Descend ladder", "scaffold descent prompt")
	game._interact()
	for tick in 160: await physics_frame
	check(game._player.position.y < 1.2, "yard landing")
	game._update_prompt()
	check(game.nearby == "Climb ladder", "scaffold ascent prompt")
	game._interact()
	for tick in 160: await physics_frame
	check(game._player.position.y > 4, "scaffold landing")
	await travel(game, Vector2.UP, 2, -16.65)
	check(game._player.position.y > 7.3, "cannot reach upper floor")
	await travel(game, Vector2.RIGHT, 0, 1.0)
	print("Upper floor ", game._player.position)
	await travel(game, Vector2.LEFT, 0, -10.0)
	await travel(game, Vector2.DOWN, 2, -6.5)
	await travel(game, Vector2.RIGHT, 0, 4)
	await travel(game, Vector2.RIGHT, 0, 8.0)
	await travel(game, Vector2.DOWN, 2, 5.0)
	check(game._player.position.y < 1.2, "cannot return to yard")
	var targets := {
		"Plate": Vector3(2.2,4.2,-5.8),
		"Platform": Vector3(0,4.2,-5),
		"Crew": Vector3(0,1,1), "Perimeter": Vector3(-2,1,3)
	}
	for name in targets:
		var target = game.get_node("Site/" + name)
		game._player.position = targets[name]
		await physics_frame
		game._camera.look_at(target.global_position + Vector3.UP * (1.0 if name == "Platform" else 0.6))
		await physics_frame
		if target.has_meta("hazard_id"):
			check(game._aimed_hazard_id() == target.get_meta("hazard_id"), "camera " + name)
		if target.has_meta("record"):
			check(target.get_node("Highlight").visible, "unread highlight")
			game._player._inspect()
			check(not target.get_node("Highlight").visible, "read highlight")
			check(game.body.get_node("Sign").texture == target.get_node("Paper").texture, "wrong record")
			check(game.mode == "record", "inspect " + name)
			game._action(0)
	# The same camera ray must reject original targets after each authored change.
	var changes = ["Replacement","Delivery","NewCrew"]
	var points = [Vector3(2,4.2,-5),Vector3(6,1,6),Vector3(2,1,0)]
	for i in changes.size():
		game.run.variant = i
		game.run.state = "reassessment"
		game._apply_world()
		var target = game.get_node("Site/" + changes[i])
		game._player.position = points[i]
		await physics_frame
		game._camera.look_at(target.global_position + Vector3.UP * (0.0 if i == 0 else 0.65))
		await physics_frame
		check(game._aimed_hazard_id() == target.get_meta("hazard_id"), "changed " + changes[i])
	game.free()
	print("Site failed: ", failed)
	quit(int(failed))


func travel(game, direction: Vector2, axis: int, goal: float) -> void:
	game._controls.move_input = direction
	for frame in 530:
		await physics_frame
		if absf(game._player.position[axis] - goal) < 0.04:
			game._controls.move_input = Vector2.ZERO
			return
	game._controls.move_input = Vector2.ZERO
	for i in game._player.get_slide_collision_count():
		print(game._player.get_slide_collision(i).get_collider().name)
	check(false, "Route blocked at %s toward %s" % [game._player.position, goal])
