extends StaticBody3D

const CharacterVariation := preload("res://systems/characters/character_variation.gd")
const CharacterAppearance := preload("res://systems/characters/character_appearance.gd")

@export var evacuation_path: NodePath = NodePath("")
var profile: Resource
var _home_position := Vector3.ZERO
var _home_rotation := Vector3.ZERO
var _animator: AnimationPlayer
var state := "idle"  # "idle", "duck_cover", "evacuating", "mustered"
var _waypoints: Array[Vector3] = []
var _wp_index := 0
var _duck_timer := 0.0
var _evac_after_duck := false
var _muster_target := Vector3(-6.2, 0.0, 15.8)


func _ready() -> void:
	_home_position = global_position
	_home_rotation = rotation
	apply_uniform()
	_animator = $Model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_loop("Survey", 1.0)
	if _animator != null and has_meta("variant") and _animator.has_animation("Survey"):
		_animator.seek(1.3, true)


func _play_loop(anim_name: String, speed: float = 1.0) -> void:
	if _animator == null:
		return
	var target_anim := anim_name if _animator.has_animation(anim_name) else "Survey"
	if not _animator.has_animation(target_anim):
		return
	_animator.get_animation(target_anim).loop_mode = Animation.LOOP_LINEAR
	_animator.speed_scale = speed
	if _animator.current_animation != target_anim or not _animator.is_playing():
		_animator.play(target_anim)


func _is_enclosed_or_elevated() -> bool:
	# Upper-deck Surveyor or Engineer inside the enclosed Site Office booth must not clip through walls.
	if _home_position.y > 1.5:
		return true
	if name == "Engineer" or (_home_position.x < -5.8 and _home_position.z < 4.4 and _home_position.z > -0.6):
		return true
	return false


func _build_safe_exit_path(muster_slot: Vector3) -> Array[Vector3]:
	if _is_enclosed_or_elevated():
		return []
	if not evacuation_path.is_empty():
		var enode := get_node_or_null(evacuation_path) as Path3D
		if enode != null and enode.curve != null and enode.curve.point_count >= 2:
			var custom: Array[Vector3] = []
			for i in enode.curve.point_count:
				custom.append(enode.to_global(enode.curve.get_point_position(i)))
			custom[custom.size() - 1] = Vector3(muster_slot.x, global_position.y, muster_slot.z)
			return custom
	var y := global_position.y
	var path: Array[Vector3] = []
	if global_position.z < 12.2:
		if global_position.x < -2.0:
			path.append(Vector3(-7.0, y, 9.6))
			path.append(Vector3(-7.0, y, 12.6))
		else:
			path.append(Vector3(0.0, y, 9.6))
			path.append(Vector3(0.0, y, 12.6))
			path.append(Vector3(0.0, y, 15.2))
	path.append(Vector3(muster_slot.x, y, muster_slot.z))
	return path


func start_duck_cover(then_evacuate: bool = false, hold_seconds: float = 4.2, muster_slot: Vector3 = Vector3(-6.2, 0.0, 15.8)) -> void:
	state = "duck_cover"
	_duck_timer = hold_seconds
	_evac_after_duck = then_evacuate and not _is_enclosed_or_elevated()
	_muster_target = muster_slot
	_play_loop("DuckCover", 1.0)


func start_evacuation(target: Vector3 = Vector3(-6.2, 0.0, 15.8)) -> void:
	_muster_target = target
	_waypoints = _build_safe_exit_path(target)
	_wp_index = 0
	if _waypoints.is_empty():
		state = "duck_cover"
		_evac_after_duck = false
		_play_loop("DuckCover", 1.0)
		return
	state = "evacuating"
	_play_loop("EvacRun", 1.15)


func stop_evacuation() -> void:
	state = "idle"
	_waypoints.clear()
	_wp_index = 0
	_evac_after_duck = false
	global_position = _home_position
	rotation = _home_rotation
	_play_loop("Survey", 1.0)


func _physics_process(delta: float) -> void:
	if state == "duck_cover":
		if _evac_after_duck:
			_duck_timer -= delta
			if _duck_timer <= 0.0:
				start_evacuation(_muster_target)
		return
	if state != "evacuating":
		return
	if _wp_index >= _waypoints.size():
		state = "mustered"
		_play_loop("Survey", 1.0)
		return
	var goal := _waypoints[_wp_index]
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length() <= 0.45:
		_wp_index += 1
		return
	var dir := to_goal.normalized()
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 10.0))
	global_position += dir * minf(2.35 * delta, to_goal.length())


const ROLES := {
	"Engineer": {"Helmet":"fff8ed", "Shirt":"92bada", "Vest":"b7d92a", "Skin":"bf8059"},
	"SafetyOfficer": {"Helmet":"fefefe", "Shirt":"246289", "Vest":"ff6818", "Skin":"87482f"},
	"Surveyor": {"Helmet":"f68118", "Shirt":"42665b", "Vest":"d2ed39", "Skin":"ad623e"},
}


func apply_uniform(seed_value := 0) -> void:
	var role_name := str(name)
	if not CharacterVariation.ROLE_PRESETS.has(role_name):
		return
	profile = CharacterVariation.generate(role_name, seed_value, role_name)
	CharacterAppearance.apply_profile($Model, profile)
