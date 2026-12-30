extends Control

signal close_requested
signal worksheet_requested(review_initial: bool)
signal retry_requested(independent: bool)

const HazardRow := preload("res://ui/shared/hirac/assessment_hazard.tscn")
const ItemRow := preload("res://ui/shared/hirac/assessment_item.tscn")
const AreaRow := preload("res://ui/shared/hirac/assessment_area.tscn")

const AREA_LABELS := {
	"hazard_identification": "Hazard identification",
	"risk_assessment": "Risk assessment",
	"protective_measures": "Protective measures",
	"reassessment": "Reassessment",
}

var _result: Dictionary
var _provisional: Dictionary
var _changes: Array[Dictionary]
var _hazard_labels: Dictionary
var _tab := "initial"
var _opened := false
var _previous := false
var _confirmed: Dictionary
var _changed := false
var _independent_retry := false


func _ready() -> void:
	resized.connect(_update_layout)
	_update_layout()
	%Close.pressed.connect(func(): close_requested.emit())
	%ReviewInitial.pressed.connect(func(): worksheet_requested.emit(true))
	%ReviewReassessment.pressed.connect(func(): worksheet_requested.emit(false))
	%Initial.pressed.connect(_show_tab.bind("initial"))
	%Reassessment.pressed.connect(_show_tab.bind("reassessment"))
	%Changes.pressed.connect(_show_tab.bind("changes"))
	%Retry.pressed.connect(func(): %ConfirmRetry.popup_centered())
	%ConfirmRetry.confirmed.connect(func(): retry_requested.emit(_independent_retry))


