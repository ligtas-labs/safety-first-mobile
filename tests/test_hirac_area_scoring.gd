extends SceneTree

const Scoring = preload("res://systems/assessment/hirac_area_scoring.gd")

func _initialize() -> void:
	var fixture = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/hirac_scoring.json"))
	if fixture == null or fixture.cases.is_empty():
		push_error("Missing HIRAC scoring fixture")
		quit(1)
		return
	for example in fixture.cases:
		var result := Scoring.calculate(example.items)
		var expected_ratings := {}
		for area: String in example.areaRatings:
			expected_ratings[area] = int(example.areaRatings[area])
		if (
			result.get("area_ratings") != expected_ratings
			or not is_equal_approx(result.overall_rating, float(example.overallRating))
			or result.passes != example.passes
		):
			push_error("HIRAC scoring mismatch in %s: %s" % [example.name, result])
			quit(1)
			return
	if not Scoring.calculate([]).is_empty():
		push_error("An empty rubric must not produce a result")
		quit(1)
		return
	for example in [["3333333", false, true], ["2333333", false, false], ["1444444", false, false], ["3334444", true, false], ["3334444", false, true]]:
		var items := []
		var correct := [0, 0, 3, 4, 5]
		for area in 7:
			for i in 5:
				items.append({"area": str(area), "earned": int(i < correct[int(example[0][area])]),
					"possible": 1, "essential": example[1] and area == 0 and i == 4})
		if Scoring.calculate(items).passes != example[2]:
			push_error("Stage gate mismatch: %s" % [example])
			quit(1)
			return
	print("HIRAC area scoring fixtures passed")
	quit()
