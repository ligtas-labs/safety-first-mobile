class_name CinematicCameraManager
extends Node
## Reusable 3D cinematic camera director for level entry establishing shots and
## urgent event cut-ins (Fire alarm pan, Earthquake building wobble & rubble).
## Uses pre-baked lightweight AudioStreamWAV clips (zero main-thread audio spikes on mobile!).

signal cinematic_started(tag: String)
signal cinematic_finished(tag: String, skipped: bool)

var is_playing := false
var current_tag := ""

var _cam: Camera3D
var _return_cam: Camera3D
var _overlay: Control
var _title_label: Label
var _dialogue_label: Label
var _skip_button: Button
var _fade_tween: Tween
var _sfx: AudioStreamPlayer
var _alarm_wav: AudioStreamWAV
var _rumble_wav: AudioStreamWAV
var _shots: Array = []
var _shot_index := 0
var _shot_elapsed := 0.0
var _rng := RandomNumberGenerator.new()
var _alarm_mode := ""
var _alarm_pulse := 0.0


func setup(parent_3d: Node3D, overlay_ui: Control) -> void:
	_cam = Camera3D.new()
	_cam.name = "CinematicCamera"
	_cam.fov = 56.0
	_cam.current = false
	parent_3d.add_child(_cam)

	_sfx = AudioStreamPlayer.new()
	_sfx.name = "CinematicSfx"
	add_child(_sfx)
	if DisplayServer.get_name() != "headless":
		_alarm_wav = _bake_alarm_wav()
		_rumble_wav = _bake_rumble_wav()

	_overlay = overlay_ui
	if _overlay != null:
		_overlay.hide()
		_title_label = _overlay.get_node_or_null("DialogueBox/ShotTitle") as Label
		_dialogue_label = _overlay.get_node_or_null("DialogueBox/DialogueLabel") as Label
		_skip_button = _overlay.get_node_or_null("SkipButton") as Button
		if _skip_button != null and not _skip_button.pressed.is_connected(skip):
			_skip_button.pressed.connect(skip)


func play_sequence(tag: String, shots: Array, return_cam: Camera3D, title: String = "", alarm_mode: String = "") -> void:
	if shots.is_empty() or _cam == null:
		return
	current_tag = tag
	_shots = shots.duplicate(true)
	_shot_index = 0
	_shot_elapsed = 0.0
	_return_cam = return_cam
	_alarm_mode = alarm_mode
	_alarm_pulse = 0.0
	is_playing = true

	if _overlay != null:
		if _title_label != null:
			_title_label.text = title
		_update_shot_dialogue(0, title)
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_overlay.modulate.a = 0.0
		_overlay.show()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_overlay, "modulate:a", 1.0, 0.35)

	_apply_shot_pose(0.0)
	_cam.current = true
	if _alarm_mode == "fire":
		_play_clip(_alarm_wav)
	elif _alarm_mode == "earthquake":
		_play_clip(_rumble_wav)
	cinematic_started.emit(tag)


func skip() -> void:
	if not is_playing:
		return
	_finish(true)


func _finish(skipped: bool) -> void:
	var finished_tag := current_tag
	is_playing = false
	current_tag = ""
	_alarm_mode = ""
	_shots.clear()
	if _sfx != null and _sfx.playing:
		_sfx.stop()
	if _cam != null:
		_cam.current = false
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	if _return_cam != null and is_instance_valid(_return_cam):
		_return_cam.current = true
	if _overlay != null:
		_overlay.hide()
	cinematic_finished.emit(finished_tag, skipped)


func _process(delta: float) -> void:
	if not is_playing:
		return
	if _shot_index >= _shots.size():
		_finish(false)
		return
	var shot: Dictionary = _shots[_shot_index]
	var dur: float = maxf(0.15, float(shot.get("duration", 2.0)))
	_shot_elapsed += delta

	if _alarm_mode != "":
		_alarm_pulse += delta
		if _alarm_mode == "fire" and _alarm_pulse >= 0.72:
			_alarm_pulse = 0.0
			_play_clip(_alarm_wav)
		elif _alarm_mode == "earthquake" and _alarm_pulse >= 0.55:
			_alarm_pulse = 0.0
			_play_clip(_rumble_wav)

	var t := clampf(_shot_elapsed / dur, 0.0, 1.0)
	_apply_shot_pose(t)
	if _shot_elapsed >= dur:
		_shot_index += 1
		_shot_elapsed = 0.0
		if _shot_index >= _shots.size():
			_finish(false)
		else:
			_update_shot_dialogue(_shot_index, _title_label.text if _title_label != null else "")


func _update_shot_dialogue(idx: int, fallback_title: String) -> void:
	if idx < 0 or idx >= _shots.size():
		return
	var shot: Dictionary = _shots[idx]
	if _title_label != null and shot.has("heading"):
		_title_label.text = str(shot.get("heading", fallback_title))
	if _dialogue_label != null:
		var line := str(shot.get("dialogue", ""))
		_dialogue_label.text = line
		_dialogue_label.visible = not line.is_empty()


func _apply_shot_pose(t: float) -> void:
	if _shot_index >= _shots.size():
		return
	var shot: Dictionary = _shots[_shot_index]
	var smooth_t := t * t * (3.0 - 2.0 * t)
	var from_pos: Vector3 = shot.get("from_pos", Vector3(0, 6, 16))
	var to_pos: Vector3 = shot.get("to_pos", from_pos)
	var look_from: Vector3 = shot.get("look_from", shot.get("look_at", Vector3.ZERO))
	var look_to: Vector3 = shot.get("look_to", shot.get("look_at", Vector3.ZERO))
	var shake: float = float(shot.get("shake", 0.0))

	_cam.global_position = from_pos.lerp(to_pos, smooth_t)
	var focus_pt := look_from.lerp(look_to, smooth_t)
	if _cam.global_position.distance_squared_to(focus_pt) > 0.001:
		_cam.look_at(focus_pt, Vector3.UP)
	if shake > 0.0:
		_cam.h_offset = _rng.randf_range(-shake, shake)
		_cam.v_offset = _rng.randf_range(-shake, shake)
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0


func _play_clip(clip: AudioStreamWAV) -> void:
	if DisplayServer.get_name() == "headless" or _sfx == null or clip == null:
		return
	_sfx.stream = clip
	_sfx.play()


func _bake_alarm_wav() -> AudioStreamWAV:
	var rate := 11025
	var samples := int(rate * 0.28)
	var buf := PackedByteArray()
	buf.resize(samples * 2)
	for i in samples:
		var t := float(i) / float(rate)
		var freq := 1040.0 if fmod(t, 0.14) < 0.07 else 1420.0
		var v := int(clampf(sin(TAU * freq * t) * 0.22, -1.0, 1.0) * 32767.0)
		buf.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = buf
	return wav


func _bake_rumble_wav() -> AudioStreamWAV:
	var rate := 11025
	var samples := int(rate * 0.35)
	var buf := PackedByteArray()
	buf.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in samples:
		var t := float(i) / float(rate)
		var low := sin(TAU * 52.0 * t) * 0.22 + sin(TAU * 78.0 * t) * 0.12
		var grit := rng.randf_range(-0.08, 0.08)
		var v := int(clampf((low + grit) * 0.72, -1.0, 1.0) * 32767.0)
		buf.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = buf
	return wav
