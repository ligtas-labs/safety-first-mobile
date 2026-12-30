extends Control
## Work at Height case files. Changing a leaf never submits an answer.

signal document_viewed(record_id: String)
signal detail_answered(record_id: String, answer: String, correct: bool)
signal closed

const SPREAD := Vector2(1774, 887)
@onready var tabs := [%Register, %Unit, %Permit]
@onready var dividers := [%RegisterPaper, %UnitPaper, %PermitPaper]

var documents: Array[SiteDocument] = []
var viewed_ids: Array = []
var current_index := 0
var is_reassessment := false
var field_files := {}
var require_check := false
var check_key := ""
var leaf := 0
var pages: Array[String] = []
var _mismatch := false
var _equipment_event := false
var _swipe_start := Vector2.ZERO
var _swiping := false
var _turn: Tween
var _dragged := false


func configure_case(run: Dictionary) -> void:
	require_check = run.get("field_version") == "wah_site_1"
	_mismatch = run.selection.has("equipment")
	_equipment_event = run.get("event_id") == "equipment" and run.get("state") != "initial"
	_bind_shift()


func _bind_shift() -> void:
	var changed := _equipment_event and is_reassessment
	var registered := "P-17" if _mismatch else "P-19"
	var installed := "P-22" if changed else "P-19"
	var inspection := "Pending" if _mismatch else "Recorded"
	var status := "Replaced" if changed else "Original"
	field_files = {
		"log": {
			"title": "Site register", "value": registered,
			"question": "Which unit is registered?", "choices": ["P-17", "P-19"],
			"rows": [["Unit no.", registered], ["Location", "East facade"], ["Crew", "Facade team"], ["Task", "Inspection"]],
			"note": "Compare the register with the metal tag."
		},
		"plate": {
			"title": "Replacement tag" if changed else "Platform tag",
			"value": installed, "changed": changed, "status": status,
			"question": "Which unit is installed?", "choices": ["P-19", "P-22"],
			"rows": [["Tag ID", installed], ["Fitted to", "Inner rail"], ["Crew", "Facade team"], ["Unit", status]],
			"note": "Does the tag match the permit request?"
		},
		"permit": {
			"title": "Work permit", "value": "West Gate",
			"question": "Where should the crew gather?", "choices": ["East Gate", "West Gate"],
			"rows": [["Meet at", "West Gate"], ["Scope", "East facade"], ["Request", "P-19"], ["Sign-off", inspection]],
			"note": "Find the assembly sign outside the gate."
		}
	}


func _ready() -> void:
	%First.pressed.connect(func(): check_detail(%First.text))
	%Second.pressed.connect(func(): check_detail(%Second.text))
	%Continue.pressed.connect(_continue_review)
	%BackLeaf.pressed.connect(_flip.bind(-1))
	%NextLeaf.pressed.connect(_flip.bind(1))
	%CloseBtn.pressed.connect(close_binder)
	%Enlarge.pressed.connect(show_evidence)
	%PhotoButton.pressed.connect(show_evidence.bind(true))
	%Loupe.pressed.connect(dismiss)
	for i in tabs.size():
		tabs[i].pressed.connect(_turn_to.bind(i))
	resized.connect(_fit_board)
	_fit_board()


func _fit_board() -> void:
	if size.x <= 0 or size.y <= 0: return
	var width := minf(size.x, size.y * 2.25)
	var height := minf(size.y, size.x / 1.75)
	%Board.scale = Vector2(width, height) / SPREAD
	%Board.position = (size - Vector2(width, height)) * 0.5


func open_binder(docs: Array[SiteDocument], already_viewed: Array, reassessment: bool = false, start_index: int = 0) -> void:
	if docs.is_empty(): return
	documents = docs
	viewed_ids = already_viewed.duplicate()
	is_reassessment = reassessment
	_bind_shift()
	show()
	show_page(start_index)


func show_evidence(photo := false) -> void:
	if _dragged or %Turn.visible: return
	%Form.magnify(photo)
	%Loupe.show()
	%Loupe.grab_focus()


func dismiss() -> void:
	if %Loupe.visible:
		%Loupe.hide()
	else:
		close_binder()


func close_binder() -> void:
	_swiping = false
	_stop_turn()
	%Loupe.hide()
	if visible:
		hide()
		closed.emit()


func step_page(delta: int) -> void:
	var next := current_index + delta
	if next >= 0 and next < documents.size():
		show_page(next)


func show_page(index: int) -> void:
	_stop_turn()
	_show_record(index)


