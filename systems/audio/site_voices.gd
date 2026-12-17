extends Node
## A single moving voice keeps chatter, emergency calls and coughing mutually exclusive.

@export_group("Normal shift")
@export var officer: Array[AudioStream]
@export var worker: Array[AudioStream]
@export var morning: Array[AudioStream]
@export var afternoon: Array[AudioStream]
@export var evening: Array[AudioStream]
@export_group("Reactions")
@export var fire_call: Array[AudioStream]
@export var quake_call: Array[AudioStream]
@export var cough: Array[AudioStream]
@export_group("Pacing")
@export_range(0.0, 1.0, 0.01) var greeting_chance := 0.09
@export var hearing_distance := 4.5
@export var dust_radius := 1.9

@onready var voice: AudioStreamPlayer3D = $Voice
var _listener: Node3D
var _actors: Array[Node3D] = []
var _events: EventsManager
var _story: Control
var _speaker: Node3D
var _condition := ""
var _event := ""
var _called: Array[Node3D] = []
var _next_call := 0.0
var _next_roll := 0.0
var _time := 0.0
var _greet_after := {}
var _cough_after := {}
var _last_clip := {}
var _random := RandomNumberGenerator.new()


func setup(listener: Node3D, actors: Array, events: EventsManager, story: Control) -> void:
	clear()
	_listener = listener
	_events = events
	_story = story
	for actor in actors:
		if actor.has_method("start_evacuation"):
			_actors.append(actor)
	_next_roll = 6.0
	$Check.start()
	set_process(true)


func clear() -> void:
	set_process(false)
	$Check.stop()
	voice.stop()
	_speaker = null
	_listener = null
	_events = null
	_story = null
	_actors.clear()
	_called.clear()
	_greet_after.clear()
	_cough_after.clear()
	_event = ""
	_time = 0.0


func set_condition(condition: String) -> void:
	_condition = condition


func _process(delta: float) -> void:
	if not is_instance_valid(_listener):
		set_process(false)
		return
	_time += delta
	if _events.active_event != _event:
		_event = _events.active_event
		_called.clear()
		_next_call = _time + _random.randf_range(0.5, 2.5)
		_next_roll = _time + 35.0
		voice.stop()
	if _story.visible:
		if voice.playing:
			voice.stop()
		_next_call += delta
		return
	if not voice.playing:
		return
	if not _nearby(_speaker, voice.max_distance):
		voice.stop()
	else:
		voice.global_position = _speaker.global_position + Vector3.UP * 1.5


func _nearby(actor: Node3D, radius: float) -> bool:
	return is_instance_valid(actor) and actor.is_visible_in_tree() and actor.can_process() \
		and actor.global_position.distance_squared_to(_listener.global_position) <= radius * radius


func _check() -> void:
	if not is_instance_valid(_listener) or _story.visible or voice.playing:
		return
	if not _event.is_empty():
		_emergency_call()
		return
	if not _listener.is_input_enabled():
		return
	for plume in get_tree().get_nodes_in_group("dust_plumes"):
		if _nearby(plume, 7.0 + dust_radius) and _cough_near(plume):
			return
	if _time < _next_roll:
		return
	_next_roll = _time + 5.0
	if _random.randf() >= greeting_chance:
		return
	var candidates: Array[Node3D] = []
	for actor in _actors:
		if _nearby(actor, hearing_distance) and actor.state in ["idle", "patrol", "sheltered"] \
				and _time >= _greet_after.get(actor, 0.0):
			candidates.append(actor)
	if candidates.is_empty():
		return
	var actor := candidates[_random.randi_range(0, candidates.size() - 1)]
	var bank := "worker"
	if actor.indoor or actor.role == "SafetyOfficer":
		bank = "officer"
	elif _condition in ["morning", "afternoon", "evening"] and _random.randf() < 0.5:
		bank = _condition
	_play(actor, bank, hearing_distance + 1.5)
	_greet_after[actor] = _time + _random.randf_range(85.0, 140.0)
	_next_roll = _time + _random.randf_range(40.0, 65.0)


func _emergency_call() -> void:
	if _called.size() >= 2 or _time < _next_call or _events.quake_shake_remaining > 0.0:
		return
	for actor in _actors:
		if _nearby(actor, 7.0) and actor.state == "evacuating" and actor not in _called:
			if not _play(actor, "fire_call" if _event == "fire" else "quake_call", 9.0):
				return
			_called.append(actor)
			_next_call = _time + voice.stream.get_length() + _random.randf_range(0.5, 2.5)
			return


func _cough_near(plume: Node3D) -> bool:
	for actor in [_listener] + _actors:
		if not _nearby(actor, 7.0) or _time < _cough_after.get(actor, 0.0):
			continue
		if actor.global_position.distance_to(plume.global_position) <= dust_radius:
			_play(actor, "cough", 8.0)
			_cough_after[actor] = _time + _random.randf_range(8.0, 15.0)
			return true
	return false


func _play(actor: Node3D, bank: String, radius: float) -> bool:
	var clips: Array = get(bank)
	if clips.is_empty():
		return false
	var index := _random.randi_range(0, clips.size() - 1)
	if index == _last_clip.get(bank, -1):
		index = (index + 1) % clips.size()
	_last_clip[bank] = index
	if clips[index] == null:
		return false
	_speaker = actor
	voice.stream = clips[index]
	voice.max_distance = radius
	voice.bus = &"Effects" if bank == "cough" else &"Dialogue"
	voice.volume_db = -5.0 if _event.is_empty() else -2.0
	if bank == "cough":
		voice.volume_db = -10.0
	voice.global_position = actor.global_position + Vector3.UP * 1.5
	if DisplayServer.get_name() != "headless":
		voice.play()
	return true
