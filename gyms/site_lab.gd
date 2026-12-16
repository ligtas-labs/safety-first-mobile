extends Node3D
## A disposable Case 1 instance. No repository is attached.

@onready var site := $Case


func _enter_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	var level := $Case
	level.run = level.Generator.start(level.LEVEL, [])
	level.run.merge({
		"entered": true, "office_briefed": true, "intro_seen": true,
		"urgent_event_triggered": true, "weather": "afternoon",
		"ppe": ["Helmet", "Boots", "Vest", "Gloves"],
		"position": Vector3(0, 1, 11.15), "yaw": 0.0, "pitch": -0.18,
	}, true)


func _ready() -> void:
	site.set_development_mode(false)
	site._action(0)
	site.guide_toggle.button_pressed = false
	site.leave.connect(func(_action, _run): _reset())
	for pad in $Pads.get_children():
		pad.body_entered.connect(_entered.bind(pad.name))
	$Tools/Actions/Reset.pressed.connect(_reset)
	$Tools/Actions/App.pressed.connect(_open_app)


func _process(_delta: float) -> void:
	$Tools.visible = site.mode == "" and not site.cinematic_manager.is_playing
	$Tools/Actions.position.y = 84 if site.event_banner.visible else 6


func _entered(body: Node, kind: StringName) -> void:
	if body != site._player or site.mode != "" or not site.events_manager.active_event.is_empty():
		return
	if kind == &"Rain":
		site._set_weather("afternoon" if site.run.weather == "rainy" else "rainy")
	else:
		site._set_weather("afternoon")
		site.events_manager.trigger_event(str(kind).to_lower(), true)


func _reset() -> void:
	get_tree().reload_current_scene.call_deferred()


func _open_app() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	get_tree().change_scene_to_file.call_deferred("res://app/main.tscn")
