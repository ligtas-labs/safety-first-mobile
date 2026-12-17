extends SceneTree

const Case = preload("res://content/cases/hot_work/hot_work_case.gd")
const Rubric = preload("res://content/cases/hot_work/hot_work_rubric_v1.gd")
const Evaluator = preload("res://systems/assessment/hirac_rubric.gd")

func _initialize() -> void:
	var criteria: Array = Rubric.criteria()
	var answers := {}
	for stage: String in ["initial", "reassessment"]:
		var data: Dictionary = Case.DATA if stage == "initial" else Case.reassessment_data()
		var snapshot := {"identified": [], "drafts": {}, "order": []}
		for hazard: Dictionary in data.hazards:
			var id: String = String(hazard.hazard_id)
			snapshot.identified.append(id)
			snapshot.order.append(id)
			var draft := {}
			for criterion: Dictionary in criteria:
				if criterion.stage != stage or criterion.get("hazard") != id:
					continue
				if criterion.type == "choice":
					if not _check(_all_choices_reviewed(hazard, data, criterion), "choice coverage " + criterion.id):
						return
					var best: String = criterion.scores.keys().filter(func(key): return criterion.scores[key] == 3)[0]
					draft[criterion.field] = int(best) if criterion.field in ["likelihood_id", "severity_id"] else best
				elif criterion.type == "set":
					if not _check(criterion.group_feedback.size() == hazard.exposed_group_options.size(), "exposure feedback " + criterion.id):
						return
					draft[criterion.field] = criterion.sets[0].duplicate()
			snapshot.drafts[id] = draft
		answers[stage] = snapshot

	var scored := Evaluator.evaluate(criteria, answers)
	if not _check(scored.size() == 28 and scored.all(func(item): return item.earned == item.possible), "full scores in both stages"):
		return
	answers.reassessment = {"identified": [], "drafts": {}, "order": []}
	scored = Evaluator.evaluate(criteria, answers)
	if not _check(scored.slice(19).all(func(item): return item.earned == 0), "empty reassessment earns zero"):
		return
	print("Versioned hot-work rubric covers every worksheet choice")
	quit()

func _all_choices_reviewed(hazard: Dictionary, data: Dictionary, criterion: Dictionary) -> bool:
	var ids: Array
	match criterion.field:
		"likelihood_id", "severity_id":
			ids = data.rating_options
		"control_reason_id":
			ids = []
			for control: Dictionary in hazard.control_options:
				if control.reasons.size() != 3 or not _best_reason_for_control(control, criterion):
					return false
				ids.append_array(control.reasons.map(func(reason): return reason.id))
		_:
			var options: Array = hazard[criterion.field.trim_suffix("_option_id") + "_options"]
			if options.size() != 3:
				return false
			ids = options.map(func(option): return option.id)
	return ids.all(func(id): return criterion.scores.has(str(id)) and not str(criterion.feedback.get(str(id), "")).is_empty())

func _best_reason_for_control(control: Dictionary, criterion: Dictionary) -> bool:
	return control.reasons.any(func(reason): return criterion.scores.get(str(reason.id)) == 3)

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
