extends RefCounted

const Barrier = preload("res://content/shared/hazards/control_barrier.tscn")
const POOLS := {
	"event_fire": HazardManager.POOL_FIRE,
	"quake_debris": HazardManager.POOL_DEBRIS,
	"slippery_floor": HazardManager.POOL_SLIPPERY,
	"wet_wiring": HazardManager.POOL_WET_WIRING,
}


static func effect(level: LevelDefinition, id: String, draft: Dictionary, defer: bool, replacement: bool) -> String:
	if defer:
		return "restrict"
	var table := level.replacement_outcomes if replacement else level.outcomes
	var rules: Dictionary = table.get(id, {})
	var key := str(draft.get("control_option_id", "")) + "/"
	return rules.get(key + str(draft.get("control_reason_id", "")), rules.get(key + "*", ""))


static func record(level: LevelDefinition, run: Dictionary, session, stage: String, defer: bool) -> void:
	var replacement: bool = stage == "reassessment" and run.event_id in ["equipment", "delivery", "activity"]
	var effects: Dictionary = run.get("effects", {})
	for id in session.identified_hazard_ids():
		var result := effect(level, id, session.draft_for(id), defer, replacement)
		if not result.is_empty():
			effects[stage + "/" + str(id)] = result
	run.effects = effects


static func project(site: Node3D, pool: ObjectPool, run: Dictionary) -> void:
	for key: String in run.get("effects", {}):
		var parts := key.split("/")
		var id := parts[1]
		var result: String = run.effects[key]
		var targets := []
		if POOLS.has(id):
			targets = pool.active_nodes(POOLS[id]).duplicate()
		else:
			for item in site.get_children():
				if item.has_meta("variant") != (parts[0] == "reassessment"):
					continue
				if item.name == id or item.get_meta("hazard_id", "") == id:
					targets.append(item)
		for target: Node3D in targets:
			var marker := "Control_%s_%s" % [parts[0], target.name]
			# Stop work under a restriction. Keep physical barriers even when the crew leaves.
			if id == "exposure" and result == "restrict" and target.has_node("Motor"):
				target.get_node("Motor").hide()
				target.get_node("Motor").stop()
				target.get_node("SoundWaves").emitting = false
				target.get_node("Panel/Power").hide()
			var stop_work := target.has_method("start_evacuation") or target.is_in_group("dust_plumes")
			if stop_work and result in ["restrict", "separate", "clear"]:
				target.set_meta("removed_by_control", true)
				target.hide()
				target.process_mode = Node.PROCESS_MODE_DISABLED
				for shape in target.find_children("*", "CollisionShape3D", true, false):
					shape.disabled = true
			if result == "clear" and id in ["access", "housekeeping"] and site.has_node("Storage/MaterialStore"):
				_store_loose_material(site, target, id)
			if target.has_meta("elevated"):
				var observer := target.get_node("Observer")
				if observer.is_node_ready():
					observer.preview_motion("Worried")
				if result in ["restrict", "separate", "secure"]:
					observer.set_meta("removed_by_control", true)
					observer.hide()
					observer.process_mode = Node.PROCESS_MODE_DISABLED
					for shape in observer.find_children("*", "CollisionShape3D", true, false):
						shape.disabled = true
				if result == "secure":
					target.get_node("Fixed").show()
					if id == "drop_zone":
						target.get_node("Unsafe").position.z = -0.48
			if result in ["clear", "isolate"]:
				target.set_meta("removed_by_control", true)
				target.hide()
				target.process_mode = Node.PROCESS_MODE_DISABLED
				for shape in target.find_children("*", "CollisionShape3D", true, false):
					(shape as CollisionShape3D).disabled = true
			if result == "clear" or site.has_node(marker):
				continue
			var barrier := Barrier.instantiate() as Node3D
			barrier.name = marker
			site.add_child(barrier)
			barrier.position = target.position + Vector3(0, 0, 0.75)
			if id == "drop_zone":
				barrier.position.y = 0
			elif id == "edge_bay":
				barrier.position = target.position + Vector3(-1.45, 0, 0)
				barrier.rotation.y = PI / 2.0
			elif id == "lanyard":
				barrier.position = Vector3(target.position.x, 0, -8.1)
			if result == "isolate":
				barrier.get_node("Sign").text = "POWER ISOLATED"
			elif result == "separate":
				barrier.get_node("Sign").text = "KEEP CLEAR"

