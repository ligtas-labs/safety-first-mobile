extends Control
## Draws crisp yellow callout pointer arrows from the left/right PPE buttons
## toward the centered rotatable visitor avatar.

const TARGET_Y_NORM := {
	"Helmet": 0.10,
	"Glasses": 0.19,
	"Mask": 0.25,
	"Earplugs": 0.20,
	"Vest": 0.42,
	"Harness": 0.52,
	"Gloves": 0.60,
	"Boots": 0.88,
}


func _ready() -> void:
	resized.connect(queue_redraw)
	for child in get_children():
		if child is Button:
			child.toggled.connect(func(_on: bool): queue_redraw())


func _draw() -> void:
	var mid_x := size.x * 0.5
	var avatar_half_w := 64.0
	for child in get_children():
		if not (child is Button) or not child.visible:
			continue
		var r: Rect2 = child.get_rect()
		var is_left := r.get_center().x < mid_x
		var start := Vector2(r.end.x + 2.0, r.get_center().y) if is_left else Vector2(r.position.x - 2.0, r.get_center().y)
		var norm_y: float = float(TARGET_Y_NORM.get(child.name, 0.5))
		var target_x := mid_x - avatar_half_w if is_left else mid_x + avatar_half_w
		var end := Vector2(target_x, size.y * norm_y)
		var elbow := Vector2(lerpf(start.x, end.x, 0.45), start.y)
		var col := Color(0.99, 0.72, 0.08, 0.95) if child.button_pressed else Color(0.62, 0.72, 0.84, 0.52)
		var w := 2.2 if child.button_pressed else 1.4
		draw_line(start, elbow, col, w, true)
		draw_line(elbow, end, col, w, true)
		draw_circle(end, 3.2 if child.button_pressed else 2.2, col)
