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
		return "%s  %s" % [arrow, urgent_title]
	if not drill_name.is_empty():
		return "%s  %s drill" % [arrow, drill_name]
	if not is_office_briefed(run):
		return "%s  Office window" % arrow
	if not run.get("entered", false): return "%s  PPE check-in" % arrow
	return "%s  Records  %s" % [arrow, SiteRecords.progress(run)]


func checklist_text(run: Dictionary, photo_count: int, total_photos: int, drill_name: String = "", report_ready: bool = false) -> String:
	if has_urgent_task():
		return "⚠ %s\n☐ %s" % [urgent_title, urgent_detail]
	if not drill_name.is_empty():
		return "⚠ %s drill active\n☐ Reach green assembly point" % drill_name
	if not is_office_briefed(run):
		return "☐ Collect files at the Site Office window\n☐ Equip PPE at the blue locker"

	if not run.get("entered", false): return "☑ Site files collected\n☐ Equip required PPE and enter the site"
	var lines := PackedStringArray()
	lines.append("☑ PPE check-in cleared")
	var docs_done := SiteRecords.remaining(run) == 0
	lines.append("%s Review site files (%s)" % ["☑" if docs_done else "☐", SiteRecords.progress(run)])
	var photos_done := photo_count >= total_photos and total_photos > 0
	lines.append(("%s Hazards (%d of %d)") % ["☑" if photos_done else "☐", photo_count, total_photos])
	if run.get("weather", "afternoon") == "rainy":
		lines.append("⚠ Rain: watch slippery floors & wet wiring")
	if report_ready:
		lines.append("☐ Return to Site Office to submit HIRAC")
	elif docs_done and photos_done:
		lines.append("☐ Complete HIRAC worksheet")
	return "\n".join(lines)


func compute_guide_target(run: Dictionary, _player_pos: Vector3, locker_pos: Vector3, office_window_node: Node3D, _extra_targets: Array = [], report_ready: bool = false) -> Dictionary:
	# Returns {"active": bool, "target": Vector3}. Never points toward regular hazards.
	if has_urgent_task() and urgent_has_target:
		return {"active": true, "target": urgent_target}
	if (report_ready or not is_office_briefed(run)) and office_window_node != null:
		return {"active": true, "target": office_window_node.global_position}
	if not run.get("entered", false): return {"active": true, "target": locker_pos}
	return {"active": false, "target": Vector3.ZERO}
