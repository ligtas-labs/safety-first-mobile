extends Control

signal close_requested
signal worksheet_requested(review_initial: bool)
signal retry_requested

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


func _ready() -> void:
	%Close.pressed.connect(func(): close_requested.emit())
	%ReviewInitial.pressed.connect(func(): worksheet_requested.emit(true))
	%ReviewReassessment.pressed.connect(func(): worksheet_requested.emit(false))
	%Initial.pressed.connect(_show_tab.bind("initial"))
	%Reassessment.pressed.connect(_show_tab.bind("reassessment"))
	%Changes.pressed.connect(_show_tab.bind("changes"))
	%Retry.pressed.connect(func(): %ConfirmRetry.popup_centered())
	%ConfirmRetry.confirmed.connect(func(): retry_requested.emit())


func open(provisional: Dictionary, confirmed: Dictionary, hazard_labels: Dictionary, previous := false) -> void:
	$Paper/Content/Header/Title.text = "Previous assessment" if previous else "Assessment"
	$Paper/Content/Actions.visible = not previous
	_provisional = provisional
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
	%Status.text = "Provisional · Saved on device" if confirmed.is_empty() else (
		"Confirmed · Result revised" if changed else "Confirmed · Synced"
	)
	%Outcome.text = _summary(_result)
	%Changes.visible = changed
	_clear(%Areas)
	%SummaryScroll.scroll_vertical = 0
	if _result.get("overall_rating", 3) < 3:
		_label(%Areas, "Overall rating must reach 3.")
	for area: String in AREA_LABELS:
		var ratings: Dictionary = _result.get("area_ratings", {})
		if not ratings.has(area):
			continue
		var percentages: Dictionary = _result.get("area_percentages", {})
		var percentage := " · %.1f%%" % percentages[area] if percentages.has(area) else ""
		_add_area(area, ratings[area], percentage)
	show()
	_show_tab("changes" if changed else "initial")
	%Close.grab_focus()


func _add_area(area: String, rating: int, percentage: String) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.theme_type_variation = &"WorksheetButton"
	button.custom_minimum_size.y = 48
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.text = "%s\n%d / 4%s" % [AREA_LABELS[area], rating, percentage]
	%Areas.add_child(button)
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
	var summary := button.text
	button.text = summary + "\nShow details"
	button.toggled.connect(func(expanded: bool):
		details.visible = expanded
		button.text = summary + ("\nHide details" if expanded else "\nShow details")
	)
	if rating < 2:
		_label(%Areas, "%s must reach rating 2." % AREA_LABELS[area])


func _show_tab(tab: String) -> void:
	_tab = tab
	%Changes.set_pressed_no_signal(tab == "changes")
	%Initial.set_pressed_no_signal(tab == "initial")
	%Reassessment.set_pressed_no_signal(tab == "reassessment")
	_clear(%Items)
	%Scroll.scroll_vertical = 0
	if tab == "changes":
		_card("Confirmed · " + _summary(_result), "Saved offline · " + _summary(_provisional))
		var offline_areas: Dictionary = _provisional.get("area_percentages", {})
		var confirmed_areas: Dictionary = _result.get("area_percentages", {})
		for area: String in AREA_LABELS:
			if offline_areas.has(area) and confirmed_areas.has(area) and not is_equal_approx(offline_areas[area], confirmed_areas[area]):
				_card(AREA_LABELS[area], "%.1f%% offline → %.1f%% confirmed" % [offline_areas[area], confirmed_areas[area]])
		for change: Dictionary in _changes:
			_card(change.title, change.body)
		return
	var previous_group := ""
	var shown := false
	for item: Dictionary in _result.get("items", []):
		if item.stage != tab:
			continue
		var group := _group(item)
		if group != previous_group:
			_label(%Items, group, &"SectionHeading")
			previous_group = group
		var explanation: String = item.get("feedback", "")
		var choice: String = item.get("answer_label", "")
		if not choice.is_empty() and item.has("hazard"):
			explanation = "Your answer · " + choice + "\n" + explanation
		if item.has("best_label"):
			explanation += "\nBest answer · %s (%d/%d)" % [item.best_label, item.possible, item.possible]
		if item.has("risk_label"):
			explanation += "\n" + item.risk_label
		_card("%s · %s" % [item.label, _points(item)], explanation)
		shown = true
	if not shown:
		_label(%Items, "No saved item feedback for this worksheet.")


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
		return "Missed hazard"
	return _hazard_labels.get(item.get("hazard", ""), "Worksheet items")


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
