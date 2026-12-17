extends SceneTree
## The camera sees the hazard volume even when the player can cross it.

var failed := false


func _initialize() -> void:
	call_deferred("_check")


func expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _check() -> void:
	var sandbox = load("res://gyms/game_test_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	sandbox.set_physics_process(false)
	var player = sandbox.player
	for key in ["weather1", "exposure1", "exposure2"]:
		var hazard: StaticBody3D = sandbox.get_node("Hazards/" + key)
		player.position = hazard.position + Vector3(0, 1.01, 2.5)
		player.velocity = Vector3.ZERO
		await physics_frame
		player.camera.look_at(hazard.get_node("Collision").global_position)
		var ray: RayCast3D = player.camera.get_node("CaptureRay")
		ray.force_raycast_update()
		expect(ray.get_collider() == hazard, key + " is not photographable")
		var touched_water := false
		sandbox.controls.move_input = Vector2.UP
		for i in 100:
			await physics_frame
			touched_water = touched_water or player.is_on_slippery_surface()
			if player.position.z < hazard.position.z - 2.1:
				break
		sandbox.controls.move_input = Vector2.ZERO
		var crossed: bool = player.position.z < hazard.position.z - 2.0
		expect(crossed == (key != "exposure2"), key + " movement blocked or machine walkable")
		expect(touched_water == (key == "weather1"), key + " wrong water response")
		expect(not player.is_on_slippery_surface(), "Slippery contact persisted")
		if key == "weather1":
			expect(hazard.has_node("Puddle") and hazard.get_node("Puddle").get_active_material(0) is ShaderMaterial, "Missing water surface")
		if key == "exposure1":
			expect(not hazard.find_children("*", "CPUParticles3D", false).is_empty(), "No airborne dust")
		if key == "exposure2":
			var source := hazard.get_node_or_null("Motor") as AudioStreamPlayer3D
			expect(source != null and source.bus == &"Effects" and source.stream.loop and source.max_distance > 0, "Missing spatial machinery loop")
			expect(not hazard.find_children("*", "CPUParticles3D", false).is_empty(), "No sound pulses")
	sandbox.queue_free()
	await process_frame
	print("Environmental hazards passed" if not failed else "Environmental hazards failed")
	quit(int(failed))
