extends Control
## Flip-page Site Office Document Binder UI.
## Allows trainees to flip through compliance documents (Daily Log, Unit Certificate, Work Permit)
## via buttons, tabs, or horizontal touch swipes, and reopen anytime from the Equippables hotbar.

signal document_viewed(record_id: String)
signal closed

@onready var close_btn: Button = %CloseBtn
@onready var tabs_row: HBoxContainer = $Backdrop/Center/Binder/Stack/TabsRow
@onready var doc_code_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/CodeBadge
@onready var doc_title_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/DocTitle
@onready var sheet_preview: TextureRect = $Backdrop/Center/Binder/Stack/Spread/RightPage/SheetFrame/SheetImage
@onready var prev_btn: Button = %PrevBtn
@onready var status_label: Label = $Backdrop/Center/Binder/Stack/BottomBar/Row/StatusLabel
@onready var next_btn: Button = %NextBtn

var documents: Array[SiteDocument] = []
var viewed_ids: Array = []
var current_index: int = 0
var is_reassessment: bool = false
var _swipe_start := Vector2.ZERO
var _swiping := false


var field_files := {}
var replacement := false
var require_check := false
var check_key := ""
var answers := {}
signal detail_answered(record_id: String, answer: String, correct: bool)


func configure_case(run: Dictionary) -> void:
	require_check = run.get("field_version") == "wah_site_1"
	replacement = run.get("event_id") == "equipment"
	var mismatch: bool = run.selection.has("equipment")
	var registered := "P-17" if mismatch else "P-19"
	var changed: bool = replacement and run.get("state", "reassessment") != "initial"
	var installed := "P-22" if changed else "P-19"
	answers = {
		"log":["Registered unit?", registered, "P-19" if mismatch else "P-17"],
		"plate":["Installed unit?", installed, "P-19" if changed else "P-22"],
		"permit":["Assembly point?", "West Gate", "East Gate"],
	}
	field_files = {
		"log": {"title":"Site register", "code":"FILE 01", "circle":1, "highlight":2,
			"rows":[["Work area","East facade"],["Registered unit", registered],["Crew","Facade team"]],
			"note":"Compare this entry with the metal plate in File 02."},
		"plate": {"title":"Replacement tag" if changed else "Equipment tag", "code":"FILE 02", "circle":0, "highlight":2,
			"rows":[["Installed unit",installed],["Assigned crew","Facade team"],["Delivery","This shift" if changed else "Original unit"]],
			"note":"Check the installed ID against the register and permit."},
		"permit": {"title":"Work permit", "code":"FILE 03", "circle":1, "highlight":2,
			"rows":[["Requested unit","P-19"],["Inspection","Pending" if mismatch else "Recorded"],["Assembly","West Gate"]],
			"note":"Check the drop zone before authorizing facade work."}
	}


var leaf := 0
var pages: Array[String] = []


func _ready() -> void:
	for button in %Choices.get_children():
		button.pressed.connect(func(): check_detail(button.text))
	%BackLeaf.pressed.connect(_flip.bind(-1))
	%NextLeaf.pressed.connect(_flip.bind(1))
	%TextArea.resized.connect(_paginate, CONNECT_DEFERRED)
	resized.connect(_fit_board)
	_fit_board()
	close_btn.pressed.connect(close_binder)
	%Enlarge.pressed.connect(func():
		%RecordImage.texture = sheet_preview.texture
		$FullRecord.show()
	)
	$FullRecord.pressed.connect($FullRecord.hide)
	prev_btn.pressed.connect(func(): step_page(-1))
	next_btn.pressed.connect(func(): step_page(1))
	$Backdrop.gui_input.connect(_on_backdrop_input)
	$Backdrop/Center/Binder/Stack/Spread.gui_input.connect(_on_spread_input)
	for i in tabs_row.get_child_count():
		var btn := tabs_row.get_child(i) as Button
		if btn != null:
			btn.pressed.connect(func(): show_page(i))


func open_binder(docs: Array[SiteDocument], already_viewed: Array, reassessment: bool = false, start_index: int = 0) -> void:
	documents = docs
	viewed_ids = already_viewed.duplicate()
	is_reassessment = reassessment
	visible = true
	show_page(clampi(start_index, 0, maxi(documents.size() - 1, 0)))


func close_binder() -> void:
	$FullRecord.hide()
	if not visible:
		return
	visible = false
	closed.emit()


func step_page(delta: int) -> void:
	if documents.is_empty():
		return
	var next_idx := clampi(current_index + delta, 0, documents.size() - 1)
	if next_idx != current_index:
		show_page(next_idx)


