extends Node3D
## Isolated fixtures. No case, account, attempt or save repository is opened.

const WEATHER := ["morning", "afternoon", "evening", "rainy"]
const MOTIONS := ["", "Walk", "Survey", "Carry", "EvacRun", "Worried", "Fire", "DuckCover", "Rain", "Rest"]

@onready var player := $Player
@onready var controls := $HUD/MobileControls
@onready var conditions := $Conditions
@onready var events := $Events
@onready var hint: Label = $Tools/Message/Hint
@onready var tpass := $Activity/TPass
@onready var held := $Player/Camera3D/HeldExtinguisher
@onready var dialogue := $Activity/Dialogue
@onready var sound := get_node("/root/AudioManager")
var last_stop := 0
var gloves := false
var crew_seed := 0
var photos := {}
var shot_time := 0.0
var shot_index := 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		controls.handle_book_back()


func _enter_tree() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(960, 540)
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	elif DisplayServer.get_name() != "headless" and window.size.x < window.size.y:
		window.size = Vector2i(1152, 648)
		window.move_to_center()


func _ready() -> void:
	$ModelLibrary.closed.connect(_return_to_site)
	controls.reserved_controls.append($Tools/Bar)
	controls.set_action_label("Inspect", false)
	player.contextual_interact = _inspect
	player.inspected.connect(_inspect_target)
	$Tools/Bar/Actions/Area.item_selected.connect(jump)
	$Tools/Bar/Actions/Weather.item_selected.connect(set_weather)
	$Tools/Bar/Actions/Motion.item_selected.connect(set_motion)
	$Tools/Bar/Actions/Reset.pressed.connect(reset)
	$Tools/Bar/Actions/Shuffle.pressed.connect(_new_crew)
	$Tools/Bar/Actions/Gloves.pressed.connect(_toggle_gloves)
	for pad in $Pads.get_children():
		pad.body_entered.connect(_entered.bind(pad.name))
	tpass.joystick = controls.base
	tpass.squeeze_changed.connect(_spray)
	tpass.completed.connect(_finished_spray)
	tpass.cancelled.connect(_end_drill)
	dialogue.get_node("SkipButton").pressed.connect(_stop_dialogue)
	events.configure_for_attempt("sandbox", true)
	sound.get_node("Voices").setup(player, $Crew.get_children(), events, dialogue)
	reset()


func _exit_tree() -> void:
	if is_instance_valid(sound):
		sound.leave_site()


func _physics_process(delta: float) -> void:
	if $ModelLibrary.visible: return
	if controls.move_finger < 0:
		controls.move_input = Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
		).limit_length()
	if player.position.y < -2:
		reset()
	$Atmosphere/Rain.position = Vector3(player.position.x, 14, player.position.z)
	events.tick(delta, false)
	if tpass.visible:
		_aim_at_fire()
	if events.active_event == "earthquake":
		var strength: float = minf(events.quake_shake_remaining, 1.0) * .018
		player.camera.h_offset = strength * sin(Time.get_ticks_msec() * .037)
		player.camera.v_offset = strength * cos(Time.get_ticks_msec() * .043)
	if dialogue.visible:
		shot_time -= delta
		if shot_time <= 0:
			shot_index += 1
			shot_time = dialogue.play_line(events.active_event, shot_index)
			if shot_time <= 0:
				_stop_dialogue()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if $ModelLibrary.visible:
		if event.keycode == KEY_ESCAPE: $ModelLibrary.close()
		return
	match event.keycode:
		KEY_R: reset()
		KEY_E:
			if not tpass.visible:
				_inspect()
		KEY_ESCAPE: _end_drill()



func _return_to_site() -> void:
	$Tools/Bar/Actions/Area.select(last_stop)
	player.set_input_enabled(true)


func jump(index: int) -> void:
	if index == $Stops.get_child_count():
		player.set_input_enabled(false)
		$ModelLibrary.open()
		return
	last_stop = index
	_end_drill()
	$Tools/Bar/Actions/Area.select(index)
	var stop: Marker3D = $Stops.get_child(index)
	player.global_transform = stop.global_transform
	player.velocity = Vector3.ZERO
	player.camera.rotation = Vector3(-0.48 if stop.name in [&"Wiring", &"Walkway"] else -0.2, 0, 0)
	hint.text = "Aim at a model and tap Inspect"
	if stop.name == &"Equipment":
		hint.text = "Inspect items on the rack to change the worker’s PPE"
	if index == 0:
		hint.text = "Step on a pad to start" if OS.has_feature("android") else "WASD to move     Drag to look     E to inspect     R to reset"


func reset() -> void:
	photos.clear()
	$Equipment/Mannequin.apply_uniform()
	for item in $Equipment/PPE/Items.get_children():
		CharacterAppearance.set_gear($Equipment/Mannequin/Model, item.name, false)
	jump(0)
	set_weather(1)
	set_motion(0)
	gloves = false
	player.set_gloves_equipped(false)


