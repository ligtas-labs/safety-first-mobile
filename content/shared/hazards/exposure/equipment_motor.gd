extends AudioStreamPlayer3D


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	visibility_changed.connect(_sync_playback)
	_sync_playback()


func _sync_playback() -> void:
	playing = is_visible_in_tree()
