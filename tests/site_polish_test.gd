extends SceneTree

func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var fleet = load("res://content/shared/construction/fleet.tscn").instantiate()
	root.add_child(fleet)
	await physics_frame
	await physics_frame
	for vehicle in fleet.get_children():
		var point: Vector3 = vehicle.global_position + Vector3.UP
		var direction: Vector3 = vehicle.global_basis.z * 4.0
		var query := PhysicsRayQueryParameters3D.create(point + direction, point - direction, 1)
		var hit := root.world_3d.direct_space_state.intersect_ray(query)
		assert(not hit.is_empty() and vehicle.is_ancestor_of(hit.collider), vehicle.name)
	fleet.free()
	var wiring = load("res://content/shared/hazards/weather/wet_wiring_spark.tscn").instantiate()
	assert(wiring.get_node("Puddle").mesh is PlaneMesh)
	assert(wiring.get_node("Puddle").get_active_material(0) is ShaderMaterial)
	wiring.free()
	var events = load("res://systems/simulation/events_manager.gd").new()
	events.trigger_event("earthquake")
	var pulses := 0
	for i in 240:
		var quiet: bool = events.quake_shake_remaining <= 0
		events.tick(0.05, false)
		if quiet and events.quake_shake_remaining > 0:
			pulses += 1
	assert(pulses >= 2)
	events.resolve_event()
	events.tick(4.0, false)
	assert(events.quake_shake_remaining == 0)
	events.free()
	print("Vehicle, water and aftershock checks passed")
	quit()
