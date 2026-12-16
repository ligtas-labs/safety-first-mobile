extends RefCounted
## Two separately submitted worksheets in one attempt.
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
	attempt_id = _new_attempt_id()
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

func completion_gap(allow_empty_reassessment := false) -> Dictionary:
	var ids: Array = active.identified_hazard_ids()
	if ids.is_empty() and (stage == "initial" or not allow_empty_reassessment):
		return {"message": "Photograph at least one hazard before submitting."}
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

func complete(allow_empty_reassessment := false) -> Dictionary:
	if stage == "complete": return {}
	var gap := completion_gap(allow_empty_reassessment)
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



static func _new_attempt_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20)]


func checkpoint() -> Dictionary:
	return {
		"format": 1,
		"attempt_id": attempt_id,
		"stage": stage,
		"initial_version": initial_data.fixture_version,
		"reassessment_version": changed_data.fixture_version,
		"initial": initial.checkpoint(),
		"reassessment": {} if stage == "initial" else active.checkpoint(),
	}


static func restore(data: Dictionary, changed: Dictionary, saved: Dictionary) -> RefCounted:
	if saved.get("format") != 1 or not saved.get("attempt_id") is String:
		return null
	if saved.get("initial_version") != data.fixture_version or saved.get("reassessment_version") != changed.fixture_version:
		return null
	if saved.get("stage") not in ["initial", "reassessment", "complete"] or not saved.get("initial") is Dictionary:
		return null
	var attempt = new(data, changed)
	attempt.attempt_id = saved.attempt_id
	if not attempt.initial.restore_checkpoint(saved.initial):
		return null
	if saved.stage != "initial":
		if not saved.get("reassessment") is Dictionary or not attempt.complete().is_empty():
			return null
		if not attempt.active.restore_checkpoint(saved.reassessment):
			return null
	if saved.stage == "complete" and not attempt.complete(true).is_empty():
		return null
	return attempt
