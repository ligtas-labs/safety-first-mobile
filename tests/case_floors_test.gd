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
	game.run.weather = "afternoon"
	game.run.selection = game.Generator.select_hazards(game.LEVEL,1,23)
	game.run.position = Vector3(-8.339689, 7.1246595, -8.3621645)
	root.add_child(game)
	check(game.run.position.distance_to(Vector3(-10.82, 7.42, -11.1)) < 0.1, "recover trapped save on its floor")
	check(not game.has_node("Site/Facade/Landing1"), "remove landing labels")
	check(game.has_node("Site/Facade/RoofPost0Collision"), "roof shuttering has a collider")
	check(game.has_node("Site/ScaffoldBay2/FrontPost"), "scaffold post has a collider")

	check(game._restore_stair_position(Vector3(-10, 10.4, -7.1)).is_equal_approx(Vector3(-10.82, 10.62, -11.1)), "old balcony recovery")
	var midpoint := Vector3(8, 2.65, 0)
	check(game._resume_position(midpoint) == midpoint, "preserve saves on the straight flight")
	game.run.erase("straight_yard_layout")
	check(game._resume_position(Vector3(4, 2.7, -2)) == Vector3(8, 4.22, -4.65), "retired switchback to landing")
	check(game._resume_position(Vector3(7, 1.3, -1)) == Vector3(8, 1.02, 4.65), "retired switchback to yard")
	game.run.straight_yard_layout = true
	check(game._clear_entrance_pier(Vector3(-8.1, 7.4, -9)).is_equal_approx(Vector3(-9.18, 7.42, -11.1)), "resume clear of new pier on same floor")
	for point in [Vector3(-8.1, 13.8, -9), Vector3(-8.1, 4.2, -11.1)]:
		check(game._clear_entrance_pier(point) == point, "preserve roof and doorway saves")
	game._action(0)
	game.run.entered = true
	game._apply_world()
	game._player.position = Vector3(-8, 1.02, -2.5)
	game._player.rotation.y = 0
	await travel(game, Vector2.UP, 2, -6.6)
	await travel(game, Vector2.LEFT, 0, -10.82)
	await travel(game, Vector2.UP, 2, -11.2)
	var space = game.get_world_3d().direct_space_state
	for i in 4:
		var stairs = game.get_node("Site/Facade/Flight%d" % i)
		check(stairs.has_node("TurnLink"), "inside handrail connects at half landing")
		check(not stairs.has_node("Divider"), "open view between flights")
		var core = game.get_node("Site/Facade/Storey%d/Core" % i)
		check(core.has_node("EntranceHeader"), "entrance over the landing")
		for z in [-11.75, -11.1, -10.45]:
			var threshold := Vector3(-9.25, 3.2 * i + 2.25, z)
			var opening := PhysicsRayQueryParameters3D.create(threshold, threshold + Vector3.RIGHT * 2.3)
			check(space.intersect_ray(opening).is_empty(), "clear entrance at %s" % threshold)
	for i in 4:
		for step in 10:
			for side in [-1, 1]:
				var rise := (step + 0.5) * 0.16
				var y := 3.2 * i + (rise if side == -1 else 3.2 - rise)
				var foot := Vector3(-10 + side * 0.82, y + 0.08, -12.2 - (step + 0.5) * 0.3)
				var ray := PhysicsRayQueryParameters3D.create(foot, foot + Vector3.UP * 2.2)
				ray.exclude = [game._player.get_rid()]
				check(space.intersect_ray(ray).is_empty(), "headroom at %s" % foot)
		await travel(game, Vector2.UP, 2, -16.0)
		check(absf(game._player.position.y - (2.6 + 3.2*i)) < 0.12, "half landing")
		await travel(game, Vector2.RIGHT, 0, -9.18)
		await travel(game, Vector2.DOWN, 2, -11.2)
		check(absf(game._player.position.y - (4.2 + 3.2*i)) < 0.12, "floor landing")
		if failed: break
		await travel(game, Vector2.RIGHT, 0, -7.1)
		await travel(game, Vector2.UP, 2, -13.5)
		await travel(game, Vector2.RIGHT, 0, -4.2)
		await travel(game, Vector2.LEFT, 0, -7.1)
		await travel(game, Vector2.UP, 2, -14.0)
		if i == 3:
			await travel(game, Vector2.RIGHT, 0, 10.0)
			game._controls.move_input = Vector2.UP
			for frame in 85: await physics_frame
			game._controls.move_input = Vector2.ZERO
			check(game._player.position.z > -16.55 and game._player.position.z < -16.15, "roof formwork stops the player")
			await travel(game, Vector2.DOWN, 2, -14.0)
			await travel(game, Vector2.LEFT, 0, -7.1)
		await travel(game, Vector2.DOWN, 2, -11.2)
		await travel(game, Vector2.LEFT, 0, -9.18 if i == 3 else -10.82)
		if failed: break
	for i in range(3, -1, -1):
		if failed: break
		await travel(game, Vector2.UP, 2, -16.0)
		await travel(game, Vector2.LEFT, 0, -10.82)
		await travel(game, Vector2.DOWN, 2, -11.2)
		check(absf(game._player.position.y - (1.0 + 3.2*i)) < 0.12, "descent")
		if i > 0: await travel(game, Vector2.RIGHT, 0, -9.18)
	game.free()
	print("Storeys failed: ", failed)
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
