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
			if target.has_meta("elevated"):
				var observer := target.get_node("Observer")
				if observer.is_node_ready():
					observer.preview_motion("Worried")
				if result == "secure":
					target.get_node("Fixed").show()
					if id == "drop_zone":
						target.get_node("Unsafe").position.z = -0.48
			if result in ["clear", "isolate"]:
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
