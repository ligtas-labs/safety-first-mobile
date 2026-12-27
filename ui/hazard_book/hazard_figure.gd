extends AspectRatioContainer

@onready var clip: VideoStreamPlayer = $Clip
@onready var badge: Label = $Play/Badge
var _path := ""

func _ready() -> void:
	$Play.pressed.connect(_toggle)
	clip.finished.connect(stop_clip)
	visibility_changed.connect(_visibility_changed)

func bind_entry(entry: Dictionary) -> void:
	stop_clip()
	$Image.texture = entry.image
	_path = "res://content/hazard_book/clips/%s.ogv" % entry.id
	$Play.visible = ResourceLoader.exists(_path)

func _toggle() -> void:
	if clip.is_playing():
		stop_clip()
		return
	clip.stream = load(_path) as VideoStream
	if clip.stream:
		clip.play()
	if not clip.is_playing():
		stop_clip()
		badge.text = "Video unavailable"
		return
	clip.show()
	badge.text = "■  Stop"
	$Play.tooltip_text = "Stop simulation"

func _visibility_changed() -> void:
	if not is_visible_in_tree():
		stop_clip()

func stop_clip() -> void:
	clip.stop()
	clip.hide()
	clip.stream = null
	badge.text = "▶  Simulation · 3s"
	$Play.tooltip_text = "Play construction site simulation"