func set_weather(index: int) -> void:
	$Tools/Bar/Actions/Weather.select(index)
	var preset = conditions.apply_to_scene(WEATHER[index], $Sun, $Environment,
		$Ground/Surface.mesh.material, $Atmosphere/Rain, $Atmosphere/Lights)
	$Hazards/weather1.set_rainfall(preset.is_rainy)
	$Hazards/electrical2.set_rainfall(preset.is_rainy)
	sound.weather(preset.is_rainy, preset.condition_id)


func set_motion(index: int) -> void:
	$Tools/Bar/Actions/Motion.select(index)
	for worker in $Crew.get_children():
		var clip: String = worker.idle_clip if index == 0 else MOTIONS[index]
		worker.preview_motion(clip)
		worker.get_node("Caption").text = str(worker.name).capitalize() + "\n" + clip.capitalize()


func _new_crew() -> void:
	crew_seed += 1
	for worker in $Crew.get_children() + $Hazards.get_children():
		if worker.has_method("apply_uniform"):
			worker.apply_uniform(crew_seed)
	hint.text = "Crew variation %d" % crew_seed


func _toggle_gloves() -> void:
	gloves = not gloves
	player.set_gloves_equipped(gloves)
	hint.text = "Gloves on" if gloves else "Gloves off"


func _inspect() -> bool:
	var ray: RayCast3D = $Player/Camera3D/CaptureRay
	ray.force_raycast_update()
	var target := ray.get_collider() as Node
	if not target or target == $Ground:
		hint.text = "Aim the crosshair at a model"
		return false
	_inspect_target(target)
	return true


func _inspect_target(target: Node) -> void:
	if target.has_meta("ppe_item"):
		var item := StringName(target.get_meta("ppe_item"))
		var model: Node3D = $Equipment/Mannequin/Model
		var equipped: bool = not model.get_node(NodePath(item)).visible
		CharacterAppearance.set_gear(model, item, equipped)
		sound.cue("gear")
		hint.text = "%s %s" % [target.get_meta("ppe_label"), "on" if equipped else "off"]
	elif target.has_meta("description"):
		photos[target.name] = true
		hint.text = "%s     %d / %d inspected" % [target.get_meta("description"), photos.size(), $Hazards.get_child_count()]
		sound.cue("shutter")
	else:
		hint.text = str(target.get_parent().name if target.name == &"Body" else target.name).capitalize()
		sound.cue("inspect")


func _entered(body: Node, pad: StringName) -> void:
	if body != player:
		return
	if pad == &"Rain":
		set_weather(1 if conditions.is_rainy() else 3)
	elif pad == &"Assembly":
		if events.event_stage == "evacuate":
			_end_drill()
			hint.text = "Assembly reached     Drill complete"
	elif events.active_event.is_empty():
		events.trigger_event(str(pad).to_lower(), true)
		if pad == &"Fire":
			events.pickup_extinguisher()
			$Fire.process_mode = Node.PROCESS_MODE_INHERIT
			$Fire.show()
			$Fire.reset_fire()
			sound.start_fire($Fire.global_position)
			player.camera.rotation.y = 0.0
			_aim_at_fire()
			held.reset_pose()
			held.show()
			$Player/Camera3D/Hands.hide()
			controls.movement_only = true
			controls.inspect_button.hide()
			$Tools.hide()
			tpass.open_minigame($Fire, held)
		else:
			$Debris.process_mode = Node.PROCESS_MODE_INHERIT
			$Debris.show()
			hint.text = "Walk to the green assembly point"
			sound.cue("quake")
			shot_index = 0
			shot_time = dialogue.play_line("earthquake", 0)
			dialogue.show()
			$Tools/Dot.hide()
			$Tools/Message.hide()
			set_motion(7)


func _aim_at_fire() -> void:
	var offset: Vector3 = $Fire.global_position - player.global_position
	var distance := Vector2(offset.x, offset.z).length()
	player.rotation.y = atan2(-offset.x, -offset.z)
	player.camera.rotation.x = -atan2(player.camera.global_position.y - 0.48, distance)
	if distance > 6:
		_end_drill()


func _spray(active: bool) -> void:
	if active:
		sound.cue("spray")
	else:
		sound.get_node("spray").stop()


func _stop_dialogue() -> void:
	dialogue.stop_line()
	dialogue.hide()
	$Tools/Dot.show()
	sound.get_node("quake").stop()
	$Tools/Message.show()


func _stow() -> void:
	tpass.close_minigame()
	controls.movement_only = false
	controls.inspect_button.show()
	held.hide()
	$Player/Camera3D/Hands.show()
	$Tools.show()
	sound.stop_fire()


func _finished_spray() -> void:
	_stow()
	events.complete_tpass()
	hint.text = "Walk to the green assembly point"


func _end_drill() -> void:
	_stow()
	_stop_dialogue()
	for prop in [$Fire, $Debris]:
		prop.hide()
		prop.process_mode = Node.PROCESS_MODE_DISABLED
	if events.active_event == "earthquake":
		set_motion(0)
	events.resolve_event()
	player.camera.h_offset = 0
	player.camera.v_offset = 0
