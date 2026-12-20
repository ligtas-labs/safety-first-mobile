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
	for obsolete in ["TowerDeck3", "TowerDeck4", "UpperDeck", "Walkway"]:
		check(not site.has_node(obsolete), "Obsolete geometry: " + obsolete)
	for ladder in game.ladders:
		for marker in ["Bottom", "Top"]:
			var foot: Vector3 = ladder.get_node(marker).global_position
			var floor_hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot, foot + Vector3.DOWN * 1.2))
			check(not floor_hit.is_empty(), ladder.name + " unsupported " + marker)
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
	for i in range(-24,25):
		var front := Vector3(i * 0.5,1.5,19)
		check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(front,front + Vector3.FORWARD)).is_empty(), "Visitor boundary")
		var gate := Vector3(i * 0.5,1.5,12.85)
		check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(gate,gate + Vector3.FORWARD)).is_empty(), "Closed gate")
	for i in range(25,37):
		var bay := Vector3(i * 0.5,1.5,-7.65)
		check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(bay,bay + Vector3.FORWARD)).is_empty(), "Crane return")
	check(site.get_node("Power").position.distance_to(Vector3(10.7,0,5)) > 1.5,"Electrical sign clearance")
	for id in ["FloorPatrol","YardPatrol"]:
		var actor = site.get_node(id)
		check(actor is CharacterBody3D and actor.has_node("Collision"),"Solid walking crew")
	if not failed:
		for key in ["morning","rainy","evening","afternoon"]:
			game._choose_weather(key)
			check(game.run.weather == key, "Weather selection")
			check(game.get_node("Atmosphere/Rain").emitting == (key == "rainy"), "Rain state")
			check(game.get_node("Atmosphere/Lights").visible == (key in ["rainy","evening"]), "Lights")
		var model = site.get_node("Stairs").find_children("*","MeshInstance3D",true,false)[0]
		check(model.get_active_material(0).resource_path.ends_with("tread.tres"), "Tread material")
		var worker = site.get_node("YardPatrol")
		var old = worker.position
		for i in 40: await physics_frame
		check(worker.position.distance_to(old) > 0.35,"Crew walking")
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(worker.position + Vector3(0,1,1),worker.position + Vector3(0,1,-1)))
		check(hit.get("collider") == worker, "Moving collision follows walker")
		game._player.position = worker.position + Vector3(1.4,1,0)
		for i in 50: await physics_frame
		check(not worker.forward, "Worker should turn when blocked")
		check(worker.position.x < game._player.position.x - 0.65, "Crew overlaps player")
	game.free()
	print("World failures: ", failed)
	quit(int(failed))
