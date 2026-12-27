extends Control
## Informational only. All children pass input through to the HUD.

@onready var title_label: Label = $Card/Title
@onready var body_label: Label = $Card/Body
## Disable moving stripes without changing the alert text or timer.
@export var animate_stripes := true

const ACCENTS := {
	"fire": Color("#ff9257"),
	"earthquake": Color("#ffcf48"),
	"rain": Color("#72d8ff"),
	"change": Color("#b4ed99"),
}

var theme_kind := ""
var _auto_hide_timer := 0.0


func _ready() -> void:
	if not animate_stripes:
		var stripes := $Card/Stripe.material.duplicate() as ShaderMaterial
		stripes.set_shader_parameter("speed", 0.0)
		$Card/Stripe.material = stripes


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
