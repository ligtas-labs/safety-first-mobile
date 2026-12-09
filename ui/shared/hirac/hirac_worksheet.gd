extends Control

signal draft_changed(draft: Dictionary)
signal hazard_requested(hazard_id: StringName)
signal close_requested

const RiskAssessment := preload("res://systems/assessment/risk_assessment.gd")
const HazardTab := preload("res://ui/shared/hirac/hazard_tab.tscn")
const SECTION_TITLES := ["Hazard Identification", "Risk Analysis", "Risk Control"]
const SHORT_SECTION_TITLES := ["Identify", "Analysis", "Control"]
const TAB_TITLES := ["1 Identification", "2 Analysis", "3 Control"]

var _hazards: Dictionary
var _hazard_tabs: Dictionary
var _draft: Dictionary
var _case_data: Dictionary
var _photos: Array[Texture2D]
var _photo_index := 0
var _section := 0
var _compact := false

@onready var _scroll: ScrollContainer = %Scroll
@onready var _close: Button = %Close
@onready var _likelihood: OptionButton = %Likelihood
@onready var _severity: OptionButton = %Severity
@onready var _measure: OptionButton = %Measure
@onready var _result: Label = %RiskResult
@onready var _pages: Array[Control] = [%Identification, %Analysis, %Control]
@onready var _tabs: Array[Button] = [%IdentifyTab, %AnalysisTab, %ControlTab]


func _ready() -> void:
	_close.pressed.connect(func() -> void: close_requested.emit())
	_likelihood.item_selected.connect(_option_selected.bind(_likelihood, "likelihood_id"))
	_severity.item_selected.connect(_option_selected.bind(_severity, "severity_id"))
	_measure.item_selected.connect(_option_selected.bind(_measure, "control_option_id"))
	for index in _tabs.size():
		_tabs[index].pressed.connect(_show_section.bind(index))
	%Previous.pressed.connect(_go_to_adjacent_section.bind(-1))
	%Next.pressed.connect(_go_to_adjacent_section.bind(1))
	%PreviousPhoto.pressed.connect(_move_photo.bind(-1))
	%NextPhoto.pressed.connect(_move_photo.bind(1))
	resized.connect(_update_layout)


## The level supplies local case data and owns the drafts. Hazard IDs must be unique in the case.
func open(case_data: Dictionary, draft: Dictionary, identified_hazards: Array[StringName]) -> void:
	_case_data = case_data
	_hazards.clear()
	_hazard_tabs.clear()
	for child in %Hazards.get_children():
		%Hazards.remove_child(child)
		child.queue_free()
	for hazard: Dictionary in case_data["hazards"]:
		_hazards[hazard["hazard_id"]] = hazard
	for hazard_id in identified_hazards:
		var tab := HazardTab.instantiate() as Button
		tab.text = "Hazard %d" % (_hazard_tabs.size() + 1)
		tab.tooltip_text = _hazards[hazard_id]["hazard"]
		tab.pressed.connect(func() -> void: hazard_requested.emit(hazard_id))
		%Hazards.add_child(tab)
		_hazard_tabs[hazard_id] = tab
	show_hazard(draft)
	show()
	_update_layout()
	_close.grab_focus()


## Called by the level when the player switches to a different hazard in the open worksheet.
func show_hazard(draft: Dictionary) -> void:
	_draft = draft.duplicate()
	%EmptyState.visible = draft.is_empty()
	%Steps.visible = not draft.is_empty()
	%Scroll.visible = not draft.is_empty()
	%Footer.visible = not draft.is_empty()
	%HazardDock.visible = not _hazard_tabs.is_empty()
	if draft.is_empty():
		_set_photos({})
		return
	var hazard_id: StringName = draft["hazard_id"]
	var hazard: Dictionary = _hazards[hazard_id]
	for id: StringName in _hazard_tabs:
		(_hazard_tabs[id] as Button).set_pressed_no_signal(id == hazard_id)
	%WorkActivity.text = hazard["work_activity"]
	%Hazard.text = hazard["hazard"]
	%PossibleHarm.text = hazard["possible_harm"]
	%ExistingControl.text = hazard["existing_control"]
	%ControlExisting.text = hazard["existing_control"]
	_set_photos(hazard)
	var rating_choices := _rating_choices(_case_data["rating_options"])
	_set_options(_likelihood, rating_choices, draft["likelihood_id"], RiskAssessment.UNANSWERED)
	_set_options(_severity, rating_choices, draft["severity_id"], RiskAssessment.UNANSWERED)
	_set_options(_measure, hazard["control_options"], draft["control_option_id"], null)
	_update_result()
	_show_section(0)


