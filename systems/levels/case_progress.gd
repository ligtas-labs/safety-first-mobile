extends RefCounted
## Stable milestones across the shift change, independent of extra hazards.

const TASKS := [
	"Choose PPE at the blue locker",
	"Review site records",
	"Finish the inspection and decide",
	"Check the updated records",
	"Document the changed condition",
	"Submit your final decision",
	"Case complete",
]


static func completed(run: Dictionary) -> int:
	var state: String = run.get("state", "initial")
	if state == "complete":
		return TASKS.size() - 1
	var reviewed: bool = SiteRecords.remaining(run) == 0
	if state == "reassessment":
		if not reviewed:
			return 3
		var assessment: Dictionary = run.get("reassessment", {})
		return 5 if not assessment.get("identified", []).is_empty() else 4
	if not run.get("entered", false):
		return 0
	return 2 if reviewed else 1


static func next_task(run: Dictionary) -> String:
	return TASKS[completed(run)]


## Prefer the original wording when reviewing a completed attempt after a case update.
static func debrief(run: Dictionary, level: LevelDefinition) -> String:
	if not run.get("debrief", "").is_empty():
		return run.debrief
	var restricted: bool = "restrict" in run.get("effects", {}).values()
	var feedback := "Unavailable"
	for event in run.get("events", []):
		if event.has("decision"):
			feedback = "Review remaining risks before authorizing work"
			restricted = restricted or event.decision == "Defer for review"
	if restricted:
		feedback = "Access restricted pending review"
	var names := PackedStringArray()
	for id in run.get("missed", []):
		var pick: Dictionary = run.get("selection", {}).get(id, {})
		var variant = level.variants.get(pick.get("id", "")) if level else null
		var fields: Dictionary = level.hazards.get(id, {}) if level else {}
		if variant:
			fields = variant.fields
		if id in ["wet_wiring", "slippery_floor", "event_fire", "quake_debris"]:
			fields = HazardManager.build_event_hazard_entry(id)
		names.append(fields.get("hazard", str(id).capitalize()))
	var missed := ", ".join(names) if names.size() else "None"
	if not run.has("missed"):
		missed = "Unavailable"
	return "%s\nMissed: %s" % [feedback, missed]


## Freeze a formative evidence checklist. No correctness rating without reviewed criteria.
static func practice_rubric(run: Dictionary, feedback: Array = []) -> Dictionary:
	var initial: Array = run.initial.identified
	var changed: Array = run.reassessment.identified
	var decisions := {}
	for event in run.events:
		if event.has("decision"):
			decisions[event.stage] = event.decision
	return {
		"version": 2,
		"feedback": feedback,
		"criteria": [
			["Review site records", SiteRecords.progress(run) + " records reviewed"],
			["Identify hazards", "%d identified · %d missed" % [initial.size(), run.missed.size()]],
			["Reassess after the change", "Hazards documented: %d" % changed.size()],
			["Decide whether work can proceed", "Before: %s\nAfter: %s" % [
				decisions.get("initial", "Not recorded"), decisions.get("reassessment", "Not recorded")]],
		],
	}
