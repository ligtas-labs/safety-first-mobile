extends RefCounted

const RiskAssessment := preload("res://systems/assessment/risk_assessment.gd")

var _drafts: Dictionary
var _selected_hazard: StringName


## Create one session per active level attempt, with at least one supplied hazard.
func _init(case_data: Dictionary) -> void:
	for hazard: Dictionary in case_data["hazards"]:
		var id: StringName = hazard["hazard_id"]
		_drafts[id] = {
			"hazard_id": id,
			"likelihood_id": RiskAssessment.UNANSWERED,
			"severity_id": RiskAssessment.UNANSWERED,
			"control_option_id": null,
		}
	_selected_hazard = case_data["hazards"][0]["hazard_id"]


func current_draft() -> Dictionary:
	return _drafts[_selected_hazard].duplicate()


func select_hazard(hazard_id: StringName) -> Dictionary:
	_selected_hazard = hazard_id
	return current_draft()


func update_draft(draft: Dictionary) -> void:
	_drafts[draft["hazard_id"]] = draft.duplicate()
