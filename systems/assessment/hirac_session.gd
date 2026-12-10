extends RefCounted

const RiskAssessment := preload("res://systems/assessment/risk_assessment.gd")

var _configured_hazards: Dictionary
var _drafts: Dictionary
var _identified_hazards: Array[StringName]
var _selected_hazard: StringName


## Create one session per active level attempt. The case provides eligible hazard IDs.
func _init(case_data: Dictionary) -> void:
	for hazard: Dictionary in case_data["hazards"]:
		_configured_hazards[hazard["hazard_id"]] = true


## A repeated capture selects the existing draft and preserves its answers.
func identify_hazard(hazard_id: StringName) -> Dictionary:
	if not is_configured_hazard(hazard_id):
		return {}
	if not _drafts.has(hazard_id):
		_identified_hazards.append(hazard_id)
		_drafts[hazard_id] = {
			"hazard_id": hazard_id,
			"hazard_option_id": null,
			"possible_harm_option_id": null,
			"existing_control_option_id": null,
			"exposed_group_ids": [],
			"likelihood_id": RiskAssessment.UNANSWERED,
			"severity_id": RiskAssessment.UNANSWERED,
			"control_option_id": null,
			"control_reason_id": null,
		}
	return select_hazard(hazard_id)


func is_configured_hazard(hazard_id: StringName) -> bool:
	return _configured_hazards.has(hazard_id)


func identified_hazard_ids() -> Array[StringName]:
	return _identified_hazards.duplicate()


func current_draft() -> Dictionary:
	if _selected_hazard.is_empty():
		return {}
	return _drafts[_selected_hazard].duplicate(true)


func select_hazard(hazard_id: StringName) -> Dictionary:
	if not _drafts.has(hazard_id):
		return {}
	_selected_hazard = hazard_id
	return current_draft()


func update_draft(draft: Dictionary) -> void:
	var hazard_id: StringName = draft.get("hazard_id", &"")
	if _drafts.has(hazard_id):
		_drafts[hazard_id] = draft.duplicate(true)
