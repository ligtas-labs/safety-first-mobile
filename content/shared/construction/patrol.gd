extends "res://content/shared/construction/worker.gd"

@export var distance := 6.5
@export var patrol_path: NodePath

var forward := true
var turning := false
var _turn_tween: Tween
var _patrol_points: Array[Vector3] = []
var _patrol_idx := 1


func _resume_work() -> void:
	state = "patrol"
	forward = true
	_patrol_points = _read_path(patrol_path)
	_patrol_idx = 1
	_play_loop("Walk")


func _interrupt_work() -> void:
	super()
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_turn_tween = null
	turning = false


func _physics_process(delta: float) -> void:
	if state != "patrol":
		super(delta)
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
	_play_loop("Survey")
	_turn_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_turn_tween.tween_property($Walker, "rotation:y", PI, 0.65).as_relative()
	await _turn_tween.finished
	if state == "patrol":
		_play_loop("Walk")
	turning = false
