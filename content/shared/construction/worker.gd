extends StaticBody3D

func _ready() -> void:
	var player := $Model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player and player.has_animation("Survey"):
		player.get_animation("Survey").loop_mode = Animation.LOOP_LINEAR
		player.play("Survey")
		if has_meta("variant"): player.seek(1.3, true)
