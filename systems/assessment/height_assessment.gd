extends RefCounted
## Synthetic development package. Never apply these keys to authored practice_v4.
const Scoring = preload("res://systems/assessment/hirac_area_scoring.gd")
const HAZARDS := ["activity", "edge_bay", "equipment", "platform", "scaffold", "traffic"]

static func _check(items: Array, stage: String, area: String, label: String, correct: bool, hazard := "", essential := false) -> void:
	var item := {
		"stage": stage, "area": area, "label": label, "essential": essential,
		"earned": int(correct), "possible": 1,
		"feedback": "Requirement met." if correct else "Review %s during %s." % [label, stage]
	}
	if not hazard.is_empty(): item.hazard = hazard
	items.append(item)

static func grade(upload: Dictionary) -> Dictionary:
	if upload.get("rubricVersionId") != "provisional_wah_1" or upload.get("caseVersionId") != "synthetic_wah_case_1":
		return {}
	var items := []
	for stage in ["initial", "reassessment"]:
		var sheet: Dictionary = upload.worksheets[stage]
		if sheet.identified.is_empty() != sheet.get("confirmedNone", false): return {}
		for hazard in HAZARDS:
			var draft: Dictionary = sheet.drafts.get(hazard, {})
			var found: bool = sheet.identified.has(hazard)
			if found == draft.is_empty(): return {}
			var risk: bool = draft.get("likelihood_id") == 2 and draft.get("severity_id") == 3
			var people: bool = draft.get("exposed_group_ids", []) == ["choice_0"]
			var controls: bool = draft.get("control_option_id") == "choice_0" and draft.get("control_reason_id") == "choice_0" and draft.get("existing_control_option_id") == "choice_0"
			var identified: bool = draft.get("hazard_option_id") == "choice_0"
			var harm: bool = draft.get("possible_harm_option_id") == "choice_0"
			if stage == "initial":
				_check(items, stage, "hazard_identification", "Identify " + hazard, identified, hazard, hazard == "edge_bay")
				_check(items, stage, "hazard_identification", "People exposed", people, hazard)
				_check(items, stage, "risk_assessment", "Risk rating", risk, hazard)
				_check(items, stage, "protective_measures", "Controls and rationale", controls, hazard)
				_check(items, stage, "protective_measures", "Possible harm", harm, hazard)
			else:
				_check(items, stage, "reassessment", "Revised risk and controls", risk and controls and people and identified and harm, hazard)
		if stage == "initial":
			_check(items, stage, "risk_assessment", "Risk priority", sheet.order == HAZARDS.filter(func(id): return id in sheet.identified))
	var choices: Dictionary = upload.decisions
	_check(items, "initial", "documentation", "Inspection decision", choices.initial == "proceed")
	_check(items, "reassessment", "documentation", "Inspection decision", choices.reassessment == "defer")
	for field in ["responsibility", "procedure", "training"]:
		_check(items, "initial", "safety_planning", field, choices.planning[field] == ("role_1" if field == "responsibility" else field + "_1"))
	for field in ["equipment", "route", "assembly", "headcount"]:
		_check(items, "initial", "emergency_preparedness", field, choices.emergency[field] == ("method_1" if field == "headcount" else field + "_1"))
	_check(items, "initial", "documentation", "inspectionResponse", choices.documentation.inspectionResponse == "response_1")
	_check(items, "initial", "safety_planning", "Resources", choices.planning.resources == ["resource_1"])
	_check(items, "initial", "documentation", "Inspection records", choices.documentation.records.size() == 3)
	var result := Scoring.calculate(items)
	result.items = items
	result.unmet_conditions.essential = items.any(func(item): return item.essential and item.earned == 0)
	return result
