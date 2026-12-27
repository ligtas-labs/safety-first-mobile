extends RefCounted
## Builds the saved assessment from submitted worksheets and their pinned rubric.

const Rubric := preload("res://systems/assessment/hirac_rubric.gd")
const AreaScoring := preload("res://systems/assessment/hirac_area_scoring.gd")

static func grade(criteria: Array, worksheets: Dictionary) -> Dictionary:
	var scores := Rubric.evaluate(criteria, worksheets)
	if scores.is_empty():
		return {}
	var assessment := AreaScoring.calculate(scores.filter(func(item: Dictionary) -> bool: return item.earned != null))
	if assessment.is_empty():
		return {}
	var items: Array[Dictionary] = []
	for index in scores.size():
		var criterion: Dictionary = criteria[index]
		var item: Dictionary = scores[index]
		var stage: String = criterion.stage
		var hazard: String = criterion.get("hazard", "")
		var worksheet: Dictionary = worksheets[stage]
		var details := {
			"stage": stage, "area": item.area, "label": criterion.label,
			"earned": item.earned, "possible": item.possible,
		}
		if not hazard.is_empty() and hazard not in worksheet.identified:
			details["feedback"] = "Missed hazard."
		else:
			details["id"] = item.id
			details["hazard"] = hazard
			if criterion.has("field"):
				details["field"] = criterion.field
			details["feedback"] = _feedback(criterion, worksheet)
		items.append(details)
	assessment["items"] = items
	assessment["status"] = "provisional"
	return assessment


static func _feedback(criterion: Dictionary, worksheet: Dictionary) -> String:
	match criterion.type:
		"priority":
			return criterion.feedback if worksheet.identified.size() > 1 else "Priority comparison does not apply."
		"discovery":
			return "You recorded this hazard."
		"choice":
			var answer: Variant = worksheet.drafts[criterion.hazard].get(criterion.field)
			return criterion.feedback.get(str(answer), "")
		"set":
			var selection: Array = worksheet.drafts[criterion.hazard].get(criterion.field, [])
			var expected: Array = criterion.sets[0]
			var notes := PackedStringArray()
			for group: String in criterion.group_feedback:
				if group in selection or group in expected:
					notes.append(criterion.group_feedback[group][0 if group in selection else 1])
			return " ".join(notes)
	return ""
