extends SceneTree

const Map = preload("res://content/cases/work_at_height/work_at_height.tscn")
const Level = preload("res://content/cases/work_at_height/work_at_height.tres")
const Gen = preload("res://systems/simulation/hazard_generator.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("test")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func test() -> void:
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
