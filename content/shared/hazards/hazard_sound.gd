extends AudioStreamPlayer3D
## Keep distant and hidden displays silent, including in the model gallery.

var _next_zap := 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	visibility_changed.connect(_sync_playback)
	$Check.timeout.connect(_sync_playback)
	_sync_playback()


func _sync_playback() -> void:
	var camera := get_viewport().get_camera_3d()
	var audible := is_visible_in_tree() and camera != null and global_position.distance_to(camera.global_position) < max_distance
	if playing != audible:
		playing = audible
		_next_zap = randf_range(1.0, 3.0)
	if not has_node("Zap"):
		return
	if not audible:
		$Zap.stop()
		return
	_next_zap -= $Check.wait_time
	if _next_zap <= 0.0:
		$Zap.pitch_scale = randf_range(0.95, 1.05)
		$Zap.play()
		_next_zap = randf_range(3.0, 7.0)
