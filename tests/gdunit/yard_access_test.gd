extends GdUnitTestSuite

const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")


func test_entrance_and_office_follow_the_layout() -> void:
	var game = auto_free(Map.instantiate())
	add_child(game)
	var office: Node3D = game.get_node("Site/Office")
	var engineer := office.get_node_or_null("Engineer") as Node3D
	assert_object(engineer).is_not_null()
	if engineer != null:
		office.translate(Vector3.RIGHT)
		var local := office.to_local(engineer.global_position)
		assert_bool(absf(local.x) < 1.9 and absf(local.z) < 1.4).is_true()
	var gate: CollisionShape3D = game.get_node("Site/Gate/Collision")
	assert_float(gate.shape.size.x).is_greater_equal(5.0)


func test_player_walks_onto_both_spoil_heaps() -> void:
	var game = auto_free(Map.instantiate())
	add_child(game)
	game._action(0)
	var pile: Node3D = game.get_node("Site/Spoil")
	var player = game.get_node("Player")
	player.set_input_enabled(true)
	for x in [-0.65, 0.9]:
		player.global_position = pile.to_global(Vector3(x, 1.02, 1.53))
		player.global_basis = pile.global_basis
		player.velocity = Vector3.ZERO
		game._controls.move_input = Vector2.UP
		var peak := 0.0
		for tick in 60:
			await get_tree().physics_frame
			var point := pile.to_local(player.global_position)
			peak = maxf(peak, point.y)
			if point.z < 0.05:
				break
		game._controls.move_input = Vector2.ZERO
		assert_float(peak).is_greater(1.46)
		assert_float(pile.to_local(player.global_position).z).is_less(0.15)
