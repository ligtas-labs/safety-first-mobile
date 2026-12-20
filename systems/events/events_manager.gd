class_name EventsManager
extends Node
## Submission starts emergencies. Only aftershocks use elapsed time.

signal event_started(kind: String, stage: String)
signal event_stage_changed(kind: String, stage: String)
signal event_resolved(kind: String)

const FIRE_POS := Vector3(-5.1, 0.0, 5.46)
const ASSEMBLY_POS := Vector3(-7.0, 0.0, 16.0)

var active_event := ""          # "", "fire", "earthquake"
var event_stage := ""           # "grab_extinguisher", "extinguish", "evacuate"
var has_triggered_auto := false
var has_extinguisher := false
var quake_shake_remaining := 0.0
var _quake_vibe_timer := 0.0
var _aftershock_delay := 0.0
var _tremors := RandomNumberGenerator.new()


func configure_for_attempt(attempt_id: String, already_triggered: bool = false) -> void:
	has_triggered_auto = already_triggered
	active_event = ""
	event_stage = ""
	has_extinguisher = false
	quake_shake_remaining = 0.0
	_tremors.seed = absi((attempt_id + ":aftershock").hash())


func tick(delta: float, _can_auto_trigger: bool, _weather_allows_events: bool = true) -> void:
	if active_event == "earthquake" and quake_shake_remaining <= 0.0:
		_aftershock_delay -= delta
		if _aftershock_delay <= 0.0:
			quake_shake_remaining = _tremors.randf_range(0.65, 1.15)
			_quake_vibe_timer = 0.0
	if quake_shake_remaining > 0.0:
		quake_shake_remaining = maxf(0.0, quake_shake_remaining - delta)
		if quake_shake_remaining == 0.0:
			_aftershock_delay = _tremors.randf_range(0.85, 1.9)
			return
		_quake_vibe_timer -= delta
		if _quake_vibe_timer <= 0.0:
			_quake_vibe_timer = 0.28
			if OS.has_feature("android"):
				Input.vibrate_handheld(90)


## Rebuild an in-progress response without replaying the cinematic or issuing another event.
func restore_response(kind: String, stage: String) -> void:
	active_event = kind
	event_stage = stage
	has_triggered_auto = true
	has_extinguisher = kind == "fire" and stage == "extinguish"
	if kind == "earthquake":
		_aftershock_delay = 0.9


func trigger_event(kind: String, force_debug: bool = false) -> void:
	if not active_event.is_empty():
		return
	if has_triggered_auto and not force_debug:
		return
	has_triggered_auto = true
	active_event = kind
	has_extinguisher = false
	if kind == "fire":
		event_stage = "grab_extinguisher"
	else:
		event_stage = "evacuate"
		quake_shake_remaining = 3.6
		_quake_vibe_timer = 0.0
		_aftershock_delay = 0.0
	event_started.emit(active_event, event_stage)


func pickup_extinguisher() -> void:
	if active_event != "fire" or event_stage != "grab_extinguisher":
		return
	has_extinguisher = true
	event_stage = "extinguish"
	if OS.has_feature("android"):
		Input.vibrate_handheld(35)
	event_stage_changed.emit(active_event, event_stage)


func complete_tpass() -> void:
	if active_event != "fire":
		return
	has_extinguisher = false
	event_stage = "evacuate"
	event_stage_changed.emit(active_event, event_stage)


func resolve_event() -> void:
	if active_event.is_empty():
		return
	var finished := active_event
	active_event = ""
	event_stage = ""
	has_extinguisher = false
	quake_shake_remaining = 0.0
	_aftershock_delay = 0.0
	_quake_vibe_timer = 0.0
	event_resolved.emit(finished)


func is_evacuating() -> bool:
	return not active_event.is_empty()
