extends SceneTree

const Rubric = preload("res://systems/assessment/hirac_rubric.gd")

func _initialize() -> void:
	var fixture = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/hirac_rubric.json"))
	for example in fixture.cases:
		var results := Rubric.evaluate(fixture.rubric, example.worksheets)
		if results.size() != example.expected.size():
			push_error("Incorrect rubric result count for %s" % example.name)
			quit(1)
			return
		for index in results.size():
			if results[index].earned != example.expected[index]:
				push_error("Incorrect rubric result for %s at item %d" % [example.name, index])
				quit(1)
				return
	print("HIRAC worksheet rubric fixtures passed")
	quit()
