extends Control

signal opened
signal closed

const Entries = preload("res://ui/hazard_book/hazard_entries.gd")
const Card = preload("res://ui/hazard_book/hazard_card.tscn")
const Tab = preload("res://ui/hazard_book/category_tab.tscn")
const CATEGORIES = [""] + Entries.CATEGORIES

var category := ""
var last_card: Button
var saved_scroll := 0
var previous_back_setting := true
var active := false

func _ready() -> void:
	%CloseButton.pressed.connect(close_book)
	%BackButton.pressed.connect(request_back)
	%ClearFilters.pressed.connect(_reset)
	%Search.text_changed.connect(_search)
	%Search.text_submitted.connect(func(_text): %Search.release_focus())
	for value in CATEGORIES:
		var tab := Tab.instantiate()
		tab.text = value if value else "All hazards"
		tab.pressed.connect(_choose.bind(value))
		%Tabs.add_child(tab)
		%Category.add_item(tab.text)
	%Category.item_selected.connect(func(i): _choose(CATEGORIES[i]))
	for key in Entries.DATA:
		var card := Card.instantiate()
		card.name = key
		card.pressed.connect(_show_detail.bind(card))
		%ActivityGrid.add_child(card)
	resized.connect(_resize)
	_resize()
	_reset()

func _resize() -> void:
	var compact := size.x < 560
	%Chapters.visible = not compact
	%Spine.visible = not compact
	%Category.visible = compact

func open_book() -> void:
	if active:
		return
	active = true
	previous_back_setting = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	show()
	_show_index()
	_reset()
	%CloseButton.grab_focus()
	opened.emit()

func _exit_tree() -> void:
	if active:
		get_tree().quit_on_go_back = previous_back_setting

func close_book() -> void:
	if not active:
		return
	active = false
	%Detail.reset_pages()
	get_tree().quit_on_go_back = previous_back_setting
	%Search.release_focus()
	hide()
	closed.emit()

func find_ids(query: String, group: String) -> PackedStringArray:
	var ids := PackedStringArray()
	var needle := query.strip_edges().to_lower()
	for entry in Entries.DATA.values():
		if group != "" and entry.type != group:
			continue
		for field in [entry.name, entry.description, entry.keywords]:
			if needle.is_empty() or needle in field.to_lower():
				ids.append(entry.id)
				break
	return ids

func _reset() -> void:
	%Search.clear()
	%Search.release_focus()
	filter_entries("", "")

func _choose(value: String) -> void:
	filter_entries(%Search.text, value)

func _search(query: String) -> void:
	filter_entries(query, "" if query.strip_edges().is_empty() else category)

func filter_entries(query: String, group: String) -> void:
	category = group
	var ids := find_ids(query, group)
	for i in CATEGORIES.size():
		var tab: Button = %Tabs.get_child(i)
		tab.set_pressed_no_signal(CATEGORIES[i] == group)
		tab.text = ("✓  " if tab.button_pressed else "") + %Category.get_item_text(i)
	%Category.select(CATEGORIES.find(group))
	%Count.text = "%s   ·   %d" % [group if group else "All hazards", ids.size()]
	%EmptyResults.visible = ids.is_empty()
	%EmptyResults.text = "No hazards in this category." if group and query.strip_edges().is_empty() else "No hazards found."
	for card in %ActivityGrid.get_children():
		var entry: Dictionary = Entries.DATA[str(card.name)]
		card.visible = entry.id in ids
		card.text = "%02d    %s\n         %s  ·  %s" % [ids.find(entry.id) + 1, entry.name, entry.type, entry.task]
	%ActivityScroll.scroll_vertical = 0

func _show_index() -> void:
	%Detail.reset_pages()
	%Detail.hide()
	%BackButton.hide()
	%Filters.show()
	%Index.show()

func _show_detail(card: Button) -> void:
	last_card = card
	saved_scroll = %ActivityScroll.scroll_vertical
	%Search.release_focus()
	%Index.hide()
	%Filters.hide()
	%BackButton.show()
	%Detail.show()
	%Detail.bind_entry(Entries.DATA[str(card.name)])
	%BackButton.grab_focus()

func request_back() -> void:
	if %Search.has_focus():
		%Search.release_focus()
	elif %Detail.visible:
		_show_index()
		last_card.grab_focus()
		%ActivityScroll.set_deferred("scroll_vertical", saved_scroll)
	else:
		close_book()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and active:
		request_back()

func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("ui_cancel") and OS.get_name() != "Android":
		get_viewport().set_input_as_handled()
		request_back()
