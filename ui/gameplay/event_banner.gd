extends Control
## Non-blocking themed event alert banner (Fire flames / Earthquake brown border & rocks).
## Keeps mouse_filter = IGNORE so the player retains full movement & look control!

@onready var title_label: Label = $Card/Title
@onready var body_label: Label = $Card/Body
@onready var card: Control = $Card

var theme_kind := ""  # "fire" or "earthquake"
var _anim_time := 0.0
var _auto_hide_timer := 0.0


func show_event(kind: String, title: String, message: String, duration: float = 0.0) -> void:
	theme_kind = kind
	title_label.text = title
	body_label.text = message
	_auto_hide_timer = duration
	_anim_time = 0.0
	if kind == "fire":
		title_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34, 1.0))
	else:
		title_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.64, 1.0))
	visible = true
	queue_redraw()


func dismiss() -> void:
	visible = false
	theme_kind = ""
	_auto_hide_timer = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	if _auto_hide_timer > 0.0:
		_auto_hide_timer -= delta
		if _auto_hide_timer <= 0.0:
			dismiss()
			return
	if theme_kind == "fire":
		queue_redraw()


func _draw() -> void:
	if not visible or card == null:
		return
	var r: Rect2 = card.get_rect()
	if theme_kind == "earthquake":
		# Earthy brown background & stone border with jagged earthquake rocks along edges!
		draw_rect(r, Color(0.19, 0.13, 0.08, 0.93))
		draw_rect(r, Color(0.62, 0.42, 0.22, 0.98), false, 3.0)
		# Jagged rock clusters hugging left, right, and bottom edges
		var rocks := [
			PackedVector2Array([Vector2(r.position.x - 10, r.end.y + 4), Vector2(r.position.x + 8, r.end.y - 12), Vector2(r.position.x + 24, r.end.y - 4), Vector2(r.position.x + 28, r.end.y + 6)]),
			PackedVector2Array([Vector2(r.position.x + 18, r.end.y + 5), Vector2(r.position.x + 34, r.end.y - 6), Vector2(r.position.x + 48, r.end.y + 5)]),
			PackedVector2Array([Vector2(r.end.x - 32, r.end.y + 5), Vector2(r.end.x - 14, r.end.y - 13), Vector2(r.end.x + 10, r.end.y + 4)]),
			PackedVector2Array([Vector2(r.position.x - 8, r.position.y + 18), Vector2(r.position.x + 6, r.position.y + 4), Vector2(r.position.x + 8, r.position.y + 24)]),
			PackedVector2Array([Vector2(r.end.x + 8, r.position.y + 20), Vector2(r.end.x - 6, r.position.y + 5), Vector2(r.end.x - 7, r.position.y + 26)]),
		]
		for poly in rocks:
			draw_colored_polygon(poly, Color(0.46, 0.34, 0.22, 1.0))
			draw_polyline(poly, Color(0.74, 0.56, 0.36, 0.9), 1.5)
		# Subtle seismic crack lines along top border
		var mid := r.get_center().x
		draw_polyline(PackedVector2Array([
			Vector2(mid - 42, r.position.y),
			Vector2(mid - 32, r.position.y + 8),
			Vector2(mid - 24, r.position.y + 3),
			Vector2(mid - 16, r.position.y + 10),
		]), Color(0.84, 0.66, 0.42, 0.72), 1.6)
	elif theme_kind == "fire":
		# Deep crimson-charcoal card with animated flickering flame border tongues!
		draw_rect(r, Color(0.22, 0.05, 0.04, 0.93))
		draw_rect(r, Color(0.98, 0.44, 0.08, 0.98), false, 3.0)
		var count := 9
		for i in count:
			var fx := lerpf(r.position.x + 16.0, r.end.x - 16.0, float(i) / float(count - 1))
			var flicker := 6.0 + 5.0 * sin(_anim_time * 11.0 + float(i) * 1.3)
			var sway := 3.0 * cos(_anim_time * 9.0 + float(i) * 1.7)
			var tip := Vector2(fx + sway, r.position.y - flicker)
			var flame := PackedVector2Array([
				Vector2(fx - 9.0, r.position.y + 2.0),
				tip,
				Vector2(fx + 9.0, r.position.y + 2.0),
			])
			draw_colored_polygon(flame, Color(0.98, 0.38, 0.06, 0.92))
			var inner := PackedVector2Array([
				Vector2(fx - 4.5, r.position.y + 2.0),
				Vector2(fx + sway * 0.6, r.position.y - flicker * 0.55),
				Vector2(fx + 4.5, r.position.y + 2.0),
			])
			draw_colored_polygon(inner, Color(1.0, 0.84, 0.22, 0.95))
