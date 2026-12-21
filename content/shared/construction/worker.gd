@tool
extends PhysicsBody3D
## Shared by stationary crew, walking crew and the posed inspection subjects.
## Paths belong to the map. The rig faces local +Z and has no root travel.

const Variation := preload("res://systems/characters/character_variation.gd")
const Appearance := preload("res://systems/characters/character_appearance.gd")

@export var evacuation_path: NodePath
@export var role := "GeneralWorker"
@export var missing_piece: StringName
@export var indoor := false
@export var hearing_protection := false
@export var idle_clip := "Survey"

@onready var model: Node3D = $Walker if has_node("Walker") else $Model
@onready var animator: AnimationPlayer = model.get_node("AnimationPlayer")
@onready var origin := global_position
@onready var home_yaw := model.rotation.y

var profile: Resource
var state := "idle"
var _waypoints: Array[Vector3] = []
var _target := Vector3.ZERO
var _duck_timer := 0.0
var _evac_after_duck := false


func _ready() -> void:
	# The seated head moves below the standing bounds of the separate PPE meshes.
	if idle_clip == "Rest":
		for part in model.get_children():
			if part is MeshInstance3D:
				part.extra_cull_margin = 0.6
	if Engine.is_editor_hint():
		set_physics_process(false)
		if not missing_piece.is_empty():
			model.get_node(NodePath(missing_piece)).hide()
		if idle_clip == "Rest":
			animator.play(idle_clip)
			animator.seek(0.0, true)
			animator.pause()
		return
	if OS.has_feature("android"):
		# Keep the full visible rig. Accessories inside its silhouette don't need
		# another skinned sun-shadow pass.
		for part in model.get_children():
			if part is MeshInstance3D and part.name in [
				&"IDCard", &"Harness", &"Glasses", &"Stubble", &"Mustache",
				&"Earplugs", &"HelmetMuffs", &"Mask",
			]:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if has_node("Bench"):
		$Bench.top_level = true
	apply_uniform()
	_resume_work()


func apply_uniform(seed_value := 0) -> void:
	var job := str(name) if Variation.ROLE_PRESETS.has(str(name)) else role
	profile = Variation.generate(job, seed_value, str(name))
	Appearance.apply_profile(model, profile)
	if not missing_piece.is_empty():
		Appearance.set_gear(model, missing_piece, false)
	if model.has_node("HelmetMuffs"):
		Appearance.set_gear(model, &"Earplugs", hearing_protection)


func _play_loop(clip: String, speed := 1.0) -> void:
	model.get_node("Load").visible = clip == "Carry"
	animator.speed_scale = speed
	animator.play(clip, 0.16 if animator.is_playing() else 0.0)


func preview_motion(clip: String) -> void:
	if animator.has_animation(clip):
		_play_loop(clip)


func _resume_work() -> void:
	state = "idle"
	_play_loop(idle_clip)
	animator.seek(float(absi(str(name).hash()) % 100) / 100.0 * animator.current_animation_length, true)


func _read_path(path: NodePath) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var route := get_node_or_null(path) as Path3D if not path.is_empty() else null
	if route != null and route.curve != null:
		for i in route.curve.point_count:
			points.append(route.to_global(route.curve.get_point_position(i)))
	return points


func _exit_points(target: Vector3) -> Array[Vector3]:
	var route := _read_path(evacuation_path)
	if route.size() >= 2:
		route[-1] = target
		return route
	if origin.y > 1.5 or indoor:
		return []
	if global_position.x < -2.0:
		return [Vector3(-7, 0, 9.6), Vector3(-7, 0, 13), target]
	return [Vector3(0, 0, 9.6), Vector3(0, 0, 13), Vector3(0, 0, 15.2), target]


func _interrupt_work() -> void:
	_evac_after_duck = false


func start_duck_cover(then_evacuate := false, hold_seconds := 4.2, muster_slot := Vector3(-6.2, 0, 15.8)) -> void:
	_interrupt_work()
	state = "duck_cover"
	_duck_timer = hold_seconds
	_evac_after_duck = then_evacuate
	_target = muster_slot
	_play_loop("DuckCover")


func wait_under_cover(slot: Vector3) -> void:
	_interrupt_work()
	_waypoints.clear()
	if not indoor:
		global_position = slot
	state = "sheltered"
	_play_loop("Worried")


func start_evacuation(target := Vector3(-6.2, 0, 15.8), reason := "evacuation") -> void:
	_interrupt_work()
	_target = target
	var rain := reason == "rain"
	if not _waypoints.is_empty():
		# A drill may interrupt the rain walk midway down either staircase.
		_waypoints[-1] = target
	elif global_position.z < 13.0:
		_waypoints = _exit_points(target)
	else:
		_waypoints = [target]
	if _waypoints.is_empty():
		# The office is enclosed. Never walk through its solid walls.
		state = "sheltered" if rain else "worried"
		_play_loop("Worried")
		return
	state = "rain" if rain else "evacuating"
	_play_loop("Rain" if rain else ("Fire" if reason == "fire" else "EvacRun"))


func stop_evacuation() -> void:
	_interrupt_work()
	_waypoints.clear()
	global_position = origin
	model.rotation.y = home_yaw
	_resume_work()


func _face_world_dir(dir: Vector3, delta: float) -> void:
	var yaw := atan2(dir.x, dir.z) - global_rotation.y
	model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, delta * 12.0))


var _last_step: Vector3


func _physics_process(delta: float) -> void:
	if global_position.distance_squared_to(_last_step) > 0.85:
		if _last_step != Vector3.ZERO and is_visible_in_tree():
			get_node("/root/AudioManager").at("step", global_position)
		_last_step = global_position
	if state == "duck_cover" and _evac_after_duck:
		_duck_timer -= delta
		if _duck_timer <= 0:
			start_evacuation(_target)
		return
	if state != "evacuating" and state != "rain":
		return
	var offset := _waypoints[0] - global_position
	if offset.length_squared() < 0.0025:
		_waypoints.pop_front()
		if _waypoints.is_empty():
			state = "sheltered" if state == "rain" else "mustered"
			_play_loop("Worried")
		return
	_face_world_dir(offset, delta)
	var speed := 1.7 if state == "rain" or absf(offset.y) > .05 else 2.4
	animator.speed_scale = speed / 2.4
	global_position += offset.limit_length(speed * delta)
