extends SceneTree

const Screen = preload("res://ui/shared/hirac/assessment_result.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var screen := Screen.instantiate()
	root.add_child(screen)
	var provisional := {
		"passes": true, "overall_rating": 3.0, "area_ratings": {"risk_assessment": 3},
		"area_percentages": {"risk_assessment": 100.0 * 5 / 6},
		"items": [
			{"id": "first", "stage": "initial", "area": "risk_assessment", "hazard": "cable", "label": "Likelihood", "earned": 2, "possible": 3, "answer_label": "3 out of 5"},
			{"id": "groups", "stage": "initial", "area": "risk_assessment", "hazard": "cable", "label": "Exposed groups", "earned": 1, "possible": 1},
			{"stage": "initial", "label": "Discovery", "earned": 0, "possible": 1, "feedback": "Missed hazard."},
		],
	}
	screen.open(provisional, {}, {"cable": "Walkway"})
	var hazard = screen.get_node("%Items").get_child(0)
	if not _check(hazard.has_node("Details") and not hazard.get_node("Details").visible):
		return
	if not _check(hazard.get_node("Summary/Content/Metrics/Score").text.contains("83.3%")):
		return
	hazard.get_node("Summary").button_pressed = true
	if not _check(hazard.get_node("Details") is PanelContainer and hazard.get_node("Details").visible and hazard.get_node("Details/Evaluations").get_child_count() == 2):
		return
	var evaluation = hazard.get_node("Details/Evaluations").get_child(0)
	if not _check(evaluation.get_node("Content/Answer").text == "Your answer · 3 out of 5"):
		return
	if not _check(evaluation.get_node("Content/Answer").get_theme_font("font") != evaluation.get_node("Content/Heading").get_theme_font("font")):
		return
	var area = screen.get_node("%Areas").get_child(0)
	if not _check(area is Button and area.get_node("Content/Score").text.contains("83.3%")):
		return
	area.button_pressed = true
	var details = screen.get_node("%Areas").get_child(1)
	if not _check(details.visible and details.text.contains("1.67 points / 2 items") and details.text.contains("66.7%")):
		return
	if not _check(screen.get_node("%Status").text.begins_with("Provisional") and not screen.get_node("%Changes").visible):
		return
	screen.open(provisional, provisional.duplicate(true), {"cable": "Walkway"})
	if not _check(screen.get_node("%Status").text == "Confirmed · Synced"):
		return
	var changed := provisional.duplicate(true)
	changed.items[0].earned = 1
	changed.passes = false
	changed.overall_rating = 2.0
	screen.open(provisional, changed, {"cable": "Walkway"})
	if not _check(screen.get_node("%Changes").button_pressed and screen.get_node("%Outcome").text.begins_with("Retry")):
		return
	var changes := screen.get_node("%Items").get_child_count()
	if not _check(changes == 2):
		return
	for dimensions in [Vector2i(844, 390), Vector2i(568, 320)]:
		root.size = dimensions
		root.content_scale_size = dimensions
		screen.open(provisional, {}, {"cable": "Walkway"})
		await process_frame
		await process_frame
		var paper: Control = screen.get_node("Paper")
		if not _check(paper.get_global_rect().end.x <= dimensions.x and paper.get_global_rect().end.y <= dimensions.y):
			return
		var row: Control = screen.get_node("%Items").get_child(0)
		var title: Label = row.get_node("Summary/Content/Labels/Title")
		var score: Label = row.get_node("Summary/Content/Metrics/Score")
		var title_rect := title.get_global_rect()
		var score_rect := score.get_global_rect()
		var arrow: TextureRect = row.get_node("Summary/Content/ArrowSlot/IconFrame/Arrow")
		var arrow_size := arrow.size
		if not _check(is_equal_approx(arrow.rotation, -PI / 2)):
			return
		row.get_node("Summary").button_pressed = true
		await process_frame
		await process_frame
		if not _check(title.get_global_rect().is_equal_approx(title_rect) and score.get_global_rect().is_equal_approx(score_rect) and arrow.size.is_equal_approx(arrow_size) and is_zero_approx(arrow.rotation)):
			return
		row.get_node("Summary").button_pressed = false
		await process_frame
		await process_frame
		if not _check(title.get_global_rect().is_equal_approx(title_rect) and score.get_global_rect().is_equal_approx(score_rect) and arrow.size.is_equal_approx(arrow_size) and is_equal_approx(arrow.rotation, -PI / 2)):
			return
	screen.queue_free()
	print("Landscape assessment states passed")
	quit()

func _check(condition: bool) -> bool:
	if not condition:
		push_error("Unexpected landscape assessment state")
		quit(1)
	return condition
