class_name TaskManager
extends Node
## Reusable task checklist, office-briefing progression, urgent event override,
## and 3D floor-guide target coordinator.

signal tasks_changed

var urgent_id := ""
var urgent_title := ""
var urgent_detail := ""
var urgent_target := Vector3.ZERO
var urgent_has_target := false


func set_urgent_task(id: String, title: String, detail: String, target: Vector3 = Vector3.ZERO, has_target: bool = false) -> void:
	urgent_id = id
	urgent_title = title
	urgent_detail = detail
	urgent_target = target
	urgent_has_target = has_target
	tasks_changed.emit()


func clear_urgent_task() -> void:
	if urgent_id.is_empty():
		return
	urgent_id = ""
	urgent_title = ""
	urgent_detail = ""
	urgent_target = Vector3.ZERO
	urgent_has_target = false
	tasks_changed.emit()


func has_urgent_task() -> bool:
	return not urgent_id.is_empty()


func is_office_briefed(run: Dictionary) -> bool:
	var records: Array = run.get("records", [])
	return bool(run.get("office_briefed", false)) or records.has("log") or records.has("register")


func header_text(run: Dictionary, expanded: bool, drill_name: String = "") -> String:
	var arrow := "▾" if expanded else "▸"
	if has_urgent_task():
		return "%s  URGENT · %s" % [arrow, urgent_title]
	if not drill_name.is_empty():
		return "%s  %s drill" % [arrow, drill_name]
	if not run.get("entered", false):
		return "%s  Check-in" % arrow
	if not is_office_briefed(run):
		return "%s  Site office" % arrow
	return "%s  Tasks · %d of 3" % [arrow, run.get("records", []).size()]


func checklist_text(run: Dictionary, photo_count: int, total_photos: int, drill_name: String = "") -> String:
	if has_urgent_task():
		return "⚠ %s\n☐ %s" % [urgent_title, urgent_detail]
	if not drill_name.is_empty():
		return "⚠ %s drill active\n☐ Reach green assembly point" % drill_name
	if not run.get("entered", false):
		return "☐ Equip PPE at blue locker\n☐ Enter site and check Site Office"
	if not is_office_briefed(run):
		return "☑ PPE check-in cleared\n☐ Visit Site Office to get pre-work tasks"

	var lines := PackedStringArray()
	lines.append("☑ PPE check-in cleared")
	lines.append("☑ Office pre-work tasks received")
	var records: Array = run.get("records", [])
	lines.append(("%s Unit plate") % ("☑" if records.has("plate") else "☐"))
	lines.append(("%s Work permit") % ("☑" if records.has("permit") else "☐"))
	var photos_done := photo_count >= total_photos and total_photos > 0
	lines.append(("%s Hazards (%d of %d)") % ["☑" if photos_done else "☐", photo_count, total_photos])
	if run.get("weather", "afternoon") == "rainy":
		lines.append("⚠ Watch wet / slippery surfaces")
	if records.size() >= 3 and photos_done:
		lines.append("☐ Complete HIRAC & submit")
	return "\n".join(lines)


func compute_guide_target(run: Dictionary, player_pos: Vector3, locker_pos: Vector3, register_node: Node3D, deck_records: Array) -> Dictionary:
	# Returns {"active": bool, "target": Vector3}. Never points toward regular hazards.
	if has_urgent_task() and urgent_has_target:
		return {"active": true, "target": urgent_target}
	if not run.get("entered", false):
		return {"active": true, "target": locker_pos}
	if not is_office_briefed(run) and register_node != null:
		return {"active": true, "target": register_node.global_position}
	var best_pos := Vector3.ZERO
	var best_dist := INF
	var found := false
	var records: Array = run.get("records", [])
	for rec in deck_records:
		if rec == null or records.has(rec.get_meta("record")):
			continue
		var d: float = player_pos.distance_squared_to(rec.global_position)
		if d < best_dist:
			best_dist = d
			best_pos = rec.global_position
			found = true
	return {"active": found, "target": best_pos}
