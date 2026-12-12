extends MarginContainer

signal ratings_requested(hazard_id: StringName)
signal move_requested(hazard_id: StringName, direction: int)
signal rating_order_requested

const Row = preload("res://ui/shared/hirac/priority_row.tscn")
const Risk = preload("res://systems/assessment/risk_assessment.gd")
var state: Dictionary = {}
var case_data: Dictionary
var read_only := false

func _ready() -> void:
	$Content/Reset.pressed.connect(func() -> void: rating_order_requested.emit())

func configure(data: Dictionary, presentation: Dictionary) -> void:
	case_data = data
	state = presentation.duplicate(true)

func refresh() -> void:
	$Content/Reset.disabled = read_only
	for child in $Content/ListScroll/Rows.get_children():
		$Content/ListScroll/Rows.remove_child(child)
		child.queue_free()
	if state.is_empty():
		$Content/Mode.text = "RATING ORDER · AUTOMATIC"
		$Content/Empty.show()
		$Content/Reset.hide()
		return
	var order: Array = state.order
	var identified: Array = state.identified
	$Content/Empty.visible = identified.is_empty()
	$Content/Reset.visible = state.manual
	$Content/Mode.text = "YOUR ORDER · MANUAL" if state.manual else "RATING ORDER · AUTOMATIC"
	var display: Array = order.duplicate()
	for id in identified:
		if id not in display:
			display.append(id)
	for id in display:
		var hazard: Dictionary = {}
		for item: Dictionary in case_data.hazards:
			if item.hazard_id == id:
				hazard = item
		var draft: Dictionary = state.drafts[id]
		var risk := Risk.evaluate(draft.likelihood_id, draft.severity_id, case_data.risk_matrix)
		var row := Row.instantiate()
		$Content/ListScroll/Rows.add_child(row)
		row.set_meta("hazard_id", id)
		var rank := order.find(id)
		row.get_node("Fields/Rank").text = str(rank + 1) if rank >= 0 else "◷"
		var title := "Hazard %d" % (identified.find(id) + 1)
		row.get_node("Fields/Details/Hazard").text = title + (" · " + str(hazard.tab_label) if hazard.has("tab_label") else "")
		for rating in ["likelihood", "severity"]:
			var value: Variant = draft[rating + "_id"]
			var label: Label = row.get_node("Fields/Ratings/" + rating.capitalize())
			label.text = str(value) if value else "?"
			label.theme_type_variation = &"GeneralCaption" if value else &"GeneralRisk"
		row.get_node("Fields/Rank").theme_type_variation = &"GeneralRank" if rank >= 0 else &"GeneralPending"
		row.get_node("Fields/Risk").theme_type_variation = &"GeneralCaption" if risk.is_empty() else &"GeneralRisk"
		row.get_node("Fields/Risk").text = "Incomplete ratings" if risk.is_empty() else "%d · %s risk" % [risk.score, risk.label]
		var up: Button = row.get_node("Fields/Actions/Up")
		var down: Button = row.get_node("Fields/Actions/Down")
		var enter: Button = row.get_node("Fields/Actions/EnterRatings")
		up.visible = rank >= 0
		down.visible = rank >= 0
		enter.visible = rank < 0
		up.disabled = read_only or rank <= 0
		down.disabled = read_only or rank == order.size() - 1
		up.get_node("Chevron").modulate.a = 0.35 if up.disabled else 1.0
		down.get_node("Chevron").modulate.a = 0.35 if down.disabled else 1.0
		up.tooltip_text = "Move %s up" % title
		down.tooltip_text = "Move %s down" % title
		up.pressed.connect(_move.bind(id, -1))
		down.pressed.connect(_move.bind(id, 1))
		enter.pressed.connect(func() -> void: ratings_requested.emit(id))

func set_read_only(value: bool) -> void:
	read_only = value
	if is_node_ready():
		refresh()

func _move(id: StringName, direction: int) -> void:
	move_requested.emit(id, direction)
	# Keep keyboard/controller focus on the moved row after rebuilding the list.
	for row in $Content/ListScroll/Rows.get_children():
		if row.get_meta("hazard_id") == id:
			var action: Button = row.get_node("Fields/Actions/Up" if direction < 0 else "Fields/Actions/Down")
			if action.disabled:
				action = row.get_node("Fields/Actions/Down" if direction < 0 else "Fields/Actions/Up")
			action.grab_focus()