func open(provisional: Dictionary, confirmed: Dictionary, hazard_labels: Dictionary, previous := false, preserve_review := false) -> void:
	if _opened and _provisional == provisional and _confirmed == confirmed and _hazard_labels == hazard_labels and _previous == previous:
		show()
		return
	var review := _review_state() if preserve_review and visible and _previous == previous else {}
	_opened = true
	_previous = previous
	_confirmed = confirmed.duplicate(true)
	%Title.text = "Previous assessment" if previous else "Assessment results"
	%Actions.visible = not previous
	_provisional = provisional.duplicate(true)
	_result = provisional if confirmed.is_empty() else confirmed
	_hazard_labels = hazard_labels
	_changes = _find_changes(provisional, confirmed)
	var changed: bool = not _changes.is_empty() or (
		not confirmed.is_empty() and not provisional.is_empty() and (
			confirmed.passes != provisional.passes or confirmed.overall_rating != provisional.overall_rating
			or confirmed.area_ratings != provisional.area_ratings
			or not _same_percentages(confirmed, provisional)
		)
	)
	_changed = changed
	%Status.text = "Saved on this device" if confirmed.is_empty() else (
		"Score updated" if changed else "Saved to your account"
	)
	%Outcome.text = "Passed" if _result.get("passes", false) else "Try again"
	%Rating.text = ("%.2f" % _result.get("overall_rating", 0.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".")
	%Note.text = "You can review your answers and try again." if confirmed.is_empty() else (
		"Your score changed after syncing. See Score changes." if changed else "Tap an area to see how you did."
	)
	%Outcome.add_theme_color_override("font_color", Color("34553d") if _result.get("passes", false) else Color("823e2d"))
	%Changes.visible = changed
	_clear(%Areas)
	%SummaryScroll.scroll_vertical = 0
	if _result.get("overall_rating", 3) < 3:
		_label(%Areas, "Aim for an overall score of at least 3 out of 4.")
	for area: String in AREA_LABELS:
		var ratings: Dictionary = _result.get("area_ratings", {})
		if not ratings.has(area):
			continue
		var percentages: Dictionary = _result.get("area_percentages", {})
		var percentage := " · %.1f%%" % percentages[area] if percentages.has(area) else ""
		_add_area(area, ratings[area], percentage)
	show()
	_show_tab(review.get("tab", "changes" if changed else "initial"))
	if review.is_empty():
		%Close.grab_focus()
	else:
		_restore_review(review)


func _review_state() -> Dictionary:
	var expanded := []
	for row: Node in %Items.get_children():
		if row.has_meta("review_key") and row.get_node("Summary").button_pressed:
			expanded.append(row.get_meta("review_key"))
	var areas := []
	for row: Node in %Areas.get_children():
		if row is Button and row.button_pressed:
			areas.append(row.get_meta("review_key"))
	return {"tab": _tab, "expanded": expanded, "areas": areas,
		"scroll": %Scroll.scroll_vertical, "summary_scroll": %SummaryScroll.scroll_vertical}


func _restore_review(review: Dictionary) -> void:
	for row: Node in %Items.get_children():
		if row.has_meta("review_key") and row.get_meta("review_key") in review.expanded:
			row.get_node("Summary").button_pressed = true
	for row: Node in %Areas.get_children():
		if row is Button and row.get_meta("review_key") in review.areas:
			row.button_pressed = true
	%Scroll.set_deferred("scroll_vertical", review.scroll)
	%SummaryScroll.set_deferred("scroll_vertical", review.summary_scroll)


func set_sync_state(state: String, guidance := "") -> void:
	var independent := state in ["attention", "blocked"]
	if independent != _independent_retry and %ConfirmRetry.visible:
		%ConfirmRetry.hide()
	_independent_retry = independent
	%Retry.text = "Start new attempt →" if independent else "Try again →"
	%ConfirmRetry.title = "Start a new attempt?" if independent else "Retry the level?"
	%ConfirmRetry.ok_button_text = "Start new attempt" if independent else "Try again"
	%ConfirmRetry.dialog_text = "You’ll start with blank worksheets. Your previous result stays saved." if independent else "A new attempt starts with empty worksheets. This assessment stays saved."
	match state:
		"attention":
			%Note.text = guidance
		"blocked":
			%Note.text = "Your first attempt couldn’t sync. Review it or start a new attempt."
		"pending":
			%Note.text = "This score is an estimate until your work syncs."
		"confirmed":
			%Note.text = "Your score changed after syncing. See Score changes." if _changed else "Your score is saved. Tap an area to see how you did."
		_:
			%Note.text = "Review your answers or try again."


func _add_area(area: String, rating: int, percentage: String) -> void:
	var button := AreaRow.instantiate()
	button.set_meta("review_key", area)
	%Areas.add_child(button)
	var title: Label = button.get_node("Content/Title")
	title.text = "› " + AREA_LABELS[area]
	button.get_node("Content/Score").text = "%s\n%d / 4" % [percentage.trim_prefix(" · "), rating]
	button.tooltip_text = "%s · %s · Rating %d / 4. Expand for item scores." % [AREA_LABELS[area], percentage.trim_prefix(" · "), rating]
	var lines := PackedStringArray()
	var points := 0.0
	for item: Dictionary in _result.get("items", []):
		if item.get("area") != area or item.earned == null:
			continue
		var fraction: float = float(item.earned) / item.possible
		points += fraction
		lines.append("%s · %s\n%s · %.1f%%" % [_group(item), item.label, _points(item), 100 * fraction])
	var details := Label.new()
	details.theme_type_variation = &"WorksheetText"
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.text = "%.2f points / %d items\n\n%s" % [points, lines.size(), "\n\n".join(lines)]
	details.hide()
	%Areas.add_child(details)
	button.toggled.connect(func(expanded: bool):
		details.visible = expanded
		title.text = ("⌄ " if expanded else "› ") + AREA_LABELS[area]
	)
	if rating < 2:
		_label(%Areas, "Aim for at least 2 out of 4 in %s." % AREA_LABELS[area].to_lower())


func _show_tab(tab: String) -> void:
	_tab = tab
	%StageHeading.visible = tab != "changes"
	%StageTitle.text = "Initial assessment" if tab == "initial" else "After conditions changed"
	%Changes.set_pressed_no_signal(tab == "changes")
	%Initial.set_pressed_no_signal(tab == "initial")
	%Reassessment.set_pressed_no_signal(tab == "reassessment")
	_clear(%Items)
	%Scroll.scroll_vertical = 0
	if tab == "changes":
		_card("After syncing · " + _summary(_result), "Before syncing · " + _summary(_provisional))
		var offline_areas: Dictionary = _provisional.get("area_percentages", {})
		var confirmed_areas: Dictionary = _result.get("area_percentages", {})
		for area: String in AREA_LABELS:
			if offline_areas.has(area) and confirmed_areas.has(area) and not is_equal_approx(offline_areas[area], confirmed_areas[area]):
				_card(AREA_LABELS[area], "%.1f%% offline → %.1f%% confirmed" % [offline_areas[area], confirmed_areas[area]])
		for change: Dictionary in _changes:
			_card(change.title, change.body)
		return
	var groups := {}
	for item: Dictionary in _result.get("items", []):
		if item.stage != tab:
			continue
		# Anonymous missed items retain generic labels and never reveal their identity.
		var key: String = item.get("hazard", "")
		if key.is_empty():
			key = "missed" if item.get("feedback") == "Missed hazard." else "priority"
		if not groups.has(key):
			groups[key] = []
		groups[key].append(item)
	for key: String in groups:
		_add_hazard(groups[key])
	var identified := 0
	for key: String in groups:
		if key not in ["missed", "priority"] and groups[key][0].get("feedback") != "Missed hazard.":
			identified += 1
	%StageCount.text = "You identified %d %s" % [identified, "hazard" if identified == 1 else "hazards"]
	if groups.is_empty():
		_label(%Items, "No saved item feedback for this worksheet.")


func _add_hazard(items: Array) -> void:
	var row := HazardRow.instantiate()
	row.set_meta("review_key", items[0].get("hazard", "missed" if items[0].get("feedback") == "Missed hazard." else "priority"))
	%Items.add_child(row)
	var button: Button = row.get_node("Summary")
	var details: PanelContainer = row.get_node("Details")
	var evaluations: VBoxContainer = details.get_node("Evaluations")
	var points := 0.0
	var count := 0
	for item: Dictionary in items:
		if item.earned != null:
			points += float(item.earned) / item.possible
			count += 1
		_add_evaluation(evaluations, item)
	var title := _group(items[0])
	row.get_node("Summary/Content/Labels/Title").text = title
	row.get_node("Summary/Content/Labels/Count").text = "%d %s checked" % [count, "item" if count == 1 else "items"]
	if not items[0].has("hazard") and items[0].get("feedback") != "Missed hazard.":
		row.get_node("Summary/Content/Labels/Count").text = "Across identified hazards"
	row.get_node("Summary/Content/Metrics/Score").text = (
		"%.1f%%" % (100 * points / count)
		if count > 0 else "Not applicable"
	)
	row.get_node("Summary/Content/Metrics/Points").text = "%.2f / %d points" % [points, count] if count > 0 else "Excluded"
	button.tooltip_text = title
	button.toggled.connect(func(expanded: bool):
		details.visible = expanded
		row.get_node("Summary/Content/ArrowSlot/IconFrame/Arrow").rotation = 0.0 if expanded else -PI / 2
	)


func _add_evaluation(parent: Control, item: Dictionary) -> void:
	var card := ItemRow.instantiate()
	parent.add_child(card)
	var score := _points(item)
	if item.earned != null:
		score += " · %.1f%%" % (100.0 * item.earned / item.possible)
	card.get_node("Content/Heading").text = "%s · %s" % [item.label, score]
	var answer: Label = card.get_node("Content/Answer")
	var choice: String = item.get("answer_label", "")
	answer.text = "Your answer · " + choice if not choice.is_empty() else ""
	answer.visible = not answer.text.is_empty() and item.get("feedback") != "Missed hazard."
	card.get_node("Content/Feedback").text = item.get("feedback", "")
	var best: Label = card.get_node("Content/Best")
	best.text = "Best answer · %s (%d/%d)" % [item.get("best_label", ""), item.possible, item.possible]
	best.visible = item.has("best_label")
	var risk: Label = card.get_node("Content/Risk")
	risk.text = item.get("risk_label", "")
	risk.visible = not risk.text.is_empty()


func _same_percentages(left: Dictionary, right: Dictionary) -> bool:
	var left_areas: Dictionary = left.get("area_percentages", {})
	var right_areas: Dictionary = right.get("area_percentages", {})
	if left_areas.size() != right_areas.size():
		return false
	for area: String in left_areas:
		if not right_areas.has(area) or not is_equal_approx(left_areas[area], right_areas[area]):
			return false
	return true

func _find_changes(before: Dictionary, after: Dictionary) -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	if before.is_empty() or after.is_empty():
		return changes
	var previous := {}
	for item: Dictionary in before.get("items", []):
		if item.has("id"):
			previous[item.id] = item
	for item: Dictionary in after.get("items", []):
		var old: Dictionary = previous.get(item.get("id", ""), {})
		if not old.is_empty() and _points(old) != _points(item):
			var stage := "Initial worksheet" if item.stage == "initial" else "Reassessment"
			changes.append({
				"title": "%s · %s · %s" % [stage, _group(item), item.label],
				"body": "%s → %s\n%s" % [_points(old), _points(item), item.get("feedback", "")],
			})
	return changes


func _group(item: Dictionary) -> String:
	if item.get("feedback") == "Missed hazard.":
		var label: String = _hazard_labels.get(item.get("hazard", ""), "")
		return "Missed hazard" if label.is_empty() else "Missed - " + label
	return _hazard_labels.get(item.get("hazard", ""), "Priority comparison")


func _points(item: Dictionary) -> String:
	return "Not applicable" if item.earned == null else "%d / %d" % [item.earned, item.possible]


func _summary(result: Dictionary) -> String:
	if result.is_empty():
		return "No saved score"
	return "%s · %.2f / 4" % ["Pass" if result.passes else "Retry", result.overall_rating]


func _card(title: String, body: String) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"AssessmentRow"
	%Items.add_child(card)
	var content := VBoxContainer.new()
	card.add_child(content)
	_label(content, title, &"SectionHeading")
	if not body.is_empty():
		_label(content, body)


func _label(parent: Control, value: String, variation := &"WorksheetText") -> void:
	var label := Label.new()
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = value
	parent.add_child(label)


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _update_layout() -> void:
	var compact := size.x <= 650
	%SummaryScroll.custom_minimum_size.x = 180 if compact else 222
	%Outcome.add_theme_font_size_override("font_size", 16 if compact else 21)
	%Rating.add_theme_font_size_override("font_size", 20 if compact else 24)
	%Initial.text = "Initial" if compact else "Initial worksheet"
