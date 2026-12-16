extends Node
## Fixed pool for overlapping world sounds. Interface cues can play during pause.

@onready var settings := get_node("/root/SettingsManager")
var cursor := 0


func _ready() -> void:
	settings.settings_changed.connect(_mix)
	_mix()
	if DisplayServer.get_name() != "headless":
		get_tree().node_added.connect(_bind_button)


func _mix() -> void:
	for bus in settings.volumes:
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			continue
		var gain := float(settings.volumes[bus]) / 100.0
		AudioServer.set_bus_mute(index, gain <= 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(gain, 0.001)))


func _bind_button(node: Node) -> void:
	if node is BaseButton and not node.button_down.is_connected($click.play):
		node.button_down.connect($click.play)


func cue(key: String) -> void:
	if DisplayServer.get_name() != "headless":
		get_node(key).play()


func at(key: String, point: Vector3) -> void:
	var source: AudioStreamPlayer3D = $Spatial.get_child(1 + cursor)
	cursor = (cursor + 1) % ($Spatial.get_child_count() - 1)
	_place(source, get_node(key), point)
	source.pitch_scale = randf_range(0.92, 1.08)


func _place(source: AudioStreamPlayer3D, clip: AudioStreamPlayer, point: Vector3) -> void:
	source.stream = clip.stream
	source.bus = clip.bus
	source.volume_db = clip.volume_db
	source.global_position = point
	if DisplayServer.get_name() != "headless":
		source.play()


func start_fire(point: Vector3) -> void:
	_place($Spatial/SourceBlaze, $fire, point)


func stop_fire() -> void:
	$Spatial/SourceBlaze.stop()
	$spray.stop()


func weather(wet: bool) -> void:
	$site.stop()
	$rain.stop()
	cue("rain" if wet else "site")


func leave_site() -> void:
	for source in $Spatial.get_children():
		source.stop()
	for clip in [$site, $rain, $spray, $quake, $alarm]:
		clip.stop()
