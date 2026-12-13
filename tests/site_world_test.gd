extends SceneTree

const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")
var failed := false

func _initialize() -> void:
	call_deferred("verify")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func verify() -> void:
	var game = Map.instantiate()
	root.add_child(game)
	await physics_frame
	var site = game.get_node("Site")
	var space = site.get_world_3d().direct_space_state
	for j in range(-39,37):
		for sign_x in [-1,1]:
			var x := float(sign_x) * (18.0 if sign_x > 0 and j < -16 else 12.5)
			var p := Vector3(x,2.1,j * 0.5)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.LEFT * 0.32,p + Vector3.RIGHT * 0.32))
			if hit.is_empty():
				check(false, "Missing perimeter at " + str(p))
				break
	for i in range(-24,36):
		var start := Vector3(i * 0.5,2,-19.4)
		check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start + Vector3.FORWARD)).is_empty(), "Rear boundary")
	check(site.get_node("Power").position.distance_to(Vector3(10.7,0,5)) > 1.5,"Electrical sign clearance")
	for id in ["FloorPatrol","YardPatrol"]:
		var actor = site.get_node(id)
		check(actor is CharacterBody3D and actor.has_node("Collision"),"Solid walking crew")
	if not failed:
		for key in ["morning","rainy","evening","afternoon"]:
			game._set_weather(key)
			check(game.run.weather == key, "Weather selection")
			check(game.get_node("Atmosphere/Rain").emitting == (key == "rainy"), "Rain state")
			check(game.get_node("Atmosphere/Lights").visible == (key in ["rainy","evening"]), "Lights")
		var worker = site.get_node("YardPatrol")
		var old = worker.position
		for i in 40: await physics_frame
		check(worker.position.distance_to(old) > 0.35,"Crew walking")
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(worker.position + Vector3(0,1,1),worker.position + Vector3(0,1,-1)))
		check(hit.get("collider") == worker, "Moving collision follows walker")
	game.free()
	print("World failures: ", failed)
	quit(int(failed))
