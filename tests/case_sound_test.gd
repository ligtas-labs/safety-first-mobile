extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if audio == null:
		printerr("Missing shared sound scene")
		quit(1)
		return
	for bus in ["Ambience", "Effects"]:
		var index := AudioServer.get_bus_index(bus)
		if AudioServer.get_bus_effect_count(index) == 0:
			printerr("Missing dialogue ducking on ", bus)
			quit(1)
			return
		var effect := AudioServer.get_bus_effect(index, 0) as AudioEffectCompressor
		assert(effect != null and effect.sidechain == &"Dialogue")
	var foot: AudioStreamPlayer = audio.get_node("step")
	var original := foot.stream
	foot.stream = audio.get_node("click").stream
	foot.pitch_scale = 0.75
	audio.at("step", Vector3.ZERO)
	var source: AudioStreamPlayer3D = audio.get_node("Spatial/Source0")
	assert(source.stream == foot.stream and source.bus == &"Effects")
	assert(absf(source.pitch_scale - foot.pitch_scale) < 0.08)
	foot.stream = original
	foot.pitch_scale = 1.0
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
	var clips := []
	var shot_counts := {"fire": 2, "earthquake": 2, "intro": 3}
	for tag in shot_counts:
		for i in shot_counts[tag]:
			var seconds: float = bar.play_line(tag, i)
			var voice: AudioStreamPlayer = bar.get_node("Voice")
			assert(voice.bus == &"Dialogue" and voice.stream != null)
			assert(not clips.has(voice.stream))
			clips.append(voice.stream)
			assert(seconds >= voice.stream.get_length() + 0.2)
			assert(voice.stream.mix_rate == 24000 and not voice.stream.stereo)
			assert(voice.stream.format == AudioStreamWAV.FORMAT_16_BITS)
			assert(voice.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED)
			var filipino: String = bar.get_node("DialogueBox/DialogueLabel").text
			settings.set_caption_language("en")
			bar.play_line(tag, i)
			assert(bar.get_node("DialogueBox/DialogueLabel").text != filipino)
			settings.set_caption_language("fil")
	var line: SiteDialogueLine = bar.fire[0]
	line.voice_gain = -3.5
	line.pause_after = 1.25
	line.seconds = 0.5
	var duration: float = bar.play_line("fire", 0)
	assert(is_equal_approx(duration, line.voice.get_length() + 1.25))
	assert(is_equal_approx(bar.get_node("Voice").volume_db, -3.5))
	bar.stop_line()
	assert(not bar.get_node("Voice").playing)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Case sound tests passed")
	quit()
