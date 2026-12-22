extends PanelContainer

signal selected(open: bool)

const Progress = preload("res://systems/levels/case_progress.gd")
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const STATES := {
	"initial": "In progress", "reassessment": "Reassessment",
	"complete": "Completed", "abandoned": "Archived",
}
const CHANGES := {
	"equipment": "Equipment swap", "activity": "Activity change", "delivery": "Delivery",
	"fire": "Fire", "rain": "Rain", "earthquake": "Earthquake",
}


func bind(run: Dictionary, number: int, parent_number: int, archived: bool, bias_minutes: int, level: LevelDefinition = null) -> void:
	%Attempt.text = "Attempt #%d" % number
	set_meta("attempt_title", %Attempt.text)
	var state: String = "abandoned" if archived else run.get("state", "initial")
	%Status.text = STATES.get(state, "Unknown")
	if state == "complete":
		%Pill.theme_type_variation = &"HistoryComplete"
	elif state == "abandoned":
		%Pill.theme_type_variation = &"HistoryArchived"
	_show_rubric(run, state)
	show_start(run.get("started", ""), bias_minutes)
	%Kind.text = "New practice"
	if not run.get("parent", "").is_empty():
		%Kind.text = "Retry of attempt #%d" % parent_number if parent_number else "Retry"
	var decisions := {}
	for event in run.get("events", []):
		if event.has("decision"):
			decisions[event.get("stage", "initial")] = event.decision
	var snapshot := run
	if state == "abandoned" and decisions.has("initial"):
		snapshot = run.duplicate()
		snapshot.state = "reassessment"
	%Milestones.text = "%d of %d milestones" % [Progress.completed(snapshot), Progress.TASKS.size() - 1]
	var paths: Array = run.get("photos", {}).values()
	%Photos.text = str(paths.filter(func(path): return path is String and not path.is_empty()).size())
	%Records.text = SiteRecords.progress(run)
	%Initial.text = decisions.get("initial", "Not submitted")
	%Final.text = decisions.get("reassessment", "Not submitted")
	%Change.visible = decisions.has("initial") or state in ["complete", "reassessment"]
	%ChangeLabel.visible = %Change.visible
	%Change.text = CHANGES.get(run.get("event_id", ""), "Site change")
	%Next.visible = state in ["initial", "reassessment", "complete"]
	%Next.text = Progress.debrief(run, level) if state == "complete" else Progress.next_task(snapshot)


# Practice saves store the UTC start without a zone suffix.
func show_start(started: String, bias_minutes: int) -> void:
	var utc := started.trim_suffix("Z")
	var digits := utc.replace("-", "").replace("T", "").replace(":", "")
	var valid := utc.match("????-??-??T??:??:??") and digits.length() == 14 and digits.is_valid_int()
	var seconds := Time.get_unix_time_from_datetime_string(utc) if valid else 0
	valid = valid and Time.get_datetime_string_from_unix_time(seconds) == utc
	%Clock.visible = valid
	if not valid:
		%Date.text = "Date unavailable"
		return
	var local := Time.get_datetime_dict_from_unix_time(seconds + bias_minutes * 60)
	%Date.text = "%s %d, %d" % [MONTHS[local.month - 1], local.day, local.year]
	%Time.text = "%d:%02d %s" % [(local.hour + 11) % 12 + 1, local.minute, "AM" if local.hour < 12 else "PM"]


func _show_rubric(run: Dictionary, state: String) -> void:
	%Rubric.clear()
	%Rubric.add_theme_font_override("normal_font", %Kind.get_theme_font("font"))
	%Rubric.add_theme_font_override("bold_font", %Attempt.get_theme_font("font"))
	var rubric: Dictionary = run.get("practice_rubric", {})
	if rubric.is_empty():
		var note := "Finish both inspections to see your practice feedback."
		if state == "complete":
			note = "This earlier attempt has no saved rubric. Your original feedback is below."
		elif state == "abandoned":
			note = "This attempt ended before both inspections were completed."
		%Rubric.add_text(note)
		return
	%Rubric.add_text("Work at Height · Version %d\nPractice only · No grade or certification" % rubric.version)
	if rubric.has("score"):
		%Rubric.add_text("\nScore: %.2f out of 4" % rubric.score.overall_rating)
	for criterion in rubric.criteria + rubric.get("feedback", []):
		%Rubric.push_bold()
		%Rubric.add_text("\n\n" + criterion[0] + "\n")
		%Rubric.pop()
		%Rubric.add_text(criterion[1])


func _on_toggle_toggled(expanded: bool) -> void:
	%Details.visible = expanded
	%Attempt.text = "Work at Height" if expanded else get_meta("attempt_title")
	%Toggle.text = "Back to history" if expanded else "View attempt"
	selected.emit(expanded)
