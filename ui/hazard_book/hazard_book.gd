extends Control

signal opened
signal closed

const Entries = preload("res://ui/hazard_book/hazard_entries.gd")
const Card = preload("res://ui/hazard_book/hazard_card.tscn")
const Tab = preload("res://ui/hazard_book/category_tab.tscn")
const CATEGORIES = [""] + Entries.CATEGORIES
const ICONS = {
	"": preload("res://ui/hazard_book/icons/all.svg"),
	"Physical": preload("res://ui/hazard_book/icons/physical.svg"),
	"Electrical": preload("res://ui/hazard_book/icons/electrical.svg"),
	"Ergonomic": preload("res://ui/hazard_book/icons/ergonomic.svg"),
	"Chemical": preload("res://ui/hazard_book/icons/chemical.svg"),
}
const RAIL_WIDTH := 48

var expanded := false
var reveal: Tween
var bookmark_focus: Control

var category := ""
var last_card: Button
var results: Array[Button] = []
var pages: Array[Array] = []
var page_index := 0
var current_index := 0
var turn: Tween
var turning_page: Control
var previous_back_setting := true
var active := false

func _ready() -> void:
	set_process_input(false)
	%CloseButton.pressed.connect(close_book)
	%Detail.back_requested.connect(request_back)
	%Detail.next_requested.connect(_next_hazard)
	%Detail.close_requested.connect(close_book)
	%Detail.turn_requested.connect(_animate)
	%Leaf.visibility_changed.connect(func(): %Detail.turning = %Leaf.visible)
	%Leaf.gui_input.connect(_turn_input)
	%IndexPrevious.pressed.connect(_turn_index.bind(-1))
	%IndexNext.pressed.connect(_turn_index.bind(1))
	%ClearFilters.pressed.connect(_reset)
	%Search.text_changed.connect(_search)
	%Search.text_submitted.connect(func(_text): %Search.release_focus())
	for value in CATEGORIES:
		var tab := Tab.instantiate()
		tab.icon = ICONS[value]
		tab.accessibility_name = value if value else "All hazards"
		tab.tooltip_text = tab.accessibility_name
		tab.pressed.connect(_bookmark.bind(value))
		%Tabs.add_child(tab)
	for key in Entries.DATA:
		var card := Card.instantiate()
		card.name = key
		card.pressed.connect(_show_detail.bind(card))
		%ActivityGrid.add_child(card)
	%Rows.resized.connect(_resize)
	%BookPanel.resized.connect(_fit_paper)
	_fit_paper()
	resized.connect(_safe_area)
	_safe_area()
	_reset()

func _fit_paper() -> void:
	# The paper shader curves down by 2.6% at the spine and outer edges.
	var paper: StyleBoxFlat = %BookPanel.get_theme_stylebox("panel")
	paper.content_margin_top = maxf(18, ceilf(%BookPanel.size.y * 0.026) + 8)
	%Leaf.offset_top = -paper.content_margin_top

func _safe_area() -> void:
	_collapse()
	_cancel_turn()
	if not OS.has_feature("mobile"):
		return
	var bounds := get_screen_transform().affine_inverse() * Rect2(DisplayServer.get_display_safe_area())
	var inset := (size - bounds.end).max(Vector2.ZERO)
	%SafeArea.add_theme_constant_override("margin_left", maxi(0, ceili(bounds.position.x)))
	%SafeArea.add_theme_constant_override("margin_top", maxi(0, ceili(bounds.position.y)))
	%SafeArea.add_theme_constant_override("margin_right", ceili(inset.x))
	%SafeArea.add_theme_constant_override("margin_bottom", ceili(inset.y))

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
	_collapse()
	_cancel_turn()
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

func _bookmark(value: String) -> void:
	if expanded:
		filter_entries(%Search.text, value)
		return
	_cancel_turn()
	bookmark_focus = get_viewport().gui_get_focus_owner()
	%Search.release_focus()
	expanded = true
	set_process_input(true)
	_update_tabs()
	var overhang: float = %Tabs.get_child(0).right_overhang()
	%Tabs.size.x = %Tabs.get_combined_minimum_size().x
	reveal = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_property(%Reveal, "offset_right", %Tabs.size.x + overhang, 0.16)
	# Clip only during the slide so the rounded corners and shadows can fade out.
	reveal.tween_callback(func(): %Reveal.clip_contents = false)

func _collapse() -> void:
	if not expanded:
		return
	expanded = false
	set_process_input(false)
	if reveal and reveal.is_valid():
		reveal.kill()
	_update_tabs()
	%Tabs.size.x = RAIL_WIDTH
	%Reveal.offset_right = RAIL_WIDTH
	if active and is_instance_valid(bookmark_focus) and bookmark_focus.is_visible_in_tree():
		if bookmark_focus.get_parent() == %Tabs:
			# Keep native pointer/keyboard focus on the chosen tab. On dismissal
			# move focus off the opener without drawing a stray focus ring.
			var index := CATEGORIES.find(category)
			if index >= 0 and not %Tabs.get_child(index).has_focus():
				%Tabs.get_child(index).grab_focus(true)
		elif bookmark_focus != %Search:
			bookmark_focus.grab_focus()
	bookmark_focus = null

