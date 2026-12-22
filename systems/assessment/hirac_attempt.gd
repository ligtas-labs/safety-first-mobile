extends RefCounted
## Two separately submitted worksheets in one attempt.
const Session = preload("res://systems/assessment/hirac_session.gd")
const Assessment = preload("res://systems/assessment/hirac_assessment.gd")
var attempt_id: String
var retry_of_id := ""
var started_unix := int(Time.get_unix_time_from_system())
var completed_unix := 0
var initial
var active
var initial_data: Dictionary
var changed_data: Dictionary
var stage := "initial"
var _initial_evidence: Dictionary = {}
var _reassessment_evidence: Dictionary = {}
var _rubric: Dictionary = {}
var _assessment: Dictionary = {}

func _init(data: Dictionary, changed: Dictionary, rubric: Dictionary = {}) -> void:
	attempt_id = _new_attempt_id()
	_rubric = rubric.duplicate(true)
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
	if stage == "initial":
		_initial_evidence = _snapshot(initial, initial_data)
		active.read_only = true
		active = Session.new(changed_data)
		# A changed condition must be photographed again before entering this sheet.
		stage = "reassessment"
	else:
		var reassessment := _snapshot(active, changed_data)
		if not _rubric.is_empty():
			_assessment = Assessment.grade(_rubric.criteria, {
				"initial": _initial_evidence, "reassessment": reassessment,
			})
			if _assessment.is_empty():
				return {"message": "The rubric for this attempt could not be scored. Your answers are still open."}
		_reassessment_evidence = reassessment
		active.read_only = true
		stage = "complete"
		completed_unix = maxi(started_unix, int(Time.get_unix_time_from_system()))
	return {}

func evidence() -> Dictionary:
	return {"attempt_id": attempt_id, "initial": _initial_evidence.duplicate(true), "reassessment": _reassessment_evidence.duplicate(true)}


func assessment_result() -> Dictionary:
	return _assessment.duplicate(true)



static func _new_attempt_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20)]


func checkpoint() -> Dictionary:
	var saved := {
		"format": 1,
		"attempt_id": attempt_id,
		"retry_of_id": retry_of_id,
		"started_unix": started_unix,
		"completed_unix": completed_unix,
		"stage": stage,
		"initial_version": initial_data.fixture_version,
		"reassessment_version": changed_data.fixture_version,
		"initial": initial.checkpoint(),
		"reassessment": {} if stage == "initial" else active.checkpoint(),
	}
	if not _rubric.is_empty():
		saved["format"] = 2
		saved["case_version_id"] = initial_data.fixture_version
		saved["rubric_version_id"] = _rubric.version_id
		saved["assessment"] = _assessment.duplicate(true)
	return saved


static func restore(data: Dictionary, changed: Dictionary, saved: Dictionary, rubric: Dictionary = {}) -> RefCounted:
	if not saved.get("attempt_id") is String:
		return null
	if rubric.is_empty():
		if saved.get("format") != 1:
			return null
	else:
		if saved.get("format") != 2 or saved.get("case_version_id") != data.fixture_version:
			return null
		if saved.get("rubric_version_id") != rubric.version_id or not saved.get("assessment") is Dictionary:
			return null
		var has_assessment: bool = not saved.assessment.is_empty()
		if has_assessment != (saved.get("stage") == "complete"):
			return null
	if saved.get("initial_version") != data.fixture_version or saved.get("reassessment_version") != changed.fixture_version:
		return null
	if saved.get("stage") not in ["initial", "reassessment", "complete"] or not saved.get("initial") is Dictionary:
		return null
	var attempt = new(data, changed)
	attempt.attempt_id = saved.attempt_id
	attempt.retry_of_id = saved.get("retry_of_id", "")
	if not attempt.initial.restore_checkpoint(saved.initial):
		return null
	if saved.stage != "initial":
		if not saved.get("reassessment") is Dictionary or not attempt.complete().is_empty():
			return null
		if not attempt.active.restore_checkpoint(saved.reassessment):
			return null
	if saved.stage == "complete" and not attempt.complete(true).is_empty():
		return null
	# Reopening restores the archived result. Only a new submission invokes the grader.
	attempt._rubric = rubric.duplicate(true)
	attempt._assessment = saved.get("assessment", {}).duplicate(true)
	attempt.started_unix = saved.get("started_unix", 0)
	attempt.completed_unix = saved.get("completed_unix", 0)
	return attempt


