extends SceneTree

const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")
const Level = preload("res://content/cases/work_at_height/work_at_height.tres")
const Gen = preload("res://systems/hazards/hazard_generator.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("test")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func test() -> void:
	var history := []
	var seen := {}
	var count := Gen.scene_hazard_count(Map.resource_path, Level.hazard_count)
	# Exercise both reserved categories and rotating variants.
	var rounds := 48 if count >= 6 else Level.variants.size() * 2
	for i in rounds:
		var run := Gen.start(Level, history, {}, count)
		check(run.selection.size() == count, "configured hazard count")
		for group in run.selection:
			var id = run.selection[group].id
			if not history.is_empty() and group not in ["equipment", "activity", "platform", "access", "edge_bay", "deck_gap", "bay_tag", "loose_ladder", "drop_zone", "lanyard", "height", "scaffold", "objects"]:
				check(history[0].selection.get(group, {}).get("id") != id, "fresh attempt repeated " + id)
			seen[id] = true
		var inspection = Map.instantiate()
		inspection.run = run
		root.add_child(inspection)
		for group in run.selection:
			if group in Level.required_hazards: continue
			var target = inspection.get_node_or_null("Site/" + group)
			check(target != null and target.visible and target.get_meta("hazard_id", "") == group, "spawned " + run.selection[group].id)
		inspection.free()
		history.push_front(run)
	check(seen.has_all(Level.variants.keys()), "all variants must rotate through fresh mobile attempts")
	var retry := Gen.start(Level, history, history.front(), count)
	check(retry.selection == history.front().selection, "corrective retry keeps original hazards")
	# Exercise the catalog action used by the Android Restart button.
	if DisplayServer.get_name() == "headless":
		var host := Control.new()
		root.add_child(host)
		var catalog = preload("res://ui/modules/catalog.tscn").instantiate()
		host.add_child(catalog)
		catalog.host = host
		catalog.history = history
		catalog.current = history.front()
		catalog._restart()
		check(catalog.scene == null and catalog.current.id == history.front().id, "learner cannot discard the first attempt")
		catalog.guest = true
		catalog._restart()
		var fresh: Dictionary = catalog.scene.run
		check(fresh.replaces == history.front().id and fresh.parent.is_empty(), "restart is independent")
		check(fresh.selection != history.front().selection, "restart rotates the hazards")
		quit_on_go_back = catalog.back_default
		catalog.scene.free()
		host.free()
	var four: Dictionary = Gen.select_hazards(Level, 0, 42, 4)
	check(four.size() == 4 and four.has_all(Level.required_hazards), "select_hazards should honor hazard_count override of 4")

	var eight_run: Dictionary = Gen.start(Level, [], {}, 8)
	check(eight_run.get("selection", {}).size() == 8, "start should honor hazard_count override of 8")

	var game = Map.instantiate()
	var definition := Gen.scene_definition(Map.resource_path, Level)
	var scene_count := Gen.scene_hazard_count(Map.resource_path, definition.hazard_count)
	check(scene_count == game.effective_hazard_count(), "Modules and F6 should resolve the same count")
	game.hazard_count = 4
	root.add_child(game)
	check(game.effective_hazard_count() == 4, "effective_hazard_count should return inspector override")
	check(game.run.get("selection", {}).size() == 4, "level scene should start with inspector hazard_count (got %d)" % game.run.get("selection", {}).size())
	game.free()

	var fallback_game = Map.instantiate()
	fallback_game.hazard_count = 0
	root.add_child(fallback_game)
	check(fallback_game.effective_hazard_count() == Level.hazard_count, "hazard_count=0 should fall back to LevelDefinition.hazard_count")
	check(fallback_game.run.get("selection", {}).size() == Level.hazard_count, "fallback run should match LevelDefinition.hazard_count")
	fallback_game.free()

	print("Level hazard count failures: ", failures)
	quit(failures)
