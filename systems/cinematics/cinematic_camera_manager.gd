class_name CinematicCameraManager
extends Node
## Reusable 3D cinematic camera director for level entry establishing shots and
## urgent event cut-ins (Fire alarm pan, Earthquake building wobble & rubble).
## Uses pre-baked lightweight AudioStreamWAV clips (zero main-thread audio spikes on mobile!).

signal cinematic_started(tag: String)
signal cinematic_finished(tag: String, skipped: bool)

@export_group("Camera & Sequences")
## Child or external Camera3D used while a cinematic plays.
@export var camera_path := NodePath("Camera3D")
## Editable per-level cinematic sequences keyed by tag (e.g. intro, fire, earthquake).
@export var sequences: Array[CinematicSequence] = []

var is_playing := false
var current_tag := ""

var _cam: Camera3D
var _return_cam: Camera3D
var _overlay: Control
var _skip_button: Button
var _fade_tween: Tween
@onready var audio := get_node("/root/AudioManager")
var _shots: Array = []
var _shot_index := 0
var _shot_elapsed := 0.0
var _rng := RandomNumberGenerator.new()
var _alarm_mode := ""
var _alarm_pulse := 0.0


func setup(camera: Camera3D = null, overlay_ui: Control = null) -> void:
	_cam = camera if camera != null else (get_node_or_null(camera_path) as Camera3D)
	_overlay = overlay_ui
	if _overlay != null:
		_overlay.hide()
		_skip_button = _overlay.get_node_or_null("SkipButton") as Button
		if _skip_button != null and not _skip_button.pressed.is_connected(skip):
			_skip_button.pressed.connect(skip)


func find_sequence(tag: String) -> CinematicSequence:
	for seq in sequences:
		if seq != null and seq.tag == tag:
			return seq
	return null


func has_sequence(tag: String) -> bool:
	var seq := find_sequence(tag)
	return seq != null and not seq.shots.is_empty()


func play_tag(tag: String, return_cam: Camera3D, origin := Vector3.ZERO, root: Node = null) -> bool:
	var seq := find_sequence(tag)
	if seq == null or seq.shots.is_empty():
		return false
	var built := seq.build_shots(origin, root)
	if built.is_empty():
		return false
	var mode := "" if seq.alarm_mode == "none" else seq.alarm_mode
	play_sequence(tag, built, return_cam, mode)
	return true


func play_sequence(tag: String, shots: Array, return_cam: Camera3D, alarm_mode: String = "") -> void:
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
		_update_shot_dialogue(0)
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_overlay.modulate.a = 0.0
		_overlay.show()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_overlay, "modulate:a", 1.0, 0.35)

	_apply_shot_pose(0.0)
	_cam.current = true
	if _alarm_mode == "fire":
		audio.cue("alarm")
	elif _alarm_mode == "earthquake":
		audio.cue("quake")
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
	audio.get_node("alarm").stop()
	audio.get_node("quake").stop()
	if _overlay != null:
		_overlay.stop_line()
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
			audio.cue("alarm")


	var t := clampf(_shot_elapsed / dur, 0.0, 1.0)
	_apply_shot_pose(t)
	if _shot_elapsed >= dur:
		_shot_index += 1
		_shot_elapsed = 0.0
		if _shot_index >= _shots.size():
			_finish(false)
		else:
			_update_shot_dialogue(_shot_index)


func _update_shot_dialogue(idx: int) -> void:
	if _overlay != null:
		var seconds: float = _overlay.play_line(current_tag, idx)
		if seconds > 0:
			_shots[idx].duration = seconds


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
