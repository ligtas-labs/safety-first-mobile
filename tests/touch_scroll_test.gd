extends SceneTree

const TouchScrollScript := preload("res://ui/shared/touch_scroll.gd")
const WorkspaceScene := preload("res://ui/account/student_workspace.tscn")
const WorksheetScene := preload("res://ui/shared/hirac/hirac_worksheet.tscn")
const AssessmentScene := preload("res://ui/shared/hirac/assessment_panel.tscn")
const GeneralScene := preload("res://ui/shared/hirac/hirac_general.tscn")
const JoinSheetScene := preload("res://ui/classes/join_class_sheet.tscn")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _run() -> void:
	# 1. Verify all 6 ScrollContainers across the UI use TouchScrollScript.
	var ws := WorkspaceScene.instantiate()
	check(ws.get_node("%Scroll").get_script() == TouchScrollScript, "student_workspace Scroll uses touch_scroll")
	ws.free()

	var sheet := WorksheetScene.instantiate()
	check(sheet.get_node("%Scroll").get_script() == TouchScrollScript, "hirac_worksheet Scroll uses touch_scroll")
	check(sheet.get_node("%HazardDock").get_script() == TouchScrollScript, "hirac_worksheet HazardDock uses touch_scroll")
	sheet.free()

	var assess := AssessmentScene.instantiate()
	check(assess.get_node("Card/Body/Scroll").get_script() == TouchScrollScript, "assessment_panel Scroll uses touch_scroll")
	assess.free()

	var gen := GeneralScene.instantiate()
	check(gen.get_node("Content/ListScroll").get_script() == TouchScrollScript, "hirac_general ListScroll uses touch_scroll")
	gen.free()

	var join := JoinSheetScene.instantiate()
	check(join.get_node("Layout/Sheet/Stack/Scroll").get_script() == TouchScrollScript, "join_class_sheet Scroll uses touch_scroll")
	join.free()

	# 2. Functional touch drag over child buttons + momentum + slider guard.
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 400)
	root.add_child(vp)

	var sc := ScrollContainer.new()
	sc.set_script(TouchScrollScript)
	sc.position = Vector2.ZERO
	sc.size = Vector2(360, 400)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vp.add_child(sc)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)

	var clicked := false
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(320, 40)
	list.add_child(slider)

	for i in 20:
		var btn := Button.new()
		btn.text = "Row %d" % i
		btn.custom_minimum_size = Vector2(320, 64)
		btn.pressed.connect(func(): clicked = true)
		list.add_child(btn)

	await process_frame
	await process_frame

	# Touch down on a button, drag upward 100px -> list scrolls down, no button click!
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.pressed = true
	touch_down.position = Vector2(180, 260)
	sc._input(touch_down)

	var drag1 := InputEventScreenDrag.new()
	drag1.index = 0
	drag1.position = Vector2(180, 230)
	sc._input(drag1)

	var drag2 := InputEventScreenDrag.new()
	drag2.index = 0
	drag2.position = Vector2(180, 140)
	sc._input(drag2)

	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 0
	touch_up.pressed = false
	touch_up.position = Vector2(180, 140)
	sc._input(touch_up)

	var scrolled_after_drag: int = sc.scroll_vertical
	check(scrolled_after_drag > 50, "Touch drag over buttons scrolls list (got %d)" % scrolled_after_drag)
	check(not clicked, "Touch scroll does not click child button")

	# Momentum continues gliding on subsequent frames.
	for _f in 6:
		await process_frame
	check(sc.scroll_vertical >= scrolled_after_drag, "Kinetic glide keeps/advances scroll cleanly")

	# Horizontal drag on slider does not hijack into vertical scroll.
	sc.scroll_vertical = 0
	var s_down := InputEventScreenTouch.new()
	s_down.index = 1
	s_down.pressed = true
	s_down.position = Vector2(100, 20)
	sc._input(s_down)

	var s_drag := InputEventScreenDrag.new()
	s_drag.index = 1
	s_drag.position = Vector2(160, 24)
	sc._input(s_drag)
	check(sc.scroll_vertical == 0, "Horizontal drag on slider does not hijack scroll")

	vp.free()
	print("Touch scroll failed: ", failed)
	quit(int(failed))
