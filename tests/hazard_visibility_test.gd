extends SceneTree

const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")
var failed := false


func _initialize() -> void:
	call_deferred("verify")


func verify() -> void:
	var game = Map.instantiate()
	root.add_child(game)
	game._player.set_input_enabled(false)
	for item in game.run.selection:
		if game.LEVEL.variants.has(game.run.selection[item].id):
			game.get_node("Site").get_node(item).free()
	var checked := 0
	for group in game.LEVEL.hazard_pool:
		for variant in group.variants:
			var asset = game.LEVEL.variants[variant]
			var target = asset.scene.instantiate()
			game.get_node("Site").add_child(target)
			target.position = group.position
			var visible := false
			for direction in [Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD]:
				game._player.position = target.position + direction * 2.1 + Vector3.UP
				await physics_frame
				if target.has_meta("elevated"):
					var origin: Vector3 = game._player.global_position
					var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 1.65)
					ray.exclude = [game._player.get_rid()]
					var hit := root.world_3d.direct_space_state.intersect_ray(ray)
					if hit.is_empty() or hit.normal.y < 0.8: continue
				game._camera.look_at(target.get_node("Collision").global_position)
				game._capture_ray.force_raycast_update()
				if game._capture_ray.get_collider() == target:
					visible = true
					break
			if not visible or not asset.photo or target.get_meta("hazard_id") != group.id:
				push_error("Invalid camera target " + variant)
				failed = true
			checked += 1
			target.free()
	game.free()
	print("Checked ", checked, " variant targets")
	quit(int(failed))
