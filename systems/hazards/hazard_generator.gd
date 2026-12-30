extends RefCounted

const Flow = preload("res://systems/hazards/changing_hazards.gd")


static func scene_definition(path: String, fallback: LevelDefinition) -> LevelDefinition:
	var state := (load(path) as PackedScene).get_state()
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"level_definition":
			var definition := state.get_node_property_value(0, i) as LevelDefinition
			if definition != null:
				return definition
	return fallback


static func resolve_hazard_count(level: Resource, hazard_count_override := 0) -> int:
	if hazard_count_override > 0:
		return hazard_count_override
	return int(level.hazard_count)


static func scene_hazard_count(scene_path: String, fallback: int) -> int:
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return fallback
	var packed := ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		return fallback
	var state := packed.get_state()
	if state == null or state.get_node_count() == 0:
		return fallback
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"hazard_count":
			var value := int(state.get_node_property_value(0, i))
			return value if value > 0 else fallback
	return fallback


static func start(level: Resource, history: Array, parent := {}, hazard_count_override := 0) -> Dictionary:
	var target_count := resolve_hazard_count(level, hazard_count_override)
	var field: bool = (level.level_id == "work_at_height" and level.revision == "practice_v4"
		and level.event_order.has("rain") and target_count >= 4 and target_count <= 8)
	var event_id := Flow.next_event(level.event_order, history, parent)
	if field and parent.is_empty():
		# Seven height or weather checks, two coordination changes and one drill.
		var cycle := ["equipment", "delivery", "rain", "equipment", "rain", "activity", "equipment", "rain", "equipment", "fire"]
		var index := history.filter(func(previous): return previous.get("parent", "") == "").size()
		event_id = cycle[index % cycle.size()]
		if index % 20 == 19: event_id = "earthquake"
		if event_id not in level.event_order:
			event_id = Flow.next_event(level.event_order, history, parent)
	var variant := maxi(0, Flow.LEGACY.find(event_id))
	var seed_value := randi()
	var selection: Dictionary = parent.get("selection", {})
	if parent.is_empty():
		selection = select_hazards(level, variant, seed_value, target_count, history, event_id if field else "")
		if selection.size() != target_count:
			push_error("Incomplete hazard pool")
			return {}
	elif selection.is_empty():
		push_error("Incomplete hazard pool")
		return {}
	return {
		"required_records": level.documents.map(func(doc): return doc.record_id),
		"required_ppe": Array(parent.get("required_ppe", equipment_for(level, selection))).duplicate(),
		"spawn_revision": parent.get("spawn_revision", 1),
		"patrol_count": parent.get("patrol_count", level.patrol_count),
		"enabled_conditions": Array(parent.get("enabled_conditions", level.enabled_conditions)),
		"selection": selection.duplicate(true), "seed": parent.get("seed", seed_value),
		"flow_version": 2, "event_id": event_id,
		"weather": parent.get("starting_weather", level.starting_weather()),
		"starting_weather": parent.get("starting_weather", level.starting_weather()),
		"ppe": [], "entered": false,
		"id": preload("res://systems/assessment/hirac_attempt.gd")._new_attempt_id(),
		"field_version": "wah_site_1" if field and parent.is_empty() else "",
		"level": level.level_id, "revision": level.revision, "version": 1,
		"parent": parent.get("id", ""), "variant": parent.get("variant", variant),
		"state": "initial", "events": [], "records": [], "photos": {},
		"started": Time.get_datetime_string_from_system(true),
	}


static func equipment_for(level: Resource, selection: Dictionary) -> Array:
	var items: Array = level.required_ppe.duplicate()
	for pick in selection.values():
		for item in level.variant_ppe.get(pick.id, []):
			if not items.has(item): items.append(item)
	return items


static func _marker_slots(level: Resource) -> Array:
	var slots := []
	var occupied := {}
	var scene := load(level.spawn_scene) as PackedScene
	if scene == null: return slots
	var state := scene.get_state()
	for i in state.get_node_count():
		if not str(state.get_node_path(i)).trim_prefix("./").begins_with("Site/HazardSpawns/"): continue
		var point := Vector3.ZERO
		var allowed := PackedStringArray()
		for prop in state.get_node_property_count(i):
			var value = state.get_node_property_value(i, prop)
			match state.get_node_property_name(i, prop):
				&"transform": point = value.origin
				&"position": point = value
				&"allowed_variants": allowed = value
		if allowed.is_empty(): continue
		if occupied.has(point):
			push_warning("Ignoring overlapping hazard point %s at %s" % [state.get_node_path(i), point])
			continue
		occupied[point] = true
		slots.append({"at": point, "ids": allowed})
	return slots


static func _assign_group(id: String, pool: Dictionary, slots: Array, owners: Dictionary, seen: Dictionary) -> bool:
	for index in slots.size():
		if seen.has(index): continue
		var variants: Array = pool[id].variants
		if not variants.any(func(v): return slots[index].ids.has(v)): continue
		seen[index] = true
		if not owners.has(index) or _assign_group(owners[index], pool, slots, owners, seen):
			owners[index] = id
			return true
	return false


# History is newest first and scoped to the current learner and level.
# A higher age wins. An unseen variant beats every previously seen one.
static func _variant_ages(history: Array) -> Dictionary:
	var ages := {}
	for i in history.size():
		for pick in history[i].get("selection", {}).values():
			if not ages.has(pick.id):
				ages[pick.id] = i
	return ages


static func _oldest(ids: Array, ages: Dictionary) -> Array:
	var oldest := []
	var best := -1
	for id in ids:
		var age: int = ages.get(id, 2147483647)
		if age > best:
			oldest.clear()
			best = age
		if age == best:
			oldest.append(id)
	return oldest