func show_page(index: int) -> void:
	get_node("/root/AudioManager").cue("page")
	if documents.is_empty():
		return
	current_index = clampi(index, 0, documents.size() - 1)
	var doc: SiteDocument = documents[current_index]
	%Choices.visible = require_check and doc.record_id not in viewed_ids
	%Question.visible = require_check
	if require_check:
		var question: Array = answers[doc.record_id]
		check_key = question[1]
		%Question.text = question[0] if %Choices.visible else "Detail checked  /  " + check_key
		var order := [check_key, str(question[2])]
		order.shuffle()
		%Choices/First.text = order[0]
		%Choices/Second.text = order[1]
	if not require_check and not viewed_ids.has(doc.record_id):
		viewed_ids.append(doc.record_id)
		document_viewed.emit(doc.record_id)
	doc_code_label.text = "%s     %s" % [doc.doc_code, doc.category]
	doc_title_label.text = doc.title
	leaf = 0
	pages.clear()
	%Copy.text = ""
	_paginate.call_deferred()
	var sheet: Dictionary = field_files.get(doc.record_id, {})
	for image in [sheet_preview, %RecordImage]:
		image.get_node("Annotations").bind(sheet)
		image.self_modulate.a = 1.0 if sheet.is_empty() else 0.0
	if is_reassessment and replacement and doc.reassessment_texture != null:
		sheet_preview.texture = doc.reassessment_texture
	else:
		sheet_preview.texture = doc.attachment_texture
	prev_btn.disabled = current_index <= 0
	prev_btn.modulate.a = 0.0 if prev_btn.disabled else 1.0
	next_btn.disabled = current_index >= documents.size() - 1
	next_btn.modulate.a = 0.0 if next_btn.disabled else 1.0
	status_label.text = "%d of %d reviewed" % [viewed_ids.size(), documents.size()]
	_refresh_tabs()


func check_detail(answer: String) -> void:
	if not require_check or not visible or not %Choices.visible: return
	var id := documents[current_index].record_id
	detail_answered.emit(id, answer, answer == check_key)
	if answer != check_key:
		%Question.text = "Check again. " + str(answers[id][0])
		return
	viewed_ids.append(id)
	document_viewed.emit(id)
	show_page(current_index)


func _refresh_tabs() -> void:
	for i in tabs_row.get_child_count():
		var btn := tabs_row.get_child(i) as Button
		if btn == null:
			continue
		if i < documents.size():
			var d: SiteDocument = documents[i]
			btn.visible = true
			var mark := "✓ " if viewed_ids.has(d.record_id) else ""
			btn.text = mark + str({"log": "Daily log", "plate": "Unit tag", "permit": "Permit"}.get(d.record_id, d.title))
			btn.set_pressed_no_signal(i == current_index)
		else:
			btn.visible = false


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var binder: Control = $Backdrop/Center/Binder
		if not binder.get_global_rect().has_point(event.global_position):
			close_binder()


func _on_spread_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_swiping = true
			_swipe_start = st.position
		elif _swiping:
			_swiping = false
			var dx: float = st.position.x - _swipe_start.x
			if absf(dx) > 48.0:
				_flip(-1 if dx > 0.0 else 1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_swiping = true
			_swipe_start = mb.position
		elif _swiping:
			_swiping = false
			var dx: float = mb.position.x - _swipe_start.x
			if absf(dx) > 56.0:
				_flip(-1 if dx > 0.0 else 1)

func _fit_board() -> void:
	var board := $Backdrop/Center/Binder as Control
	board.custom_minimum_size = Vector2(clampf(size.x - 100, 460, 890), clampf(size.y - 16, 300, 514))
	var gap := maxf(0, (size.x - board.custom_minimum_size.x) * 0.5 - 47)
	%BackLeaf.offset_left = gap
	%BackLeaf.offset_right = gap + 44
	%NextLeaf.offset_left = -gap - 44
	%NextLeaf.offset_right = -gap


func _paginate() -> void:
	if documents.is_empty() or not visible or %TextArea.size.y < 20: return
	var doc := documents[current_index]
	var paragraphs := PackedStringArray([doc.summary])
	if field_files.has(doc.record_id):
		var sheet: Dictionary = field_files[doc.record_id]
		paragraphs = PackedStringArray([sheet.note, "%s  /  %s" % sheet.rows[sheet.circle]])
	for note in doc.compliance_notes: paragraphs.append("• " + note)
	if is_reassessment and (doc.record_id != "plate" or replacement) and not doc.reassessment_note.is_empty():
		paragraphs.append("Shift update — " + doc.reassessment_note)
	var label := %Copy as Label
	pages.clear()
	var page := ""
	for paragraph in paragraphs:
		var separator := "\n" if not page.is_empty() else ""
		for word in paragraph.split(" ", false):
			var candidate := page + separator + word
			label.text = candidate
			if not page.is_empty() and label.get_minimum_size().y > %TextArea.size.y:
				pages.append(page)
				page = word
			else:
				page = candidate
			separator = " "
	pages.append(page)
	_flip(0)


func _flip(delta: int) -> void:
	if pages.is_empty(): return
	leaf = clampi(leaf + delta, 0, pages.size() - 1)
	%Copy.text = pages[leaf]
	%BackLeaf.visible = leaf > 0
	%NextLeaf.visible = leaf + 1 < pages.size()
	if delta != 0: get_node("/root/AudioManager").cue("page")
	status_label.text = "%d of %d reviewed" % [viewed_ids.size(), documents.size()]
	if pages.size() > 1: status_label.text += "   ·   Sheet %d/%d" % [leaf + 1, pages.size()]
