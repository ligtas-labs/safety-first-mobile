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


var leaf := 0
var pages: Array[String] = []


func _ready() -> void:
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
	if not viewed_ids.has(doc.record_id):
		viewed_ids.append(doc.record_id)
		document_viewed.emit(doc.record_id)
	doc_code_label.text = "%s     %s" % [doc.doc_code, doc.category]
	doc_title_label.text = doc.title
	leaf = 0
	pages.clear()
	%Copy.text = ""
	_paginate.call_deferred()
	if is_reassessment and doc.reassessment_texture != null:
		sheet_preview.texture = doc.reassessment_texture
	else:
		sheet_preview.texture = doc.attachment_texture
	prev_btn.disabled = current_index <= 0
	prev_btn.modulate.a = 0.0 if prev_btn.disabled else 1.0
	next_btn.disabled = current_index >= documents.size() - 1
	next_btn.modulate.a = 0.0 if next_btn.disabled else 1.0
	status_label.text = "%d of %d reviewed" % [viewed_ids.size(), documents.size()]
	_refresh_tabs()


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
	board.custom_minimum_size = Vector2(clampf(size.x - 100, 460, 700), clampf(size.y - 16, 300, 420))
	var gap := maxf(0, (size.x - board.custom_minimum_size.x) * 0.5 - 47)
	%BackLeaf.offset_left = gap
	%BackLeaf.offset_right = gap + 44
	%NextLeaf.offset_left = -gap - 44
	%NextLeaf.offset_right = -gap


func _paginate() -> void:
	if documents.is_empty() or not visible or %TextArea.size.y < 20: return
	var doc := documents[current_index]
	var paragraphs := PackedStringArray([doc.summary])
	for note in doc.compliance_notes: paragraphs.append("• " + note)
	if is_reassessment and not doc.reassessment_note.is_empty():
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
