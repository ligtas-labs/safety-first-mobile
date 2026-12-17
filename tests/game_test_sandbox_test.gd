extends SceneTree

func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var packed := load("res://gyms/game_test_sandbox.tscn") as PackedScene
	if not packed:
		quit(1)
		return
	var sandbox = packed.instantiate()
	root.add_child(sandbox)
	await physics_frame
	assert(not sandbox.has_node("Case") and not sandbox.has_node("Neighborhood"))
	assert(sandbox.get_node("Hazards").get_child_count() == 33)
	for item in sandbox.get_node("Hazards").get_children():
		assert(item.has_meta("hazard_id") and item.has_node("Caption"))
	var helmet = sandbox.get_node("Equipment/Mannequin/Model/Helmet")
	assert(not helmet.visible)
	sandbox._inspect_target(sandbox.get_node("Equipment/PPE/Items/Helmet"))
	assert(helmet.visible)
	sandbox.player.position = Vector3(13.79, 1.01, 3)
	for frame in 5:
		await physics_frame
	assert(sandbox.player.is_on_slippery_surface())
	sandbox.player.position = Vector3(13.79, 1.01, 6)
	for frame in 5:
		await physics_frame
	assert(not sandbox.player.is_on_slippery_surface())
	sandbox.set_weather(2)
	assert(sandbox.conditions.current_id == "evening")
	sandbox.set_weather(1)
	for pad in sandbox.get_node("Pads").get_children():
		assert(pad.get_node("Caption").visibility_range_begin > 2)
	for key in ["Rain", "Earthquake", "Assembly", "Fire"]:
		sandbox.player.global_position = sandbox.get_node("Pads/" + key).global_position + Vector3.UP
		for i in 5:
			await physics_frame
		match key:
			"Rain": assert(sandbox.conditions.is_rainy())
			"Earthquake": assert(sandbox.events.active_event == "earthquake")
			"Assembly": assert(sandbox.events.active_event.is_empty())
			"Fire": assert(sandbox.tpass.visible)
	sandbox.tpass.close_minigame()
	sandbox.tpass.completed.emit()
	assert(sandbox.events.event_stage == "evacuate")
	sandbox.reset()
	assert(sandbox.events.active_event.is_empty() and not sandbox.tpass.visible)
	sandbox.jump(2)
	sandbox.set_motion(1)
	assert(sandbox.get_node("Crew/GeneralWorker").animator.current_animation == "Walk")
	sandbox.jump(3)
	assert(sandbox.player.position.z < 0)
	sandbox.queue_free()
	await process_frame
	print("Standalone sandbox and drills passed")
	quit()
