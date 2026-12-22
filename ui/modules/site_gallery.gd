extends VBoxContainer

@export var photos: Array[Texture2D]
@export var captions: PackedStringArray

@onready var image: TextureRect = $Image
@onready var caption: Label = $Controls/Caption
@onready var counter: Label = $Controls/Counter

var index := 0
var finger := -1
var start := Vector2.ZERO


func _ready() -> void:
	$Controls/Previous.pressed.connect(_step.bind(-1))
	$Controls/Next.pressed.connect(_step.bind(1))
	image.gui_input.connect(_on_photo_input)
	_step(0)


func _step(direction: int) -> void:
	index = posmod(index + direction, photos.size())
	image.texture = photos[index]
	caption.text = captions[index]
	counter.text = "%d / %d" % [index + 1, photos.size()]
	image.accessibility_name = caption.text + ", " + counter.text


func _on_photo_input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	if event.canceled:
		finger = -1
	elif event.pressed and finger == -1:
		finger = event.index
		start = event.position
	elif not event.pressed and event.index == finger:
		finger = -1
		var delta: Vector2 = event.position - start
		if absf(delta.x) > maxf(32.0, image.size.x * 0.12) and absf(delta.x) > 1.5 * absf(delta.y):
			_step(1 if delta.x < 0 else -1)
			image.accept_event()
