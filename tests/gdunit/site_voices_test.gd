extends GdUnitTestSuite


func test_site_voices_follow_proximity_and_emergencies() -> void:
	var game = load("res://content/cases/work_at_height/work_at_height.tscn").instantiate()
	# The proximity fixture needs a crew member below the scaffold.
	var staffed = game.LEVEL.duplicate()
	staffed.event_order = ["activity"] as Array[String]
	game.run = game.Generator.start(staffed, [])
	game.run.entered = true
	game.run.intro_seen = true
	add_child(game)
	auto_free(game)
	await get_tree().process_frame
	var voices = get_node("/root/AudioManager/Voices")
	var officer = game.get_node("Site/Office/Engineer")
	var worker = game.get_node("Site/Crew")
	var player = game.get_node("Player")
	var events = game.events_manager
	var story = game.cinematic_bar
	voices.setup(player, [officer, worker], events, story)
	voices.get_node("Check").stop()
	voices.set_process(false)
	story.hide()
	game._hold_crew(false)
	player.set_input_enabled(true)
	officer.show()
	worker.show()
	officer.state = "idle"
	player.position = Vector3(50, 0, 50)
	voices.greeting_chance = 1.0
	voices._time = 10.0
	voices._check()
	assert_object(voices._speaker).is_null()
	officer.global_position = player.global_position + Vector3.RIGHT
	voices._time += 6.0
	voices._check()
	assert_bool(voices.officer.has(voices.voice.stream)).is_true()
	assert_float(voices._next_roll - voices._time).is_greater_equal(40.0)
	voices.voice.stop()
	var plume = auto_free(load("res://content/shared/hazards/exposure/exposure1.tscn").instantiate())
	add_child(plume)
	plume.global_position = player.global_position
	voices._check()
	assert_bool(voices.cough.has(voices.voice.stream)).is_true()
	assert_object(voices._speaker).is_same(player)
	voices.voice.stop()
	voices._check()
	assert_object(voices._speaker).is_same(officer)
	voices.voice.stop()
	assert_bool(voices._cough_near(plume)).is_false()
	worker.global_position = player.global_position
	worker.state = "evacuating"
	for event in ["fire", "earthquake"]:
		events.active_event = event
		voices._process(0.1)
		voices._check()
		assert_int(voices._called.size()).is_zero()
		voices._time += 3
		story.show()
		voices._check()
		assert_int(voices._called.size()).is_zero()
		story.hide()
		voices._check()
		assert_bool((voices.fire_call if event == "fire" else voices.quake_call).has(voices.voice.stream)).is_true()
		assert_object(voices._speaker).is_same(worker)
		voices.voice.stop()
		voices._time += 10
		voices._check()
		assert_int(voices._called.size()).is_equal(1)
	voices.greeting_chance = 0.09


func test_cinematic_shows_only_the_selected_caption() -> void:
	var bar = auto_free(load("res://ui/gameplay/cinematic_bar.tscn").instantiate())
	add_child(bar)
	var settings = get_node("/root/SettingsManager")
	var previous: String = settings.caption_language
	var box = bar.get_node("DialogueBox")
	assert_int(box.get_child_count()).is_equal(1)
	for language in ["fil", "en"]:
		settings.caption_language = language
		for line_index in bar.intro.size():
			var line: SiteDialogueLine = bar.intro[line_index]
			var duration: float = bar.play_line("intro", line_index)
			var caption: String = line.filipino if language == "fil" else line.english
			assert_str(box.get_node("DialogueLabel").text).is_equal(caption)
			assert_float(duration).is_greater_equal(line.voice.get_length() + line.pause_after)
	bar.stop_line()
	settings.caption_language = previous
	assert_str(box.get_node("DialogueLabel").text).is_empty()
