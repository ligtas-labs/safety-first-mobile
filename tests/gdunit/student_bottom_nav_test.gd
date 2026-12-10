extends GdUnitTestSuite

const BottomNav := preload("res://ui/shared/navigation/student_bottom_nav.tscn")

func test_selected_destination_is_exclusive() -> void:
	var nav := BottomNav.instantiate()
	add_child(nav)
	auto_free(nav)

	nav.select_destination("Modules")
	assert_bool(nav.get_node("Tabs/Modules").button_pressed).is_true()
	nav.select_destination("Classes")
	assert_bool(nav.get_node("Tabs/Classes").button_pressed).is_true()
	assert_bool(nav.get_node("Tabs/Modules").button_pressed).is_false()

func test_tabs_emit_a_destination_and_expose_a_label() -> void:
	var nav := BottomNav.instantiate()
	add_child(nav)
	auto_free(nav)
	var requested: Array[String] = []
	nav.destination_requested.connect(func(destination: String): requested.append(destination))

	for tab: Button in nav.get_node("Tabs").get_children():
		assert_str(tab.accessibility_name).is_not_empty()
		tab.pressed.emit()

	assert_array(requested).contains_exactly(["Home", "Classes", "Modules", "Assignments", "Progress"])