func _set_photos(hazard: Dictionary) -> void:
	_photos.clear()
	for photo: Texture2D in hazard.get("photos", []):
		_photos.append(photo)
	# Older cases can still supply a single photo.
	if _photos.is_empty() and hazard.get("photo") is Texture2D:
		_photos.append(hazard["photo"])
	_photo_index = 0
	%PhotoGallery.visible = not _photos.is_empty()
	%HazardPhoto.visible = not _photos.is_empty()
	%PhotoNavigation.visible = _photos.size() > 1
	_update_photo()


func _move_photo(direction: int) -> void:
	if not _photos.is_empty():
		_photo_index = clampi(_photo_index + direction, 0, _photos.size() - 1)
		_update_photo()


func _update_photo() -> void:
	%HazardPhoto.texture = null if _photos.is_empty() else _photos[_photo_index]
	%PhotoPosition.text = "" if _photos.is_empty() else "%d of %d" % [_photo_index + 1, _photos.size()]
	%PreviousPhoto.disabled = _photo_index == 0
	%NextPhoto.disabled = _photo_index >= _photos.size() - 1


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _rating_choices(ratings: Array) -> Array:
	var choices: Array[Dictionary] = []
	for rating: int in ratings:
		choices.append({"id": rating, "label": str(rating)})
	return choices


func _set_options(option: OptionButton, choices: Array, selected_id: Variant, unanswered: Variant) -> void:
	option.clear()
	option.add_item("Unanswered")
	option.set_item_metadata(0, unanswered)
	var selected_index := 0
	for choice: Dictionary in choices:
		var index := option.item_count
		option.add_item(choice["label"])
		option.set_item_metadata(index, choice["id"])
		if choice["id"] == selected_id:
			selected_index = index
	option.select(selected_index)
	option.tooltip_text = option.get_item_text(selected_index)


func _option_selected(index: int, option: OptionButton, field: String) -> void:
	_draft[field] = option.get_item_metadata(index)
	option.tooltip_text = option.get_item_text(index)
	if option != _measure:
		_update_result()
	draft_changed.emit(_draft.duplicate())


func _update_result() -> void:
	var likelihood: int = _draft["likelihood_id"]
	var severity: int = _draft["severity_id"]
	var result := RiskAssessment.evaluate(likelihood, severity, _case_data["risk_matrix"])
	_result.text = "" if result.is_empty() else "%d × %d = %d (%s risk)" % [
		likelihood, severity, result["score"], result["label"],
	]


func _go_to_adjacent_section(direction: int) -> void:
	_show_section(_section + direction)
	_tabs[_section].grab_focus()


func _show_section(index: int) -> void:
	_section = index
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)
	%SectionTitle.text = SECTION_TITLES[index]
	_update_footer()
	_scroll.scroll_vertical = 0


func _update_footer() -> void:
	var titles := SHORT_SECTION_TITLES if _compact else SECTION_TITLES
	%Previous.visible = _section > 0
	if _section > 0:
		%Previous.text = "← " + titles[_section - 1]
	%Next.visible = _section < _pages.size() - 1
	if _section < _pages.size() - 1:
		%Next.text = titles[_section + 1] + " →"


func _update_layout() -> void:
	var narrow := size.x < 680.0 or size.x < size.y * 1.25
	_compact = size.x < 680.0
	var horizontal_margin := maxi(16, roundi((size.x - 1060.0) * 0.5))
	var vertical_margin := clampi(roundi((size.y - 600.0) * 0.5), 14, 50)
	vertical_margin = maxi(vertical_margin, roundi((size.y - 1000.0) * 0.5))
	%Frame.add_theme_constant_override("margin_left", horizontal_margin)
	%Frame.add_theme_constant_override("margin_right", horizontal_margin)
	%Frame.add_theme_constant_override("margin_top", vertical_margin)
	%Frame.add_theme_constant_override("margin_bottom", vertical_margin)
	%Layout.vertical = narrow
	%HazardDock.add_theme_constant_override("margin_left", 14 if narrow else 0)
	%HazardDock.add_theme_constant_override("margin_top", 0 if narrow else 58)
	%HazardRail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if narrow else ScrollContainer.SCROLL_MODE_DISABLED
	%HazardRail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if narrow else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	%HazardRail.custom_minimum_size = Vector2(0, 46) if narrow else Vector2(144, 0)
	%Hazards.vertical = not narrow
	for tab: Button in _hazard_tabs.values():
		tab.theme_type_variation = &"HazardTabTop" if narrow else &"HazardTabSide"
	%Ratings.vertical = narrow
	%Title.add_theme_font_size_override("font_size", 22 if _compact else 36)
	for i in _tabs.size():
		_tabs[i].text = SHORT_SECTION_TITLES[i] if _compact else TAB_TITLES[i]
		_tabs[i].add_theme_font_size_override("font_size", 16 if _compact else 20)
	_update_footer()
	for fields in find_children("*", "BoxContainer", true, false):
		if fields.theme_type_variation == &"AssessmentFields":
			fields.vertical = _compact or (fields.get_parent().get_parent() == %Ratings and not narrow)
