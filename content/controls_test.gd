extends Node3D

func _enter_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(
			DisplayServer.SCREEN_SENSOR_LANDSCAPE
		)

func _exit_tree() -> void:
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(
			DisplayServer.SCREEN_SENSOR
		)
