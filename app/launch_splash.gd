@tool
extends Control

@onready var artwork: Control = $Artwork
@onready var safe_area: Control = $Artwork/SafeArea
@onready var mark_slot: Control = $Artwork/SafeArea/MarkSlot
@onready var mark: Node2D = $Artwork/SafeArea/MarkSlot/Mark

func _ready() -> void:
	if not Engine.is_editor_hint():
		get_node("/root/AudioManager").cue("start")
	resized.connect(fit_artwork)
	mark_slot.resized.connect(fit_mark)
	fit_artwork()

func fit_artwork() -> void:
	artwork.size = size
	update_safe_area()
	fit_mark()

func update_safe_area() -> void:
	if Engine.is_editor_hint() or not OS.has_feature("android"):
		return
	var display_size := DisplayServer.screen_get_size()
	var safe_rect := DisplayServer.get_display_safe_area()
	var window_size := get_window().size
	var ratio := size / Vector2(maxi(window_size.x, 1), maxi(window_size.y, 1))
	safe_area.offset_left = maxi(safe_rect.position.x, 0) * ratio.x
	safe_area.offset_top = maxi(safe_rect.position.y, 0) * ratio.y
	safe_area.offset_right = -maxi(display_size.x - safe_rect.end.x, 0) * ratio.x
	safe_area.offset_bottom = -maxi(display_size.y - safe_rect.end.y, 0) * ratio.y

func fit_mark() -> void:
	mark.position = Vector2(mark_slot.size.x * 0.5, mark_slot.size.y * 0.60)
	var factor := minf(0.17, minf(mark_slot.size.x / 708.0, mark_slot.size.y / 1000.0))
	mark.scale = Vector2.ONE * factor
