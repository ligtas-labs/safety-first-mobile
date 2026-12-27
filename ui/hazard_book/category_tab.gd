extends Button

func right_overhang() -> float:
	return (get_theme_stylebox("normal") as StyleBoxFlat).expand_margin_right

# Only the expanded labels expose the end normally tucked under the page.
func _has_point(point: Vector2) -> bool:
	var bounds := Rect2(Vector2.ZERO, size)
	if not text.is_empty():
		bounds.size.x += right_overhang()
	if button_pressed:
		var selected := get_theme_stylebox("pressed") as StyleBoxFlat
		bounds = bounds.grow_side(SIDE_LEFT, selected.expand_margin_left)
	return bounds.has_point(point)
