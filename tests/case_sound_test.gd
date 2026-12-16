extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if audio == null:
		printerr("Missing shared sound scene")
		quit(1)
		return
	var settings := root.get_node("SettingsManager")
	var path := "user://sound-test-%d.cfg" % OS.get_process_id()
	settings.reload(path)
	settings.set_volume("Effects", 0)
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")))
	settings.set_caption_language("fil")
	settings.reload()
	assert(settings.caption_language == "fil" and settings.volumes.Effects == 0)
	var bar = load("res://ui/gameplay/cinematic_bar.tscn").instantiate()
	root.add_child(bar)
	for tag in ["fire", "earthquake"]:
		for i in 2:
			var seconds: float = bar.play_line(tag, i)
			assert(seconds >= bar.get_node("Voice").stream.get_length())
			var filipino: String = bar.get_node("DialogueBox/DialogueLabel").text
			settings.set_caption_language("en")
			bar.play_line(tag, i)
			assert(bar.get_node("DialogueBox/DialogueLabel").text != filipino)
			settings.set_caption_language("fil")
	bar.stop_line()
	assert(not bar.get_node("Voice").playing)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Case sound tests passed")
	quit()
