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
	root.add_child(game)

	game._action(0)
	game.run.entered = true
	game._apply_world()
	game._player.position = Vector3(-8, 1.02, -2.5)
	game._player.rotation.y = 0
	await travel(game, Vector2.UP, 2, -6.6)
	await travel(game, Vector2.LEFT, 0, -10.0)
	for i in 4:
		await travel(game, Vector2.UP, 2, -16.65)
		print("landing ", i+1, game._player.position)
		check(absf(game._player.position.y - (4.2 + 3.2*i)) < 0.15, "incorrect landing")
		if i == 3: break
		await travel(game, Vector2.RIGHT, 0, -7.06)
		await travel(game, Vector2.DOWN, 2, -7.18)
		await travel(game, Vector2.LEFT, 0, -10.0)
		if failed: break
	for i in range(3, -1, -1):
		await travel(game, Vector2.DOWN, 2, -7.18)
		check(absf(game._player.position.y - (1.0 + 3.2*i)) < 0.15, "incorrect descent")
		if i == 0: break
		await travel(game, Vector2.RIGHT, 0, -7.06)
		await travel(game, Vector2.UP, 2, -16.65)
		await travel(game, Vector2.LEFT, 0, -10.0)
		if failed: break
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
