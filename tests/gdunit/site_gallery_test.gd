extends GdUnitTestSuite


func test_gallery_browses_and_wraps_without_changing_the_module_preview() -> void:
	var details = auto_free(load("res://ui/modules/height_details.tscn").instantiate())
	add_child(details)
	var gallery = details.get_node("Body/OverviewPanel/Hero/Frame")
	var image = gallery.get_node("Image")
	var initial = image.texture
	assert_str(initial.resource_path).ends_with("/overview.jpg")
	assert_bool(gallery.has_node("Controls/Previous")).is_true()
	if not gallery.has_node("Controls/Previous"): return
	var previous = gallery.get_node("Controls/Previous")
	var next = gallery.get_node("Controls/Next")
	var seen := {}
	for i in gallery.photos.size():
		assert_bool(seen.has(image.texture.resource_path)).is_false()
		seen[image.texture.resource_path] = true
		next.pressed.emit()
	assert_int(seen.size()).is_greater(2)
	assert_bool(image.texture == initial).is_true()
	previous.pressed.emit()
	assert_bool(image.texture == gallery.photos.back()).is_true()
	next.pressed.emit()
	assert_bool(image.texture == initial).is_true()

	for motion in [Vector2(0, 120), Vector2(-200, 1), Vector2(200, 0)]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = Vector2(240, 80)
		image.gui_input.emit(touch)
		touch.pressed = false
		touch.position += motion
		image.gui_input.emit(touch)
		assert_bool(image.texture == gallery.photos[1 if motion.x < 0 else 0]).is_true()
