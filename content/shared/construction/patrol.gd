extends CharacterBody3D

## The model and capsule travel together between the two ends of a clear lane.
@export var distance := 6.5
@onready var animator := $Walker.find_child("AnimationPlayer", true, false) as AnimationPlayer
@onready var origin := global_position
var forward := true
var turning := false

func _ready() -> void:
	animator.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
	animator.play("Walk")


func _physics_process(delta: float) -> void:
	if turning: return
	var destination := origin + global_basis.x * (distance if forward else 0.0)
	var remaining := destination - global_position
	if remaining.length_squared() > 0.001:
		var contact := move_and_collide(remaining.limit_length(1.3 * delta))
		if not contact: return
	# Turn away instead of pushing the player or sliding off the patrol line.
	forward = not forward
	turning = true
	animator.pause()
	var turn := create_tween().set_trans(Tween.TRANS_SINE)
	turn.tween_property($Walker,"rotation:y",PI,0.65).as_relative()
	await turn.finished
	animator.play()
	turning = false
