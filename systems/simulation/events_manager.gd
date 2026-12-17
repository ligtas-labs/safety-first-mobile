class_name EventsManager
extends Node
## Reusable controlled urgent-event director (Fire + T-PASS or Earthquake + Evacuation).
## Triggers at most ONE controlled random safety event per attempt after the trainee
## receives pre-work tasks from the Site Office (weighted randomized delay 38-72s,
## or immediate trigger via Dev Debugger).

signal event_started(kind: String, stage: String)
signal event_stage_changed(kind: String, stage: String)
signal event_resolved(kind: String)

const FIRE_POS := Vector3(-2.6, 0.0, 5.8)
const ASSEMBLY_POS := Vector3(-7.0, 0.0, 16.0)

var active_event := ""          # "", "fire", "earthquake"
var event_stage := ""           # "grab_extinguisher", "extinguish", "evacuate"
var has_triggered_auto := false
var has_extinguisher := false
var elapsed_since_briefing := 0.0
var trigger_delay := 50.0
var auto_event_kind := "fire"
var quake_shake_remaining := 0.0
var _quake_vibe_timer := 0.0
var _aftershock_delay := 0.0
var _tremors := RandomNumberGenerator.new()


func configure_for_attempt(attempt_id: String, already_triggered: bool = false) -> void:
	has_triggered_auto = already_triggered
	active_event = ""
	event_stage = ""
	has_extinguisher = false
	elapsed_since_briefing = 0.0
	quake_shake_remaining = 0.0
	var rng := RandomNumberGenerator.new()
	_tremors.seed = absi((attempt_id + ":aftershock").hash())
	rng.seed = absi((attempt_id + ":urgent-event").hash())
	trigger_delay = rng.randf_range(38.0, 72.0)
	auto_event_kind = "fire" if (rng.randi() % 2 == 0) else "earthquake"


func tick(delta: float, can_auto_trigger: bool, weather_allows_events: bool = true) -> void:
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
	if not active_event.is_empty() or has_triggered_auto or not can_auto_trigger or not weather_allows_events:
		return
	elapsed_since_briefing += delta
	if elapsed_since_briefing >= trigger_delay:
		trigger_event(auto_event_kind)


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
