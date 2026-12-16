class_name TaskManager
extends Node
## Reusable task checklist, Site Office window briefing progression, urgent event override,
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
	return bool(run.get("office_briefed", false))


func header_text(run: Dictionary, expanded: bool, drill_name: String = "") -> String:
	var arrow := "▾" if expanded else "▸"
	if has_urgent_task():
		return "%s  URGENT · %s" % [arrow, urgent_title]
	if not drill_name.is_empty():
		return "%s  %s drill" % [arrow, drill_name]
	if not run.get("entered", false):
		return "%s  Check-in" % arrow
	if not is_office_briefed(run):
		return "%s  Office window" % arrow
	return "%s  Tasks · %d/3 files" % [arrow, run.get("records", []).size()]


func checklist_text(run: Dictionary, photo_count: int, total_photos: int, drill_name: String = "") -> String:
	if has_urgent_task():
		return "⚠ %s\n☐ %s" % [urgent_title, urgent_detail]
	if not drill_name.is_empty():
		return "⚠ %s drill active\n☐ Reach green assembly point" % drill_name
	if not run.get("entered", false):
		return "☐ Equip PPE at blue locker\n☐ Enter site and visit Office window"
	if not is_office_briefed(run):
		return "☑ PPE check-in cleared\n☐ Collect Site Files at Office window"

	var lines := PackedStringArray()
	lines.append("☑ PPE check-in cleared")
	var records: Array = run.get("records", [])
	var docs_done := records.size() >= 3
	lines.append(("%s Review Site Files (%d of 3)") % ["☑" if docs_done else "☐", mini(records.size(), 3)])
	var photos_done := photo_count >= total_photos and total_photos > 0
	lines.append(("%s Hazards (%d of %d)") % ["☑" if photos_done else "☐", photo_count, total_photos])
	if run.get("weather", "afternoon") == "rainy":
		lines.append("⚠ Rain: watch slippery floors & wet wiring")
	if docs_done and photos_done:
		lines.append("☐ Complete HIRAC & submit")
	return "\n".join(lines)


func compute_guide_target(run: Dictionary, _player_pos: Vector3, locker_pos: Vector3, office_window_node: Node3D, _extra_targets: Array = []) -> Dictionary:
	# Returns {"active": bool, "target": Vector3}. Never points toward regular hazards.
	if has_urgent_task() and urgent_has_target:
		return {"active": true, "target": urgent_target}
	if not run.get("entered", false):
		return {"active": true, "target": locker_pos}
	if not is_office_briefed(run) and office_window_node != null:
		return {"active": true, "target": office_window_node.global_position}
	return {"active": false, "target": Vector3.ZERO}
