extends Control
## Informational only. All children pass input through to the HUD.
## Keeps mouse_filter = IGNORE so the player retains full movement & look control!

@onready var title_label: Label = $Card/Title
@onready var body_label: Label = $Card/Body
@onready var card: Control = $Card

const ACCENTS := {
	"fire": Color("#ff9257"),
	"earthquake": Color("#ffcf48"),
	"rain": Color("#72d8ff"),
	"change": Color("#b4ed99"),
}

var theme_kind := ""
var _auto_hide_timer := 0.0


func show_event(kind: String, title: String, message: String, duration: float = 0.0) -> void:
	theme_kind = kind
	title_label.text = title
	body_label.text = message
	_auto_hide_timer = duration
	var symbol := kind if kind in ACCENTS else "change"
	var accent: Color = ACCENTS[symbol]
	for icon in $Card/Icons.get_children():
		icon.visible = icon.name == symbol
	$Card/Icons.modulate = accent
	$Card/Stripe.color = accent
	title_label.add_theme_color_override("font_color", accent)
	visible = true


func dismiss() -> void:
	visible = false
	theme_kind = ""
	_auto_hide_timer = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	if _auto_hide_timer > 0.0:
		_auto_hide_timer -= delta
		if _auto_hide_timer <= 0.0:
			dismiss()