func copy_for_submission() -> RefCounted:
	return restore(initial_data, changed_data, checkpoint(), _rubric)


func corrective_retry() -> RefCounted:
	if stage != "complete":
		return null
	var retry = new(initial_data, changed_data, _rubric)
	retry.retry_of_id = attempt_id
	return retry


## View and edit the same answer from the worksheet or another level interaction.
func worksheet_field(worksheet_stage: String, hazard_id: StringName, field: String) -> Dictionary:
	var draft := _stage_draft(worksheet_stage, hazard_id)
	if draft.is_empty() or not draft.has(field) or field == "hazard_id":
		return {}
	var options := _field_options(worksheet_stage, draft, field)
	return {
		"value": draft[field],
		"options": options.duplicate(true),
		"editable": worksheet_stage == stage and not active.read_only and not options.is_empty(),
	}


func edit_field(worksheet_stage: String, hazard_id: StringName, field: String, value: Variant) -> bool:
	var current := worksheet_field(worksheet_stage, hazard_id, field)
	if not current.get("editable", false):
		return false
	var draft := _stage_draft(worksheet_stage, hazard_id)
	if field == "control_option_id" and value != draft[field]:
		draft.control_reason_id = null
	draft[field] = value
	return apply_worksheet_draft(worksheet_stage, draft)


func apply_worksheet_draft(worksheet_stage: String, proposed: Dictionary) -> bool:
	if worksheet_stage != stage or active.read_only:
		return false
	var hazard_id: StringName = proposed.get("hazard_id", &"")
	var draft := _stage_draft(worksheet_stage, hazard_id)
	if draft.is_empty():
		return false
	for field: String in draft:
		if field == "hazard_id":
			continue
		if not proposed.has(field) or not _valid_field(
			field, proposed[field], _field_options(worksheet_stage, proposed, field)
		):
			return false
		draft[field] = proposed[field]
	active.update_draft(draft)
	return true


func _stage_draft(worksheet_stage: String, hazard_id: StringName) -> Dictionary:
	if worksheet_stage == "initial":
		return initial.draft_for(hazard_id)
	if worksheet_stage == "reassessment" and stage != "initial":
		return active.draft_for(hazard_id)
	return {}


func _field_options(worksheet_stage: String, draft: Dictionary, field: String) -> Array:
	var data := initial_data if worksheet_stage == "initial" else changed_data
	if field in ["likelihood_id", "severity_id"]:
		return data.rating_options.map(func(id: int) -> Dictionary: return {"id": id, "label": str(id)})
	for hazard: Dictionary in data.hazards:
		if hazard.hazard_id != draft.hazard_id:
			continue
		if field == "control_reason_id":
			for measure: Dictionary in hazard.get("control_options", []):
				if measure.id == draft.get("control_option_id"):
					return measure.get("reasons", [])
			return []
		if field == "exposed_group_ids":
			return hazard.get("exposed_group_options", [])
		return hazard.get(field.trim_suffix("_option_id") + "_options", [])
	return []


func _valid_field(field: String, value: Variant, options: Array) -> bool:
	var ids := options.map(func(option: Dictionary) -> Variant: return option.id)
	if field == "exposed_group_ids":
		if value is not Array:
			return false
		var seen := {}
		for id: Variant in value:
			if id not in ids or seen.has(id):
				return false
			seen[id] = true
		return true
	if field in ["likelihood_id", "severity_id"]:
		return value is int and (value == 0 or value in ids)
	return value == null or value in ids
