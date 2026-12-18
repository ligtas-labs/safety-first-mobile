extends RefCounted
## Stable milestones across the shift change, independent of extra hazards.

const TASKS := [
	"Choose PPE at the blue locker",
	"Review the three site records",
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
	var reviewed: bool = run.get("records", []).size() >= 3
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