func _update_tabs() -> void:
	# Tuck the tab ends under the paper until the labels slide out.
	%Reveal.z_index = %BookPanel.z_index + 1 if expanded else 0
	%Reveal.clip_contents = expanded
	for i in CATEGORIES.size():
		var tab: Button = %Tabs.get_child(i)
		tab.get_node("PageShadow").visible = not expanded
		tab.set_pressed_no_signal(CATEGORIES[i] == category)
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if expanded else HORIZONTAL_ALIGNMENT_CENTER
		tab.text = tab.accessibility_name if expanded else ""

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and not %Reveal.get_global_rect().has_point(event.position):
			var close: Button = %Detail.get_node("%DetailClose") if %Detail.visible else %CloseButton
			_collapse()
			if not close.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()

func _search(query: String) -> void:
	filter_entries(query, "" if query.strip_edges().is_empty() else category)

func filter_entries(query: String, group: String) -> void:
	category = group
	_collapse()
	_cancel_turn()
	if %Detail.visible:
		_show_index()
	var ids := find_ids(query, group)
	_update_tabs()
	%Count.text = "%s   ·   %d" % [group if group else "All hazards", ids.size()]
	%EmptyResults.visible = ids.is_empty()
	%EmptyResults.text = "No hazards in this category." if group and query.strip_edges().is_empty() else "No hazards found."
	results.clear()
	for card in %ActivityGrid.get_children():
		var entry: Dictionary = Entries.DATA[str(card.name)]
		card.hide()
		if entry.id in ids:
			results.append(card)
			card.text = "%02d  %s\n%s · %s" % [results.size(), entry.name, entry.type, entry.task]
	_paginate(null)

func _resize() -> void:
	_cancel_turn()
	var anchor: Button = null
	if %Detail.visible:
		anchor = last_card
	elif last_card and last_card.has_focus():
		anchor = last_card
	elif not pages.is_empty():
		anchor = pages[page_index][0]
	_paginate(anchor)

func _paginate(anchor: Button) -> void:
	pages.clear()
	var remaining := 0.0
	var target := 0
	var gap: int = %ActivityGrid.get_theme_constant("separation")
	for card in results:
		# Measure wrapped text at the actual column width, including hidden rows.
		card.size.x = maxf(1, %Rows.size.x)
		var height := card.get_combined_minimum_size().y
		if height > remaining:
			pages.append([])
			remaining = %Rows.size.y
		pages.back().append(card)
		remaining -= height + gap
		if card == anchor:
			target = pages.size() - 1
	show_page(target)

func show_page(index: int) -> void:
	page_index = index
	for card in results:
		card.visible = not pages.is_empty() and card in pages[index]
	%Pager.visible = pages.size() > 1
	%IndexPrevious.disabled = index == 0
	%IndexNext.disabled = index + 1 >= pages.size()
	%IndexFolio.text = "%d / %d" % [index + 1, pages.size()]

func _turn_index(step: int) -> void:
	var target := page_index + step
	if target >= 0 and target < pages.size():
		_animate(step > 0, show_page.bind(target))

func _show_index() -> void:
	_cancel_turn()
	%Detail.reset_pages()
	%Detail.hide()
	%Index.show()

func _show_detail(card: Button) -> void:
	if %Leaf.visible or not card.visible:
		return
	last_card = card
	%Search.release_focus()
	%Index.hide()
	%Detail.show()
	_bind_hazard(results.find(card))
	%Detail.focus_back()

func _bind_hazard(index: int) -> void:
	current_index = index
	%Detail.bind_entry(Entries.DATA[str(results[index].name)])
	%Detail.show_navigation(index == results.size() - 1)

func _next_hazard() -> void:
	if current_index + 1 < results.size():
		_animate(true, _bind_hazard.bind(current_index + 1))

func _animate(forward: bool, change: Callable) -> void:
	if %Leaf.visible or not active:
		return
	if not %Leaf.material or not is_visible_in_tree():
		change.call()
		return
	var start := 0.0 if forward else 1.0
	turning_page = %Results if %Index.visible else %Detail.get_node("%Right")
	_set_fold(start)
	%Leaf.show()
	turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	turn.tween_method(_set_fold, start, 0.5, 0.17)
	turn.tween_callback(change)
	turn.tween_method(_set_fold, 0.5, 1.0 - start, 0.17).set_ease(Tween.EASE_OUT)
	turn.tween_callback(_finish_turn)

func _set_fold(progress: float) -> void:
	%Leaf.material.set_shader_parameter("progress", progress)
	# Foreshorten the entire printed face toward the spine. Restore it
	# under the fold before the newly revealed header comes into view.
	turning_page.scale.x = 1.0 - 0.38 * progress if progress < 0.5 else 1.0

func _turn_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var close: Button = %Detail.get_node("%DetailClose") if %Detail.visible else %CloseButton
		var point: Vector2 = %Leaf.get_global_transform() * event.position
		if close.get_global_rect().has_point(point):
			close_book()
		elif %Detail.visible and %Detail.get_node("%BackButton").get_global_rect().has_point(point):
			request_back()

func _finish_turn() -> void:
	if turning_page:
		turning_page.scale.x = 1.0
		turning_page = null
	%Leaf.hide()

func _cancel_turn() -> void:
	if turn and turn.is_valid():
		turn.kill()
	_finish_turn()

func request_back() -> void:
	if expanded:
		_collapse()
	elif %Search.has_focus():
		%Search.release_focus()
	elif %Detail.visible:
		_show_index()
		last_card.grab_focus()
	else:
		close_book()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and active:
		request_back()

func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("ui_cancel") and OS.get_name() != "Android":
		get_viewport().set_input_as_handled()
		request_back()
