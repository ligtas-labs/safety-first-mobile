extends SceneTree

const Screen = preload("res://ui/shared/hirac/assessment_result.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var screen := Screen.instantiate()
	root.add_child(screen)
	var provisional := {
		"passes": true, "overall_rating": 3.0, "area_ratings": {"risk_assessment": 3},
		"area_percentages": {"risk_assessment": 83.0},
		"items": [
			{"id": "first", "stage": "initial", "hazard": "cable", "label": "Likelihood", "earned": 3, "possible": 3},
			{"stage": "initial", "label": "Discovery", "earned": 0, "possible": 1, "feedback": "Missed hazard."},
		],
	}
	screen.open(provisional, {}, {"cable": "Walkway"})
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
	screen.queue_free()
	print("Landscape assessment states passed")
	quit()

func _check(condition: bool) -> bool:
	if not condition:
		push_error("Unexpected landscape assessment state")
		quit(1)
	return condition
