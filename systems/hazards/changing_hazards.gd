extends RefCounted
const LEGACY := ["equipment", "delivery", "activity"]
const INCIDENTS := {
	"earthquake": ["quake_debris"],
	"fire": ["event_fire"],
	"rain": ["slippery_floor", "wet_wiring"],
}


static func can_upgrade_layout(run: Dictionary, level: LevelDefinition) -> bool:
	return (level.level_id == "work_at_height" and level.revision == "practice_v4"
		and run.get("level") == level.level_id and run.get("revision") in ["practice_v2", "practice_v3"]
		and run.get("state") in ["initial", "reassessment"]
		and run.get("flow_version", 1) in [1, 2] and run.get("variant") in [0, 1, 2]
		and run.get("selection") is Dictionary and not run.selection.is_empty())


static func migrate(run: Dictionary, level: LevelDefinition = null) -> void:
	if level and can_upgrade_layout(run, level):
		run.backup_pending = true
		run.revision = level.revision
	if run.get("flow_version", 1) >= 2:
		return
	run.flow_version = 2
	run.backup_pending = true
	run.event_id = LEGACY[run.variant]
	run.initial_dynamic = run.get("dynamic_hazards", []).duplicate()
	if run.get("urgent_event_triggered", false) and not run.get("urgent_event_done", false):
		if "event_fire" in run.initial_dynamic:
			run.legacy_response = "fire"
			run.response_stage = "grab_extinguisher"
		elif "quake_debris" in run.initial_dynamic:
			run.legacy_response = "earthquake"
			run.response_stage = "evacuate"


static func next_event(order: Array, history: Array, parent: Dictionary) -> String:
	if not parent.is_empty():
		return parent.get("event_id", LEGACY[parent.variant])
	var valid := []
	for kind in order:
		if (kind in LEGACY or kind in INCIDENTS) and kind not in valid:
			valid.append(kind)
	if valid.is_empty():
		return "equipment"
	for previous in history:
		if previous.parent == "":
			var last: String = previous.get("event_id", LEGACY[previous.variant])
			return valid[(valid.find(last) + 1) % valid.size()]
	return valid.front()


## Pure transition. Commit the returned checkpoint before projecting it onto scenes.
static func decide(run: Dictionary, choice: String, change: Dictionary) -> Dictionary:
	if run.state not in ["initial", "reassessment"]:
		return {}
	var next := run.duplicate(true)
	next.events.append({"stage": run.state, "decision": choice})
	if run.state == "initial":
		migrate(next)
		next.initial_dynamic = run.get("dynamic_hazards", []).duplicate()
		if next.event_id in INCIDENTS:
			next.events.append({"incident": next.event_id})
			next.dynamic_hazards = INCIDENTS[next.event_id].duplicate()
			next.urgent_event_done = false
			next.urgent_event_triggered = false
			if next.event_id == "rain":
				next.weather = "rainy"
		else:
			next.events.append(change.duplicate(true))
		next.state = "reassessment"
		next.records = []
	else:
		next.state = "complete"
	return next
