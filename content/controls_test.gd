extends Node3D

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		$HUD/MobileControls.handle_book_back()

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
