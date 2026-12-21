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
	print("HIRAC area scoring fixtures passed")
	quit()
