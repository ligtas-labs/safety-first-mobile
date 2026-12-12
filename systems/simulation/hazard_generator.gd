extends RefCounted

static func start(level: Resource, history: Array, parent := {}) -> Dictionary:
	var variant := 0
	for previous in history:
		if previous.parent == "":
			variant = (previous.variant + 1) % level.changes.size()
			break
	return {
		"id": Crypto.new().generate_random_bytes(16).hex_encode(),
		"level": level.level_id, "revision": level.revision, "version": 1,
		"parent": parent.get("id", ""), "variant": parent.get("variant", variant),
		"state": "initial", "events": [], "records": [], "photos": {},
		"started": Time.get_datetime_string_from_system(true),
	}


static func worksheet(level: Resource, variant: int, changed: bool, matrix: Array) -> Dictionary:
	var change: Dictionary = level.changes[variant]
	var data := {"fixture_version": level.revision, "risk_matrix": matrix,
		"rating_options": [1,2,3,4,5], "hazards": [],
		"capture_prompt": "Photograph the changed condition before reassessing."}
	for id in level.hazards:
		if changed and id != change.affected:
			continue
		var entry: Dictionary = level.hazards[id].duplicate(true)
		if changed:
			entry.merge(change.replacement, true)
		entry.hazard_id = StringName(id)
		data.hazards.append(entry)
	return data
