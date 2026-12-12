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
	root.add_child(game)
	game._action(0)
	game._player.position = Vector3(8,1.05,5)
	await physics_frame
	game._controls.move_input = Vector2.UP
	for frame in 220:
		await physics_frame
	game._controls.move_input = Vector2.ZERO
	print("Landing ", game._player.position)
	check(game._player.position.y > 4 and game._player.position.z < -4, "cannot ascend")
	var targets := {
		"Plate": Vector3(3,4.2,-5.5), "Permit": Vector3(-3,4.2,-5.5),
		"Platform": Vector3(0,4.2,-5), "Access": Vector3(4,1,6),
		"Crew": Vector3(0,1,1), "Perimeter": Vector3(-2,1,3),
		"Register": Vector3(-5,1,6)
	}
	for name in targets:
		var target = game.get_node("Site/" + name)
		game._player.position = targets[name]
		await physics_frame
		game._camera.look_at(target.global_position + Vector3.UP * (1.5 if target.has_meta("record") else 1.0 if name == "Platform" else 0.6))
		await physics_frame
		if target.has_meta("hazard_id"):
			check(game._aimed_hazard_id() == target.get_meta("hazard_id"), "camera " + name)
		if target.has_meta("record"):
			game._player._inspect()
			check(game.mode == "record", "inspect " + name)
			game._action(0)
	game.free()
	print("Site failed: ", failed)
	quit(int(failed))
