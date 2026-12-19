extends RefCounted
## Two worksheets in one attempt. Durable saving belongs to LIG-85.
const Session = preload("res://systems/assessment/hirac_session.gd")
var attempt_id: String
var initial
var active
var initial_data: Dictionary
var changed_data: Dictionary
var stage := "initial"
var _initial_evidence: Dictionary = {}
var _reassessment_evidence: Dictionary = {}

func _init(data: Dictionary, changed: Dictionary) -> void:
	attempt_id = "demo-%s-%s" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	initial_data = data.duplicate(true)
	changed_data = changed.duplicate(true)
	# A changed hazard without replacement photos retains its original images.
	for hazard: Dictionary in changed_data.hazards:
		if not hazard.get("photos", []).is_empty() or hazard.get("photo") is Texture2D:
			continue
		for original: Dictionary in initial_data.hazards:
			if original.hazard_id != hazard.hazard_id:
				continue
			if not original.get("photos", []).is_empty():
				hazard["photos"] = original.photos.duplicate()
			elif original.get("photo") is Texture2D:
				hazard["photo"] = original.photo
			break
	initial = Session.new(initial_data)
	active = initial

func current_data() -> Dictionary:
	return initial_data if stage == "initial" else changed_data


func add_dynamic_hazard(entry: Dictionary) -> void:
	var hid: StringName = entry.get("hazard_id", &"")
	if hid.is_empty():
		return
	var target: Dictionary = current_data()
	var list: Array = target.get("hazards", [])
	for existing: Dictionary in list:
		if existing.get("hazard_id", &"") == hid:
			active.register_hazard(hid)
			return
	list.append(entry.duplicate(true))
	active.register_hazard(hid)

func completion_gap() -> Dictionary:
	var ids: Array = active.identified_hazard_ids()
	if ids.is_empty(): return {"message": "Photograph at least one hazard before submitting."}
	for hazard in current_data().hazards:
		if hazard.hazard_id not in ids: continue
		var draft: Dictionary = active.draft_for(hazard.hazard_id)
		for field in ["hazard", "possible_harm", "existing_control", "control"]:
			var choices: Array = hazard.get(field + "_options", [])
			if not choices.is_empty() and not choices.any(func(choice): return choice.id == draft.get(field + "_option_id")):
				return _gap(hazard.hazard_id, field + "_option_id")
		if not hazard.get("exposed_group_options", []).is_empty() and draft.exposed_group_ids.is_empty():
			return _gap(hazard.hazard_id, "exposed_group_ids")
		if draft.likelihood_id not in current_data().rating_options: return _gap(hazard.hazard_id, "likelihood_id")
		if draft.severity_id not in current_data().rating_options: return _gap(hazard.hazard_id, "severity_id")
		for measure in hazard.get("control_options", []):
			if measure.id == draft.control_option_id and not measure.get("reasons", []).is_empty():
				if not measure.reasons.any(func(reason): return reason.id == draft.control_reason_id):
					return _gap(hazard.hazard_id, "control_reason_id")
	return {}

func _gap(id: StringName, field: String) -> Dictionary:
	return {"hazard_id": id, "field": field, "message": "Complete %s for this hazard before submitting." % field.replace("_option_id", "").replace("_id", "").replace("_", " ")}

func _snapshot(session, data: Dictionary) -> Dictionary:
	var result: Dictionary = session.priority_state()
	result["fixture_version"] = data.fixture_version
	result["missed"] = []
	for hazard in data.hazards:
		if hazard.hazard_id not in result.identified: result.missed.append(hazard.hazard_id)
	return result.duplicate(true)

func complete() -> Dictionary:
	if stage == "complete": return {}
	var gap := completion_gap()
	if not gap.is_empty(): return gap
	active.read_only = true
	if stage == "initial":
		_initial_evidence = _snapshot(initial, initial_data)
		active = Session.new(changed_data)
		# A changed condition must be photographed again before entering this sheet.
		stage = "reassessment"
	else:
		_reassessment_evidence = _snapshot(active, changed_data)
		stage = "complete"
	return {}

func evidence() -> Dictionary:
	return {"attempt_id": attempt_id, "initial": _initial_evidence.duplicate(true), "reassessment": _reassessment_evidence.duplicate(true)}
