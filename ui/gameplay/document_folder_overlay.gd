extends Control
## Flip-page Site Office Document Binder UI.
## Allows trainees to flip through compliance documents (Daily Log, Unit Certificate, Work Permit)
## via buttons, tabs, or horizontal touch swipes, and reopen anytime from the Equippables hotbar.

signal document_viewed(record_id: String)
signal closed

@onready var page_counter: Label = $Backdrop/Center/Binder/Stack/TopBar/Row/PageCounter
@onready var close_btn: Button = $Backdrop/Center/Binder/Stack/TopBar/Row/CloseBtn
@onready var tabs_row: HBoxContainer = $Backdrop/Center/Binder/Stack/TabsRow
@onready var doc_code_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/CodeBadge
@onready var doc_title_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/DocTitle
@onready var doc_summary_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/Summary
@onready var notes_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/Notes
@onready var update_box: PanelContainer = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/UpdateBox
@onready var update_label: Label = $Backdrop/Center/Binder/Stack/Spread/LeftPage/LeftStack/UpdateBox/UpdateText
@onready var sheet_preview: TextureRect = $Backdrop/Center/Binder/Stack/Spread/RightPage/SheetFrame/SheetImage
@onready var prev_btn: Button = $Backdrop/Center/Binder/Stack/BottomBar/Row/PrevBtn
@onready var status_label: Label = $Backdrop/Center/Binder/Stack/BottomBar/Row/StatusLabel
@onready var next_btn: Button = $Backdrop/Center/Binder/Stack/BottomBar/Row/NextBtn

var documents: Array[SiteDocument] = []
var viewed_ids: Array = []
var current_index: int = 0
var is_reassessment: bool = false
var _swipe_start := Vector2.ZERO
var _swiping := false


func _ready() -> void:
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
	page_counter.text = "Page %d of %d" % [current_index + 1, documents.size()]
	doc_code_label.text = "%s     %s" % [doc.doc_code, doc.category]
	doc_title_label.text = doc.title
	doc_summary_label.text = doc.summary
	var bullets := PackedStringArray()
	for note in doc.compliance_notes:
		bullets.append("• " + note)
	notes_label.text = "\n".join(bullets)
	var show_update := is_reassessment and not doc.reassessment_note.is_empty()
	update_box.visible = show_update
	if show_update:
		update_label.text = "Shift update   " + doc.reassessment_note
	if is_reassessment and doc.reassessment_texture != null:
		sheet_preview.texture = doc.reassessment_texture
	else:
		sheet_preview.texture = doc.attachment_texture
	prev_btn.disabled = current_index <= 0
	next_btn.disabled = current_index >= documents.size() - 1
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
				step_page(-1 if dx > 0.0 else 1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_swiping = true
			_swipe_start = mb.position
		elif _swiping:
			_swiping = false
			var dx: float = mb.position.x - _swipe_start.x
			if absf(dx) > 56.0:
				step_page(-1 if dx > 0.0 else 1)
