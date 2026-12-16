extends SceneTree

func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var lab = load("res://gyms/site_lab.tscn").instantiate()
	root.add_child(lab)
	await physics_frame
	var game = lab.site
	assert(game.repository == null and game.run.entered)
	for key in ["Rain", "Fire", "Earthquake"]:
		game._player.global_position = lab.get_node("Pads/" + key).global_position + Vector3.UP
		for i in 5:
			await physics_frame
		if key == "Rain":
			assert(game.run.weather == "rainy")
		else:
			assert(game.events_manager.active_event == key.to_lower())
			game.events_manager.resolve_event()
	lab.free()
	print("Lab triggers passed")
	quit()
