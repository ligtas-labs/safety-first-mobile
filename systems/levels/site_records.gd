class_name SiteRecords
extends RefCounted


static func required(run: Dictionary) -> Array:
	return run.get("required_records", ["log", "plate", "permit"])


static func remaining(run: Dictionary) -> int:
	var count := 0
	for id in required(run):
		if id not in run.get("records", []):
			count += 1
	return count


static func progress(run: Dictionary) -> String:
	var total := required(run).size()
	return "%d / %d" % [total - remaining(run), total]


static func review(run: Dictionary, id: String) -> bool:
	if id not in required(run) or id in run.records:
		return false
	run.records.append(id)
	run.events.append({"record": id, "stage": run.state})
	return true
