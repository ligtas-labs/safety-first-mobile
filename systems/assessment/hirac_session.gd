extends RefCounted

const RiskAssessment := preload("res://systems/assessment/risk_assessment.gd")

var _configured_hazards: Dictionary
var _drafts: Dictionary
var _identified_hazards: Array[StringName]
var _selected_hazard: StringName
var manual_priority := false
var read_only := false
var general_selected := false
var _priority: Array[StringName] = []
var _risk_matrix: Array


## Create one session per active level attempt. The case provides eligible hazard IDs.
func _init(case_data: Dictionary) -> void:
	_risk_matrix = case_data["risk_matrix"]
	for hazard: Dictionary in case_data["hazards"]:
		_configured_hazards[hazard["hazard_id"]] = true


## A repeated capture selects the existing draft and preserves its answers.
func identify_hazard(hazard_id: StringName) -> Dictionary:
	if read_only or not is_configured_hazard(hazard_id):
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


func register_hazard(hazard_id: StringName) -> void:
	if not hazard_id.is_empty():
		_configured_hazards[hazard_id] = true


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
	general_selected = false
	return current_draft()


func update_draft(draft: Dictionary) -> void:
	var hazard_id: StringName = draft.get("hazard_id", &"")
	if not read_only and _drafts.has(hazard_id):
		_drafts[hazard_id] = draft.duplicate(true)
		_refresh_priority()


func draft_for(hazard_id: StringName) -> Dictionary:
	return _drafts.get(hazard_id, {}).duplicate(true)


func priority_order() -> Array[StringName]:
	_refresh_priority()
	return _priority.duplicate()


## Detached presentation state, supplied atomically with the case to shared UI.
func priority_state() -> Dictionary:
	return {
		"order": priority_order(),
		"identified": identified_hazard_ids(),
		"drafts": _drafts.duplicate(true),
		"manual": manual_priority,
	}


func _refresh_priority() -> void:
	var eligible: Array[StringName] = []
	for id in _identified_hazards:
		var draft: Dictionary = _drafts[id]
		if not RiskAssessment.evaluate(draft.likelihood_id, draft.severity_id, _risk_matrix).is_empty():
			eligible.append(id)
	if manual_priority:
		_priority = _priority.filter(func(id: StringName) -> bool: return id in eligible)
		for id in eligible:
			if id not in _priority:
				_priority.append(id)
	else:
		# Descending rating product; equal scores retain camera discovery order.
		eligible.sort_custom(func(a: StringName, b: StringName) -> bool:
			var left: int = _drafts[a].likelihood_id * _drafts[a].severity_id
			var right: int = _drafts[b].likelihood_id * _drafts[b].severity_id
			return left > right if left != right else _identified_hazards.find(a) < _identified_hazards.find(b)
		)
		_priority = eligible


func move_priority(hazard_id: StringName, direction: int) -> void:
	if read_only: return
	_refresh_priority()
	var index := _priority.find(hazard_id)
	var destination := index + direction
	if index < 0 or destination < 0 or destination >= _priority.size() or absi(direction) != 1:
		return
	manual_priority = true
	_priority.remove_at(index)
	_priority.insert(destination, hazard_id)


func use_rating_order() -> void:
	if read_only: return
	manual_priority = false
	_refresh_priority()


func select_general() -> void:
	general_selected = true



func checkpoint() -> Dictionary:
	var state := priority_state()
	state["selected"] = _selected_hazard
	state["general_selected"] = general_selected
	return state


## The attempt supplies the stage lock after restoring saved answers.
func restore_checkpoint(state: Dictionary) -> bool:
	if not state.get("identified") is Array or not state.get("drafts") is Dictionary or not state.get("order") is Array:
		return false
	for id: StringName in state.identified:
		if not is_configured_hazard(id) or not state.drafts.get(id) is Dictionary:
			return false
		if state.drafts[id].get("hazard_id") != id:
			return false
	var selected: StringName = state.get("selected", &"")
	if not selected.is_empty() and selected not in state.identified:
		return false
	_identified_hazards.assign(state.identified)
	_drafts = state.drafts.duplicate(true)
	_priority.assign(state.order)
	_selected_hazard = selected
	manual_priority = state.get("manual", false)
	general_selected = state.get("general_selected", false)
	_refresh_priority()
	return true
