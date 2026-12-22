extends GdUnitTestSuite

const Site = preload("res://content/cases/work_at_height/work_at_height.tscn")


func test_objective_guidance_tracks_progress_and_respects_camera_and_pause() -> void:
	var game = auto_free(Site.instantiate())
	game.run = game.Generator.start(game.LEVEL, [])
	add_child(game)
	var marker = game.get_node_or_null("Practice/Waypoint")
	assert_object(marker).is_not_null()
	if marker == null: return
	game._action(0)
	game._update_task_guide()
	assert_bool(marker.visible).is_true()
	assert_str(marker.get_node("Title").text).is_equal("Site office")
	var before: String = marker.get_node("Distance").text
	assert_str(before).ends_with(" m")
	game._player.position = Vector3(5, 1, 16.5)
	game._camera.look_at(game.get_node("Site/Office/OfficeWindow").global_position)
	game._update_prompt()
	game._update_task_guide()
	assert_str(marker.get_node("Distance").text).is_not_equal(before)
	assert_str(marker.get_node("Hint").text).is_equal("Tap Interact")
	game.run.office_briefed = true
	game._update_task_guide()
	assert_str(marker.get_node("Title").text).is_equal("PPE locker")
	game._capture_in_progress = true
	game._update_task_guide()
	assert_bool(marker.visible).is_false()
	game._capture_in_progress = false
	game.run.entered = true
	game._update_task_guide()
	assert_bool(marker.visible).is_false()
	game.drill = "Earthquake"
	game._update_task_guide()
	assert_str(marker.get_node("Title").text).is_equal("Assembly point")
	game.mode = "pause"
	game._update_task_guide()
	assert_bool(marker.visible).is_false()


func test_direction_clamps_behind_camera_and_clears_the_checklist() -> void:
	var game = auto_free(Site.instantiate())
	game.run = game.Generator.start(game.LEVEL, [])
	add_child(game)
	var marker = game.get_node("Practice/Waypoint")
	for side in [-1, 1]:
		var target = game._camera.to_global(Vector3(side * 10, 0, 4))
		marker.track(game._camera, Vector3.ZERO, target, "Goal", "Go here", false)
		marker._place()
		assert_bool(marker.get_viewport_rect().encloses(marker.get_global_rect())).is_true()
		assert_bool(marker.get_global_rect().intersects(game.guide_panel.get_global_rect())).is_false()
		assert_bool(marker.get_node("Direction").rotation * side < 0).is_true()
