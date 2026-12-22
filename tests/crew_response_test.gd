extends SceneTree

const Site := preload("res://content/cases/work_at_height/work_at_height.tscn")
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _run() -> void:
	var game = Site.instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.selection = {
		"activity": {"id": "activity"},
		"ppe": {"id": "ppe0", "position": Vector3(-3, 0, 6)},
		"exposure": {"id": "exposure0", "position": Vector3(-1, 0, 3)},
		"weather": {"id": "weather0", "position": Vector3(2, 0, 8)},
	}
	game.run.entered = true
	game.run.weather = "afternoon"
	game.run.intro_seen = true
	root.add_child(game)
	await physics_frame
	var crew = game.get_node("Site/Crew")
	var patrol = game.get_node("Site/YardPatrol")
	var upper = game.get_node("Site/FloorPatrol")
	var carrier = game.get_node("Site/exposure")
	var resting = game.get_node("Site/weather")
	var incomplete = game.get_node("Site/ppe")
	check(not incomplete.model.get_node("Helmet").visible, "Missing helmet remains visible as a hazard")
	check(carrier.model.get_node("Load").visible, "Heavy load visible")
	check(resting.animator.current_animation == "Rest", "Resting worker")
	var bench_position: Vector3 = resting.get_node("Bench").global_position
	var carpenter = game.get_node("Site/Carpenter/Model")
	check(carpenter.get_node("HelmetMuffs").visible and not carpenter.get_node("Earplugs").visible, "Clipped hearing protection")
	check(carpenter.get_node("HelmetMuffs").skin != null, "Helmet clips follow the rig")
	var animator = crew.find_child("AnimationPlayer", true, false)
	for clip in ["Survey", "Walk", "EvacRun", "DuckCover", "Worried", "Fire", "Rain"]:
		check(animator.has_animation(clip), "Missing crew clip " + clip)
	for piece in game.preview.ITEMS:
		game.preview.set_piece_equipped(piece, true)
		var mesh = game.preview.visitor.get_node(NodePath(piece))
		check(mesh is MeshInstance3D and mesh.visible and mesh.skin != null, "Skinned fitting item " + piece)
		game.preview.set_piece_equipped(piece, false)
		check(not mesh.visible, "Remove " + piece)
	check(game.preview.visitor.get_node("Hands").visible and game.preview.visitor.get_node("Shoes").visible, "Base hands and shoes")
	game._set_weather("rainy")
	check(animator.current_animation == "Rain", "Rain clears yard")
	check(upper.state == "rain", "Floor patrol heads for stairs")
	var outdoor := [game.get_node("Site/Fabricator"), game.get_node("Site/Carpenter"), crew, patrol, upper, resting, carrier, incomplete, game.response.get_node("Surveyor"), game.response.get_node("SafetyOfficer")]
	if not failed:
		for tick in 1800:
			for actor in outdoor:
				actor._physics_process(1.0 / 30.0)
				if actor in [upper, game.get_node("Site/Fabricator"), game.response.get_node("Surveyor")] and actor.global_position.y > 0.3 and tick % 3 == 0:
					var feet: Vector3 = actor.global_position
					var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.26, feet - Vector3.UP * 0.28, 1)
					var hit := root.world_3d.direct_space_state.intersect_ray(ray)
					check(not hit.is_empty(), "Unsupported evacuation step at %s" % feet)
		for actor in outdoor:
			check(actor.global_position.z > 12.0 and actor.global_position.y < 0.1, "Outside " + str(actor.name))
			check(actor.state == "sheltered", "Rain shelter " + str(actor.name))
		check(resting.get_node("Bench").global_position == bench_position, "Bench stays in yard")
		check(not carrier.model.get_node("Load").visible, "Carrier leaves the load behind")
		game._set_weather("morning")
		check(patrol.state == "patrol" and crew.state == "idle", "Dry weather resets crew")
		check(is_equal_approx(upper.position.y, 6.4), "Upper patrol returns to deck")
		game._set_workers_evacuating(true)
		check(animator.current_animation == "Fire", "Fire alarm reaction")
		game._set_workers_evacuating(false)
		game._set_workers_evacuating(true, true)
		check(animator.current_animation == "DuckCover", "Earthquake cover")
		crew._physics_process(4.3)
		check(animator.current_animation == "EvacRun", "Evacuation after shaking")
		for tick in 400:
			crew._physics_process(1.0 / 30.0)
		check(animator.current_animation == "Worried", "Concerned at assembly")
		game._set_workers_evacuating(false)
		game.run.entered = false
		game._set_weather("rainy")
		check(crew.state == "sheltered" and crew.position.z > 13, "Rain before entry keeps crew outside closed gates")
		game.run.entered = true
		game.run.state = "reassessment"
		game.run.variant = 2
		game._apply_world()
		var relief = game.get_node("Site/NewCrew")
		check(relief.visible and relief.state == "rain", "Relief crew also responds to rain")
		game._set_weather("afternoon")
		check(relief.state == "idle" and not game.response.get_node("RainShelter").visible, "Clear after rain")
	game.free()
	print("Crew response failed: ", failed)
	quit(int(failed))
