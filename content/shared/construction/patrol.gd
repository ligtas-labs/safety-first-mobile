extends CharacterBody3D

## Patrol worker with editable Path3D patrol/evacuation routes, obstacle-safe evacuation (EvacRun),
## and earthquake Duck, Cover & Hold (DuckCover).
@export var distance := 6.5
@export var patrol_path: NodePath = NodePath("")
@export var evacuation_path: NodePath = NodePath("")
@onready var animator := $Walker.find_child("AnimationPlayer", true, false) as AnimationPlayer
@onready var origin := global_position
@onready var _home_walker_yaw: float = $Walker.rotation.y
var forward := true
var turning := false
var _turn_tween: Tween
var state := "patrol"  # "patrol", "duck_cover", "evacuating", "mustered"
var _waypoints: Array[Vector3] = []
var _wp_index := 0
var _patrol_points: Array[Vector3] = []
var _patrol_idx := 1
var _duck_timer := 0.0
var _evac_after_duck := false
var _muster_target := Vector3(-7.6, 0.0, 15.8)


func _ready() -> void:
	_load_patrol_points()
	_play_loop("Walk", 1.0)


func _load_patrol_points() -> void:
	_patrol_points.clear()
	if not patrol_path.is_empty():
		var pnode := get_node_or_null(patrol_path) as Path3D
		if pnode != null and pnode.curve != null and pnode.curve.point_count >= 2:
			for i in pnode.curve.point_count:
				_patrol_points.append(pnode.to_global(pnode.curve.get_point_position(i)))
			_patrol_idx = 1


func _play_loop(anim_name: String, speed: float = 1.0) -> void:
	if animator == null:
		return
	var target_anim := anim_name if animator.has_animation(anim_name) else "Walk"
	if not animator.has_animation(target_anim):
		return
	animator.get_animation(target_anim).loop_mode = Animation.LOOP_LINEAR
	animator.speed_scale = speed
	if animator.current_animation != target_anim or not animator.is_playing():
		animator.play(target_anim)


func _build_safe_exit_path(muster_slot: Vector3) -> Array[Vector3]:
	# Upper-deck patrols stay on the upper slab (never clip through guardrails/walls).
	if global_position.y > 1.5:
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
			# Route cleanly through West Exit (Exit B at X=-7.0, Z=12.4) avoiding Office and Panel0/1.
			if global_position.z < 5.5 and global_position.x < -4.2:
				path.append(Vector3(-4.2, y, 6.2))
			path.append(Vector3(-7.0, y, 9.6))
			path.append(Vector3(-7.0, y, 12.6))
		else:
			# Route cleanly through Main Gate (Exit A at X=0.0, Z=12.4) avoiding Hoarding1 & Locker.
			path.append(Vector3(0.0, y, 9.6))
			path.append(Vector3(0.0, y, 12.6))
			path.append(Vector3(0.0, y, 15.2))
	path.append(Vector3(muster_slot.x, y, muster_slot.z))
	return path


func _cancel_turn() -> void:
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_turn_tween = null
	turning = false


func start_duck_cover(then_evacuate: bool = false, hold_seconds: float = 4.2, muster_slot: Vector3 = Vector3(-7.6, 0.0, 15.8)) -> void:
	_cancel_turn()
	state = "duck_cover"
	_duck_timer = hold_seconds
	_evac_after_duck = then_evacuate and global_position.y <= 1.5
	_muster_target = muster_slot
	_play_loop("DuckCover", 1.0)


func start_evacuation(target: Vector3 = Vector3(-7.6, 0.0, 15.8)) -> void:
	_cancel_turn()
	_muster_target = target
	_waypoints = _build_safe_exit_path(target)
	_wp_index = 0
	if _waypoints.is_empty():
		# Upper-deck worker ducks safely in place rather than phasing through walls.
		state = "duck_cover"
		_evac_after_duck = false
		_play_loop("DuckCover", 1.0)
		return
	state = "evacuating"
	_play_loop("EvacRun", 1.15)


func stop_evacuation() -> void:
	_cancel_turn()
	state = "patrol"
	_waypoints.clear()
	_wp_index = 0
	_evac_after_duck = false
	global_position = origin
	$Walker.rotation.y = _home_walker_yaw
	forward = true
	_play_loop("Walk", 1.0)


func _face_world_dir(dir: Vector3, delta: float) -> void:
	# Walker.glb faces +Z in local space; compensate for parent rotation.
	var desired_world_yaw := atan2(dir.x, dir.z)
	var desired_local_yaw := desired_world_yaw - global_rotation.y
	$Walker.rotation.y = lerp_angle($Walker.rotation.y, desired_local_yaw, minf(1.0, delta * 10.0))


func _physics_process(delta: float) -> void:
	if state == "duck_cover":
		if _evac_after_duck:
			_duck_timer -= delta
			if _duck_timer <= 0.0:
				start_evacuation(_muster_target)
		return
	if state == "mustered":
		return
	if state == "evacuating":
		if _wp_index >= _waypoints.size():
			state = "mustered"
			_play_loop("Walk", 0.0)
			if animator != null:
				animator.pause()
			return
		var goal := _waypoints[_wp_index]
		var to_goal := goal - global_position
		to_goal.y = 0.0
		if to_goal.length() <= 0.45:
			_wp_index += 1
			return
		var dir := to_goal.normalized()
		_face_world_dir(dir, delta)
		# Move smoothly along verified obstacle-free exit waypoints.
		global_position += dir * minf(2.45 * delta, to_goal.length())
		return
	if turning:
		return
	var destination := origin + global_basis.x * (distance if forward else 0.0)
	if _patrol_points.size() >= 2:
		destination = _patrol_points[clampi(_patrol_idx, 0, _patrol_points.size() - 1)]
	var remaining := destination - global_position
	remaining.y = 0.0
	if remaining.length_squared() > 0.01:
		var contact := move_and_collide(remaining.limit_length(1.3 * delta))
		if not contact:
			return
	# Advance to next waypoint if multi-point Path3D, else turn around at endpoints or obstacle.
	if _patrol_points.size() >= 2 and remaining.length_squared() <= 0.01:
		var next_idx := _patrol_idx + (1 if forward else -1)
		if next_idx >= 0 and next_idx < _patrol_points.size():
			_patrol_idx = next_idx
			_face_world_dir((_patrol_points[_patrol_idx] - global_position).normalized(), 1.0)
			return
	# Turn away instead of pushing the player or sliding off the patrol line.
	forward = not forward
	if _patrol_points.size() >= 2:
		_patrol_idx = clampi(_patrol_idx + (1 if forward else -1), 0, _patrol_points.size() - 1)
	turning = true
	if animator != null:
		animator.pause()
	_turn_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_turn_tween.tween_property($Walker, "rotation:y", PI, 0.65).as_relative()
	await _turn_tween.finished
	if state == "patrol" and animator != null:
		animator.play()
	turning = false
