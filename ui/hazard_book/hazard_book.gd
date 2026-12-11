# to do:
# add styling to hazard book, make it look pretty and on theme

extends Control
signal closed

const Entries = preload("res://ui/hazard_book/hazard_entries.gd")
var last_card: Button
var saved_scroll := 0

func _ready() -> void:
	%CloseButton.pressed.connect(close_book)
	%BackButton.pressed.connect(_back)
	%SourcesButton.pressed.connect(_toggle_source)
	%Filters.hide()
	%EmptyResults.hide()
	%OpenPractice.hide()
	%LaunchError.hide()
	%PracticeHost.hide()
	for card: Button in %ActivityGrid.get_children():
		var entry: Dictionary = Entries.DATA[String(card.name)]
		card.text = "%s\n%s · %s" % [entry.name, entry.type, entry.task]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.pressed.connect(_show_detail.bind(card))
	_show_list()

func open_book() -> void:
	show()
	_show_list()
	%ActivityScroll.scroll_vertical = 0
	%CloseButton.grab_focus()

func close_book() -> void:
	hide()
	closed.emit()

func _show_list() -> void:
	%DetailScroll.hide()
	%BackButton.hide()
	%ActivityScroll.show()

func _show_detail(card: Button) -> void:
	last_card = card
	saved_scroll = %ActivityScroll.scroll_vertical
	var entry: Dictionary = Entries.DATA[String(card.name)]
	%HazardName.text = entry.name
	%Summary.text = "%s · %s\n\n%s\n\nWho is exposed?\n%s\n\nPossible harm\n%s\n\nControl measure\n%s" % [
		entry.type, entry.task, entry.description, entry.people, entry.harm, entry.control]
	%SourceText.text = entry.source
	%SourceText.hide()
	%SourcesButton.text = "Sources"
	%ActivityScroll.hide()
	%DetailScroll.show()
	%BackButton.show()
	%DetailScroll.scroll_vertical = 0
	%BackButton.grab_focus()

func _toggle_source() -> void:
	%SourceText.visible = not %SourceText.visible
	%SourcesButton.text = "Hide sources" if %SourceText.visible else "Sources"
	if %SourceText.visible:
		%DetailScroll.call_deferred("ensure_control_visible", %SourceText)

func _back() -> void:
	if %DetailScroll.visible:
		_show_list()
		last_card.grab_focus()
		%ActivityScroll.set_deferred("scroll_vertical", saved_scroll)
	else:
		close_book()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
