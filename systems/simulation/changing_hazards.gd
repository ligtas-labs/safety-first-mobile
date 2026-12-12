extends RefCounted
## Pure transition. Commit the returned checkpoint before projecting it onto scenes.
static func decide(run: Dictionary, choice: String, change: Dictionary) -> Dictionary:
	if run.state not in ["initial", "reassessment"]:
		return {}
	var next := run.duplicate(true)
	next.events.append({"stage": run.state, "decision": choice})
	if run.state == "initial":
		next.events.append(change.duplicate(true))
		next.state = "reassessment"
		next.records = []
	else:
		next.state = "complete"
	return next
