extends VBoxContainer
## Account-scoped view of completed HIRAC checkpoints. Sync never submits coursework.

signal sync_requested
signal review_requested(attempt_id: String)

const Row = preload("res://ui/account/attempt_row.tscn")

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


func _ready() -> void:
	$Actions/Sync.pressed.connect(func(): sync_requested.emit())


func clear_records() -> void:
	for row in $Records.get_children():
		$Records.remove_child(row)
		row.queue_free()
	$Summary.text = ""
	$Actions/Sync.disabled = true


func format_completion(seconds: int, offset_minutes: int) -> String:
	if seconds <= 0:
		return "Completion time unavailable"
	var local := Time.get_datetime_dict_from_unix_time(seconds + offset_minutes * 60)
	return "%s %d, %d at %d:%02d %s" % [
		MONTHS[local.month - 1], local.day, local.year, (int(local.hour) + 11) % 12 + 1,
		local.minute, "AM" if local.hour < 12 else "PM"]


func _save_message(entry: Dictionary) -> String:
	match entry.status:
		"confirmed": return "Synced"
		"superseded": return "Superseded · Continued on another device"
		"blocked": return "Check the first attempt before syncing this retry."
		"attention": return "Sync failed. Review the saved result for details."
	match entry.receipt.get("code", ""):
		"hirac_version_unavailable": return "Saved here. This activity can’t sync yet."
		"sign_in_required": return "Saved here. Sign in again to sync."
		"invalid_confirmation": return "Saved here. We’ll check your result again."
	if entry.get("error_code") == "temporary":
		return "Saved offline · Sync resumes automatically"
	return "Pending sync"


func _summary(total: int, pending: int, attention: int) -> String:
	if total == 0:
		return "Complete a practice session to see your results here."
	var lines := PackedStringArray()
	if pending:
		lines.append("1 attempt waiting to sync" if pending == 1 else "%d attempts waiting to sync" % pending)
	if attention:
		lines.append("1 attempt needs your attention" if attention == 1 else "%d attempts need your attention" % attention)
	if lines.is_empty():
		return "Your attempt is saved to your account." if total == 1 else "All %d attempts are saved to your account." % total
	return "\n".join(lines)


func present(entries: Array, syncing: bool) -> void:
	clear_records()
	var completed := entries.filter(func(entry): return entry.checkpoint.get("stage") == "complete")
	completed.reverse()
	completed.sort_custom(func(a, b): return a.checkpoint.get("completed_unix", 0) > b.checkpoint.get("completed_unix", 0))
	var pending := 0
	var attention := 0
	var offset_minutes := int(Time.get_time_zone_from_system().bias)
	for entry: Dictionary in completed:
		var saved: Dictionary = entry.checkpoint
		var confirmed: bool = entry.status == "confirmed"
		var grade: Dictionary = entry.receipt.assessment if confirmed else saved.get("assessment", {})
		var row := Row.instantiate()
		var kind := "First attempt" if saved.get("retry_of_id", "").is_empty() else "Practice retry"
		if entry.status in ["blocked", "attention"]:
			attention += 1
		elif not confirmed and entry.status != "superseded":
			pending += 1
		var height: bool = saved.get("format") in [3, 4, 5]
		var guided: bool = saved.get("format") == 3 and saved.upload.mode == "guided"
		if height:
			kind = "Field practice" if saved.format == 5 else "Local practice" if saved.format == 4 else ("Guided Practice" if guided else "Graded Independent")
		row.get_node("Title").text = ("Work at Height · " if height else "Hot Work · ") + kind
		row.get_node("Completed").text = format_completion(saved.get("completed_unix", 0), offset_minutes)
		row.get_node("Status").text = "Syncing..." if syncing and saved.get("format") != 4 and entry.status == "pending" else _save_message(entry)
		if confirmed and saved.get("format") != 5 and not guided and saved.get("assessment", {}).get("passes") != grade.get("passes"):
			row.get_node("Status").text = "Synced · Server corrected your result"
		var rating: Variant = grade.get("overall_rating")
		var result := "Completed" if guided else "Score unavailable"
		if saved.get("format") == 5:
			result = "Practice completed"
		elif rating is float or rating is int:
			var score := "%.2f" % rating
			score = score.trim_suffix("0").trim_suffix("0").trim_suffix(".")
			var outcome := "Passed" if grade.get("passes", false) else "Try again"
			result = "%s out of 4 · %s" % [score, outcome]
			if not confirmed:
				result = "Estimated score: " + result
		row.get_node("Rating").text = result
		if height:
			row.get_node("Review").hide()
		else:
			row.get_node("Review").pressed.connect(review_requested.emit.bind(saved.attempt_id))
		$Records.add_child(row)
	$Summary.text = _summary(completed.size(), pending, attention)
	$Actions.visible = pending > 0
	$Actions/Sync.text = "Syncing…" if syncing else "Sync now"
	$Actions/Sync.disabled = syncing or pending == 0