static func _store_loose_material(site: Node3D, target: Node3D, id: String) -> void:
	var marker := "Returned_" + id
	var shelf := site.get_node("Storage/MaterialStore") as Node3D
	if shelf.has_node(marker) or target.has_method("start_evacuation"): return
	var source := target.get_node_or_null("Art") as Node3D
	if source == null: source = target.get_node_or_null("Model") as Node3D
	if source == null: return
	var stored := source.duplicate() as Node3D
	stored.name = marker
	shelf.add_child(stored)
	stored.position = Vector3(0.36 if id == "access" else 1.08, 0.77, 0.14)
	stored.scale *= 0.23


## Use the exact worksheet definitions shown to the learner. Save the resulting
## text with the attempt so future edits cannot change earlier feedback.
static func review_sheet(level: LevelDefinition, sheet: Dictionary, data: Dictionary, title: String, replacement: bool, items: Array, stage: String) -> Array:
	var feedback := []
	for entry in data.hazards:
		var id: String = entry.hazard_id
		var heading := "%s · %s" % [title, entry.get("tab_label", "Site condition")]
		var changed := stage == "reassessment"
		var identification := "reassessment" if changed else "hazard_identification"
		if id not in sheet.identified:
			items.append(_criterion(stage, id, identification, "Hazard identification", false, "Missed hazard."))
			feedback.append([heading, "Missed during inspection: " + str(entry.get("hazard", "Site condition"))])
			# Missing a hazard must not improve the other areas by shrinking their denominators.
			var missed_area := "reassessment" if changed else "protective_measures"
			for field in ["possible_harm", "existing_control"]:
				var expected: String = entry.get(field, "")
				var options: Array = entry.get(field + "_options", [])
				if not expected.is_empty() and options.any(func(option): return option.label == expected):
					var area := "risk_assessment" if field == "possible_harm" and not changed else missed_area
					items.append(_criterion(stage, id, area, field.capitalize(), false, expected))
			items.append(_criterion(stage, id, missed_area, "Protective measure", false, "No measure recorded."))
			if id in ["equipment", "platform", "activity"] or (replacement and id == "access"):
				items.append(_criterion(stage, id, missed_area, "Reason", false, "No explanation recorded."))
			continue
		var draft: Dictionary = sheet.drafts.get(id, {})
		var notes := PackedStringArray()
		var fields := {"hazard": "Hazard", "possible_harm": "Possible harm", "existing_control": "Existing control"}
		for field in fields:
			var expected: String = entry.get(field, "")
			if expected.is_empty():
				continue
			var selected = draft.get(field + "_option_id")
			var choices: Array = entry.get(field + "_options", [])
			if not choices.any(func(option): return option.label == expected):
				continue
			var matches := choices.any(func(option): return option.id == selected and option.label == expected)
			var area := identification
			if not changed and field != "hazard":
				area = "risk_assessment" if field == "possible_harm" else "protective_measures"
			items.append(_criterion(stage, id, area, fields[field], matches, expected))
			notes.append("%s · %s: %s" % ["Matched" if matches else "Review", fields[field], expected])
		var outcome := effect(level, id, draft, false, replacement)
		var actions := {"restrict": "Restrict access", "separate": "Separate activities", "clear": "Clear the area", "secure": "Secure the hazard", "isolate": "Isolate equipment"}
		var control_area := "reassessment" if changed else "protective_measures"
		if id in ["equipment", "platform", "activity"] or (replacement and id == "access"):
			var measure: String = draft.get("control_option_id", "")
			var valid := measure == "choice_0" or (measure == "choice_2" and id in ["activity", "access"])
			items.append(_criterion(stage, id, control_area, "Protective measure", valid,
				"Keep the affected activity on hold or remove the conflict." if valid else "The exposure remains unresolved."))
			items.append(_criterion(stage, id, control_area, "Reason", draft.get("control_reason_id") == "choice_1",
				entry.control_options[0].reasons[1].label))
		else:
			items.append(_criterion(stage, id, control_area, "Control and reason", actions.has(outcome),
				actions.get(outcome, "Review your control and reason.")))
		notes.append("Control: " + str(actions.get(outcome, "Review the measure and your reason.")))
		feedback.append([heading, "\n".join(notes)])
	return feedback


static func _criterion(stage: String, hazard: String, area: String, label: String, matched: bool, feedback: String) -> Dictionary:
	return {
		"stage": stage, "hazard": hazard, "area": area, "label": label,
		"possible": 1, "earned": int(matched), "feedback": feedback,
	}