# Reserve categories instead of permanently marking a given worker or bay unsafe.
static func _field_groups(history: Array, event: String, rng: RandomNumberGenerator) -> Array:
	var ages := {}
	for i in history.size():
		for group in history[i].get("selection", {}):
			if not ages.has(group): ages[group] = i
	var required := []
	var categories := [
		["edge_bay", "deck_gap"],
		["platform", "height", "lanyard", "scaffold"],
		["equipment", "bay_tag", "loose_ladder", "access"],
		["activity", "objects", "drop_zone"]
	]
	var target: String = {"equipment":"equipment", "delivery":"access", "activity":"activity"}.get(event, "")
	for category in categories:
		var candidates := _oldest(category, ages)
		required.append(target if target in category else candidates[rng.randi_range(0, candidates.size()-1)])
	return required


static func select_hazards(level: Resource, variant: int, seed_value: int, hazard_count_override := 0, history: Array = [], field_event := "") -> Dictionary:
	var target_count := resolve_hazard_count(level, hazard_count_override)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var required: Array = level.required_hazards.duplicate()
	var affected: String = level.changes[variant].affected
	if not field_event.is_empty() and target_count >= 4:
		required = _field_groups(history, field_event, rng)
	elif not required.has(affected):
		required.append(affected)
	var pool := {}
	for group in level.hazard_pool:
		pool[group.id] = group
	var selected := {}
	for id in required:
		if level.hazards.has(id) and not pool.has(id):
			selected[id] = {"id": id}
		elif not pool.has(id):
			return {}
	if not level.spawn_scene.is_empty():
		var slots := _marker_slots(level)
		var owners := {}
		var order := required.duplicate()
		var options := pool.keys()
		for list in [slots, options]:
			for i in range(list.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var temp = list[i]
				list[i] = list[j]
				list[j] = temp
		var ages := _variant_ages(history)
		if not ages.is_empty():
			# Keep the seeded shuffle for equal priorities, then prefer fresh groups.
			var previous: Dictionary = history.front().get("selection", {})
			var priority := {}
			for id in options:
				var oldest := _oldest(pool[id].variants, ages)
				if oldest.is_empty(): continue
				var age: int = ages.get(oldest.front(), history.size())
				priority[id] = age * 2 + int(not previous.has(id))
			options.sort_custom(func(a, b): return priority.get(a, -1) > priority.get(b, -1))
		# Reserve a top-floor inspection after mandatory and change targets.
		# With one rotating slot, reserving it forever starves every other group.
		var spare := target_count - required.size()
		if field_event.is_empty() and level.level_id == "work_at_height" and (spare >= 2 or (spare == 1 and ages.is_empty())):
			for candidate in options:
				if candidate in ["edge_bay", "deck_gap"] and not order.has(candidate):
					order.append(candidate)
					break
		for id in options:
			if not order.has(id): order.append(id)
		for id in order:
			if selected.size() + owners.size() >= target_count: break
			if not pool.has(id): continue
			if not _assign_group(id, pool, slots, owners, {}) and required.has(id): return {}
		for index in owners:
			var id: String = owners[index]
			var allowed: Array = pool[id].variants.filter(func(v): return slots[index].ids.has(v))
			allowed = _oldest(allowed, ages)
			selected[id] = {"id": allowed[rng.randi_range(0, allowed.size()-1)], "position": slots[index].at}
		for id in required:
			if not selected.has(id): return {}
		return selected if selected.size() == target_count else {}
	while selected.size() < target_count and not pool.is_empty():
		var id: String = affected if pool.has(affected) else pool.keys()[rng.randi_range(0, pool.size()-1)]
		for required_id in required:
			if pool.has(required_id): id = required_id
		var group: Dictionary = pool[id]
		pool.erase(id)
		if group.variants.is_empty(): return {}
		var chosen_pos: Vector3 = group.position
		var multi_positions: Array = group.get("positions", [])
		if not multi_positions.is_empty():
			chosen_pos = multi_positions[rng.randi_range(0, multi_positions.size() - 1)]
		selected[id] = {"id": group.variants[rng.randi_range(0,group.variants.size()-1)], "position": chosen_pos}
	for id in required:
		if not selected.has(id): return {}
	return selected if selected.size() == target_count else {}


static func worksheet(level: Resource, run: Dictionary, changed: bool, matrix: Array) -> Dictionary:
	var change: Dictionary = level.changes[run.variant]
	var data := {"fixture_version": level.revision, "risk_matrix": matrix,
		"rating_options": [1,2,3,4,5], "hazards": [],
		"capture_prompt": "Photograph the changed condition before reassessing."}
	var dynamic: Array = run.get("dynamic_hazards", [])
	if not changed:
		dynamic = run.get("initial_dynamic", dynamic)
	elif run.get("event_id", "") in Flow.INCIDENTS:
		dynamic = Flow.INCIDENTS[run.event_id]
	for kind in dynamic:
		data.hazards.append(HazardManager.build_event_hazard_entry(kind))
	if changed and run.get("event_id", "") in Flow.INCIDENTS:
		return data
	for id in run.selection:
		if changed and id != change.affected: continue
		var asset = level.variants.get(run.selection[id].id)
		var entry: Dictionary = asset.fields.duplicate(true) if asset else level.hazards[id].duplicate(true)
		if asset and asset.photo: entry.photos = [asset.photo]
		if changed: entry.merge(change.replacement, true)
		entry.hazard_id = StringName(id)
		data.hazards.append(entry)
	return data
