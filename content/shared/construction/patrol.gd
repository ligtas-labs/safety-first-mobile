extends CharacterBody3D

## The model and capsule travel together between the two ends of a clear lane,
## or evacuate briskly toward the assembly point during urgent site events.
@export var distance := 6.5
@onready var animator := $Walker.find_child("AnimationPlayer", true, false) as AnimationPlayer
@onready var origin := global_position
var forward := true
var turning := false
var evacuating := false
var evacuate_target := Vector3.ZERO


func _ready() -> void:
	animator.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
	animator.play("Walk")


func start_evacuation(target: Vector3) -> void:
	evacuating = true
	turning = false
	evacuate_target = Vector3(target.x, global_position.y, target.z)
	animator.speed_scale = 1.45
	if not animator.is_playing():
		animator.play("Walk")


func stop_evacuation() -> void:
	evacuating = false
	animator.speed_scale = 1.0
	global_position = origin
	$Walker.rotation.y = 0.0
	forward = true
	if not animator.is_playing():
		animator.play("Walk")


func _physics_process(delta: float) -> void:
	if evacuating:
		var to_exit := evacuate_target - global_position
		to_exit.y = 0.0
		if to_exit.length() > 1.8:
			var dir := to_exit.normalized()
			$Walker.rotation.y = atan2(dir.x, dir.z) + PI
			move_and_collide(dir * 2.1 * delta)
		else:
			if animator.is_playing():
				animator.pause()
		return
	if turning:
		return
	var destination := origin + global_basis.x * (distance if forward else 0.0)
	var remaining := destination - global_position
	if remaining.length_squared() > 0.001:
		var contact := move_and_collide(remaining.limit_length(1.3 * delta))
		if not contact:
			return
	# Turn away instead of pushing the player or sliding off the patrol line.
	forward = not forward
	turning = true
	animator.pause()
	var turn := create_tween().set_trans(Tween.TRANS_SINE)
	turn.tween_property($Walker, "rotation:y", PI, 0.65).as_relative()
	await turn.finished
	if not evacuating:
		animator.play()
	turning = false
