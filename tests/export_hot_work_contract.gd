extends SceneTree
## Emits the selectable values and rubric so API grading uses the same case content.

const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")

func _initialize() -> void:
	var output := OS.get_cmdline_user_args()
	if output.size() != 1:
		push_error("Pass an output JSON path after --")
		quit(1)
		return
	var file := FileAccess.open(output[0], FileAccess.WRITE)
	if file == null:
		push_error("Could not open contract output")
		quit(1)
		return
	var changed := Case.reassessment_data()
	file.store_string(JSON.stringify({
		"moduleCode": "hot_work",
		"caseVersionId": Case.DATA.fixture_version,
		"reassessmentVersionId": changed.fixture_version,
		"rubricVersionId": Rubric.VERSION_ID,
		"initial": _stage(Case.DATA),
		"reassessment": _stage(changed),
		"criteria": Rubric.criteria(),
	}, "\t") + "\n")
	file.close()
	quit()

func _stage(data: Dictionary) -> Dictionary:
	var definitions := {}
	for hazard: Dictionary in data.hazards:
		var fields := {}
		for name: String in ["hazard", "possible_harm", "existing_control", "control"]:
			fields[name + "_option_id"] = {"options": _ids(hazard.get(name + "_options", []))}
		fields["exposed_group_ids"] = {"options": _ids(hazard.get("exposed_group_options", [])), "multiple": true}
		for name: String in ["likelihood_id", "severity_id"]:
			fields[name] = {"options": data.rating_options.map(func(value): return str(value))}
		var reasons := {}
		for control: Dictionary in hazard.control_options:
			reasons[String(control.id)] = _ids(control.reasons)
		fields["control_reason_id"] = {"options": [], "dependsOnField": "control_option_id", "optionsByValue": reasons}
		definitions[String(hazard.hazard_id)] = fields
	return definitions

func _ids(options: Array) -> Array:
	return options.map(func(option: Dictionary): return String(option.id))
