extends Control
## Draws crisp reference-style diagram callout lines from the left/right PPE icon cards
## straight to the corresponding body part on the centered rotatable 3D visitor avatar.

const TARGET_Y_NORM := {
	"Helmet": 0.11,
	"Glasses": 0.18,
	"Mask": 0.24,
	"Earplugs": 0.19,
	"Vest": 0.40,
	"Harness": 0.50,
	"Gloves": 0.58,
	"Boots": 0.87,
}

const TARGET_X_OFFSET := {
	"Helmet": 26.0,
	"Glasses": 22.0,
	"Mask": 20.0,
	"Earplugs": 24.0,
	"Vest": 42.0,
	"Harness": 38.0,
	"Gloves": 56.0,
	"Boots": 32.0,
}


var show_lines := true


func _ready() -> void:
	resized.connect(queue_redraw)
	for child in get_children():
		if child is Button:
			child.toggled.connect(func(_on: bool): queue_redraw())


func _draw() -> void:
	if not show_lines:
		return
	var mid_x := size.x * 0.5
	for child in get_children():
		if not (child is Button) or not child.visible:
			continue
		var r: Rect2 = child.get_rect()
		var is_left := r.get_center().x < mid_x
		var start := Vector2(r.end.x + 2.0, r.get_center().y) if is_left else Vector2(r.position.x - 2.0, r.get_center().y)
		var norm_y: float = float(TARGET_Y_NORM.get(child.name, 0.5))
		var x_off: float = float(TARGET_X_OFFSET.get(child.name, 36.0))
		var target_x := mid_x - x_off if is_left else mid_x + x_off
		var end := Vector2(target_x, size.y * norm_y)
		var elbow := Vector2(lerpf(start.x, end.x, 0.42), start.y)
		var col := Color(0.20, 0.86, 0.54, 0.96) if child.button_pressed else Color(0.95, 0.52, 0.14, 0.78)
		var w := 2.4 if child.button_pressed else 1.8
		draw_line(start, elbow, col, w, true)
		draw_line(elbow, end, col, w, true)
		draw_circle(end, 4.0 if child.button_pressed else 3.0, col)
		draw_circle(end, 1.8, Color(1, 1, 1, 0.95))