func _show_record(index: int) -> void:
	if documents.is_empty(): return
	get_node("/root/AudioManager").cue("page")
	%Loupe.hide()
	current_index = clampi(index, 0, documents.size() - 1)
	var doc := documents[current_index]
	var id := doc.record_id
	%Form.bind(id, field_files)
	if not require_check and id not in viewed_ids:
		viewed_ids.append(id)
		document_viewed.emit(id)
	var file: Dictionary = field_files[id]
	check_key = file.value
	var choices: Array = file.choices.duplicate()
	choices.shuffle()
	%First.text = choices[0]
	%Second.text = choices[1]
	leaf = 0
	_paginate(doc)
	_refresh()


func _refresh() -> void:
	var id := documents[current_index].record_id
	var checked := id in viewed_ids
	%Question.text = "Checked   ·   " + check_key if checked else field_files[id].question
	%First.visible = not checked
	%Second.visible = not checked
	%Continue.visible = checked
	%Continue.text = "Return to site  ›" if _next_unread() == -1 else "Next file  ›"
	%Progress.text = "%d of %d checked" % [viewed_ids.size(), documents.size()]
	for i in tabs.size():
		var exists := i < documents.size()
		tabs[i].visible = exists
		dividers[i].visible = exists
		if not exists: continue
		var title: String = ["Register", "Unit tag", "Permit"][i]
		tabs[i].text = ("✓ " if documents[i].record_id in viewed_ids else "") + title
		dividers[i].modulate = Color.WHITE if i == current_index else Color(0.82, 0.81, 0.78)
		dividers[i].position.y = 0 if i == current_index else 12
		dividers[i].size.y = 90 if i == current_index else 78


func _next_unread() -> int:
	for step in documents.size():
		var next := (current_index + step + 1) % documents.size()
		if documents[next].record_id not in viewed_ids: return next
	return -1


func _continue_review() -> void:
	if _dragged: return
	var next := _next_unread()
	if next == -1:
		close_binder()
	else:
		_turn_to(next)


func check_detail(answer: String) -> void:
	if not require_check or not visible or _dragged or %Loupe.visible or %Turn.visible: return
	var id := documents[current_index].record_id
	if id in viewed_ids: return
	detail_answered.emit(id, answer, answer == check_key)
	if answer != check_key:
		%Question.text = "Check the circled entry again."
		return
	viewed_ids.append(id)
	document_viewed.emit(id)
	_refresh()


func _paginate(doc: SiteDocument) -> void:
	pages.assign([""]) # The first leaf is the original annotated form.
	var notes := doc.compliance_notes.duplicate()
	if is_reassessment and (doc.record_id != "plate" or field_files.plate.changed) and not doc.reassessment_note.is_empty():
		notes.append(doc.reassessment_note)
	var label := %Copy as Label
	var page := ""
	for note in notes:
		label.text = note if page.is_empty() else page + "\n\n" + note
		if not page.is_empty() and label.get_minimum_size().y > %TextArea.size.y:
			pages.append(page)
			page = note
		else:
			page = label.text
	if not page.is_empty(): pages.append(page)
	_flip(0)


func _flip(delta: int) -> void:
	if pages.is_empty(): return
	leaf = clampi(leaf + delta, 0, pages.size() - 1)
	%Entry.visible = leaf == 0
	%TextArea.visible = leaf != 0
	%Title.text = field_files[documents[current_index].record_id].title if leaf == 0 else "Field notes"
	%Copy.text = pages[leaf]
	%BackLeaf.visible = leaf > 0
	%NextLeaf.visible = leaf + 1 < pages.size()
	%NextLeaf.text = "Field notes  ›" if leaf == 0 else "More notes  ›"
	%Folio.text = "%02d / %02d" % [leaf + 1, pages.size()]
	if delta != 0: get_node("/root/AudioManager").cue("page")


func _turn_to(index: int) -> void:
	if index == current_index or index < 0 or index >= documents.size(): return
	_stop_turn()
	%Turn.show()
	_turn = create_tween()
	_turn.tween_method(_fold, 0.0, 0.5, 0.12)
	_turn.tween_callback(_show_record.bind(index))
	_turn.tween_method(_fold, 0.5, 1.0, 0.13)
	_turn.tween_callback(%Turn.hide)


func _fold(progress: float) -> void:
	%Turn.material.set_shader_parameter("progress", progress)


func _stop_turn() -> void:
	if _turn: _turn.kill()
	%Turn.hide()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		dismiss()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or %Loupe.visible: return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if _swiping and absf(event.position.x - _swipe_start.x) >= 48:
			_dragged = true
	if event is InputEventScreenTouch and event.index == 0:
		if event.pressed:
			_dragged = false
			_swipe_start = event.position
			_swiping = true
		elif _swiping:
			_swiping = false
			var travel: Vector2 = event.position - _swipe_start
			if absf(travel.x) < 48 or absf(travel.x) <= absf(travel.y): return
			_dragged = true
			var step := -1 if travel.x > 0 else 1
			if _swipe_start.x < size.x / 2 and leaf + step >= 0 and leaf + step < pages.size():
				_flip(step)
			else:
				_turn_to(current_index + step)
