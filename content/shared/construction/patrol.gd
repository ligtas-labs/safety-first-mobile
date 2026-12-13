extends Node3D

## Local X runs along the clear lane. Keep a full gait cycle at each endpoint.
@export var distance := 6.5

func _ready() -> void:
	var animator := $Walker.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var walk := animator.get_animation("Walk")
	walk.loop_mode = Animation.LOOP_LINEAR
	var duration := roundf(distance / 1.3) * walk.length
	var route := create_tween().set_loops()
	for destination in [distance, 0.0]:
		route.tween_callback(animator.play.bind("Walk"))
		route.tween_property($Walker, "position:x", destination, duration)
		route.tween_callback(animator.stop)
		route.tween_property($Walker, "rotation:y", PI, 0.7).as_relative().set_trans(Tween.TRANS_SINE)
