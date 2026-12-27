extends Control

signal draft_changed(draft: Dictionary)
signal hazard_requested(hazard_id: StringName)
signal general_requested
signal priority_move_requested(hazard_id: StringName, direction: int)
signal rating_order_requested
signal close_requested
signal retry_save_requested
var read_only := false

const RiskAssessment := preload("res://systems/assessment/risk_assessment.gd")
const HazardTab := preload("res://ui/shared/hirac/hazard_tab.tscn")
const WorksheetChoice := preload("res://ui/shared/hirac/worksheet_choice.tscn")
const SECTION_TITLES := ["Hazard Identification", "Risk Analysis", "Risk Control"]
const SHORT_SECTION_TITLES := ["Identify", "Analysis", "Control"]
const TAB_TITLES := ["1 Identification", "2 Analysis", "3 Control"]

@export_group("Responsive layout")
@export var landscape_design_height: float
@export var compact_width: float
@export var content_size: Vector2
@export var minimum_margins: Vector2i
@export var max_vertical_margin: int
@export var context_width_ratio: float
@export var context_width_limits: Vector2
@export var photo_height_ratio: float
@export var photo_height_limits: Vector2
@export var choice_padding: float
@export var max_choice_width: float

var _hazards: Dictionary
var _hazard_tabs: Dictionary
var _draft: Dictionary
var _case_data: Dictionary
var _photos: Array[Texture2D]
var _photo_index := 0
var _section := 0
var _compact := false
var _outdated_photo_ids: Array[StringName] = []


@onready var _scroll: ScrollContainer = %Scroll
@onready var _close: Button = %Close
@onready var _hazard_option: OptionButton = %Hazard
@onready var _harm_option: OptionButton = %PossibleHarm
@onready var _existing: OptionButton = %ExistingControl
@onready var _control_existing: OptionButton = %ControlExisting
@onready var _likelihood: OptionButton = %Likelihood
@onready var _severity: OptionButton = %Severity
@onready var _measure: OptionButton = %Measure
@onready var _result: Label = %RiskResult
@onready var _pages: Array[Control] = [%Identification, %Analysis, %Control]
@onready var _tabs: Array[Button] = [%IdentifyTab, %AnalysisTab, %ControlTab]
@onready var _exposed_choices: HFlowContainer = %ExposedChoices
@onready var _reason_choices: VBoxContainer = %ReasonChoices


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	# Scene content stays visible for editing; gameplay establishes its initial state here.
	for control: Control in [
		%EmptyState, %HazardPhoto, %PhotoNavigation, %Analysis, %Control,
		%LegacyHazard, %LegacyPossibleHarm, %LegacyExistingControl, %LegacyControlExisting,
	]:
		control.hide()
	_close.pressed.connect(func() -> void: close_requested.emit())
	%RetrySave.pressed.connect(func() -> void: retry_save_requested.emit())
	_hazard_option.item_selected.connect(_option_selected.bind(_hazard_option, "hazard_option_id"))
	_harm_option.item_selected.connect(_option_selected.bind(_harm_option, "possible_harm_option_id"))
	_existing.item_selected.connect(_option_selected.bind(_existing, "existing_control_option_id"))
	_control_existing.item_selected.connect(_option_selected.bind(_control_existing, "existing_control_option_id"))
	_likelihood.item_selected.connect(_option_selected.bind(_likelihood, "likelihood_id"))
	_severity.item_selected.connect(_option_selected.bind(_severity, "severity_id"))
	_measure.item_selected.connect(_option_selected.bind(_measure, "control_option_id"))
	for index in _tabs.size():
		_tabs[index].pressed.connect(_show_section.bind(index))
	%Previous.pressed.connect(_go_to_adjacent_section.bind(-1))
	%Next.pressed.connect(_go_to_adjacent_section.bind(1))
	%PreviousPhoto.pressed.connect(_move_photo.bind(-1))
	%NextPhoto.pressed.connect(_move_photo.bind(1))
	%GeneralTab.pressed.connect(func() -> void: general_requested.emit())
	%GeneralSheet.move_requested.connect(func(id: StringName, direction: int) -> void: priority_move_requested.emit(id, direction))
	%GeneralSheet.rating_order_requested.connect(func() -> void: rating_order_requested.emit())
	%GeneralSheet.ratings_requested.connect(_general_ratings_requested)
	resized.connect(_update_layout)


func show_unsaved(unsaved: bool) -> void:
	%RetrySave.visible = unsaved and not read_only


## The level supplies local case data and owns the drafts. Hazard IDs must be unique in the case.
func open(case_data: Dictionary, draft: Dictionary, identified_hazards: Array[StringName], priority_state: Dictionary = {}, outdated_photo_ids: Array[StringName] = []) -> void:
	_case_data = case_data
	_outdated_photo_ids = outdated_photo_ids.duplicate()
	update_general(priority_state)
	_hazards.clear()
	_hazard_tabs.clear()
	_clear_buttons(%Hazards)
	for hazard: Dictionary in case_data["hazards"]:
		_hazards[hazard["hazard_id"]] = hazard
	for hazard_id in identified_hazards:
		var tab := HazardTab.instantiate() as Button
		tab.text = "Hazard %d" % (_hazard_tabs.size() + 1)
		tab.pressed.connect(func() -> void: hazard_requested.emit(hazard_id))
		%Hazards.add_child(tab)
		_hazard_tabs[hazard_id] = tab
	show_hazard(draft)
	show()
	_update_layout()
	if draft.is_empty():
		show_general()
	_close.grab_focus()


## Called by the level when the player switches to a different hazard in the open worksheet.
func show_hazard(draft: Dictionary) -> void:
	%GeneralSheet.hide()
	%GeneralTab.set_pressed_no_signal(false)
	%GeneralTab.z_index = 0
	%GeneralTab.get_node("Join").hide()
	_draft = draft.duplicate(true)
	%EmptyState.visible = draft.is_empty()
	%Steps.visible = not draft.is_empty()
	%Scroll.visible = not draft.is_empty()
	%Footer.visible = not draft.is_empty()
	%HazardDock.show()
	if draft.is_empty():
		_set_photos({})
		return
	var hazard_id: StringName = draft["hazard_id"]
	var hazard: Dictionary = _hazards[hazard_id]
	for id: StringName in _hazard_tabs:
		var tab := _hazard_tabs[id] as Button
		tab.set_pressed_no_signal(id == hazard_id)
		tab.z_index = 1 if id == hazard_id else 0
		tab.get_node("Join").visible = id == hazard_id and size.x >= size.y
	%WorkActivity.text = hazard["work_activity"]
	_set_case_options(_hazard_option, %LegacyHazard, hazard, "hazard")
	_set_case_options(_harm_option, %LegacyPossibleHarm, hazard, "possible_harm")
	_set_case_options(_existing, %LegacyExistingControl, hazard, "existing_control")
	_set_case_options(_control_existing, %LegacyControlExisting, hazard, "existing_control")
	_show_exposed_groups(hazard.get("exposed_group_options", []))
	_set_photos(hazard)
	var rating_choices := _rating_choices(_case_data["rating_options"])
	_set_options(_likelihood, rating_choices, draft["likelihood_id"], RiskAssessment.UNANSWERED)
	_set_options(_severity, rating_choices, draft["severity_id"], RiskAssessment.UNANSWERED)
	_set_options(_measure, hazard["control_options"], draft["control_option_id"], null)
	%Rationale.visible = hazard["control_options"].any(
		func(option: Dictionary) -> bool: return not option.get("reasons", []).is_empty()
	)
	_show_reasons()
	_update_result()
	_show_section(0)
	_apply_read_only()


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
	%OutdatedPhoto.visible = not _photos.is_empty() and hazard.get("hazard_id", &"") in _outdated_photo_ids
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


func _set_case_options(option: OptionButton, legacy: Label, hazard: Dictionary, field: String) -> void:
	var choices: Array = hazard.get(field + "_options", [])
	option.visible = not choices.is_empty()
	legacy.visible = choices.is_empty()
	legacy.text = hazard.get(field, "")
	_set_options(option, choices, _draft.get(field + "_option_id"), null)


func _option_selected(index: int, option: OptionButton, field: String) -> void:
	_draft[field] = option.get_item_metadata(index)
	option.tooltip_text = option.get_item_text(index)
	match field:
		"likelihood_id", "severity_id":
			_update_result()
		"existing_control_option_id":
			var other := _control_existing if option == _existing else _existing
			other.select(index)
			other.tooltip_text = option.tooltip_text
		"control_option_id":
			_show_reasons()
	_emit_draft()


func _show_exposed_groups(options: Array) -> void:
	_clear_buttons(_exposed_choices)
	%Exposure.visible = not options.is_empty()
	var selected: Array = _draft.get("exposed_group_ids", [])
	for option: Dictionary in options:
		var id: StringName = option["id"]
		var button := _add_choice(_exposed_choices, option)
		var font := button.get_theme_font("font")
		var width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		button.custom_minimum_size.x = clampf(width + choice_padding, button.custom_minimum_size.x, max_choice_width)
		button.set_pressed_no_signal(id in selected)
		button.toggled.connect(_exposed_toggled.bind(id))
	_update_exposed_status()


func _exposed_toggled(pressed: bool, id: StringName) -> void:
	var groups: Array = _draft.get("exposed_group_ids", [])
	if pressed:
		groups.append(id)
	else:
		groups.erase(id)
	_draft["exposed_group_ids"] = groups
	_update_exposed_status()
	_emit_draft()


func _update_exposed_status() -> void:
	var groups: Array = _draft.get("exposed_group_ids", [])
	%ExposedStatus.text = "Unanswered" if groups.is_empty() else "%d selected" % groups.size()


func _show_reasons() -> void:
	_clear_buttons(_reason_choices)
	var measure_id: Variant = _draft.get("control_option_id")
	var options := _reasons_for_measure(measure_id)
	%ReasonPlaceholder.visible = measure_id == null
	var selected: Variant = _draft.get("control_reason_id")
	var reason_cleared := selected != null and not options.any(
		func(option: Dictionary) -> bool: return option["id"] == selected
	)
	if reason_cleared:
		selected = null
		_draft["control_reason_id"] = null
	if reason_cleared:
		%ReasonHint.text = "The previous reason was cleared because it no longer applies."
	elif options.is_empty():
		%ReasonHint.text = "Choose a protective measure to see its reasons." if measure_id == null else "This measure has no supplied reasons."
	else:
		%ReasonHint.text = "Choose one reason, or leave unanswered."
	var radio_group := ButtonGroup.new()
	radio_group.allow_unpress = true
	for option: Dictionary in options:
		var button := _add_choice(_reason_choices, option)
		button.button_group = radio_group
		button.set_pressed_no_signal(option["id"] == selected)
		button.toggled.connect(_reason_toggled.bind(option["id"]))


func _reasons_for_measure(measure_id: Variant) -> Array:
	var hazard: Dictionary = _hazards[_draft["hazard_id"]]
	for measure: Dictionary in hazard["control_options"]:
		if measure["id"] == measure_id:
			return measure.get("reasons", [])
	return []


func _reason_toggled(pressed: bool, id: StringName) -> void:
	if pressed:
		_draft["control_reason_id"] = id
		%ReasonHint.text = "Choose one reason, or leave unanswered."
		_emit_draft()
	elif _draft.get("control_reason_id") == id:
		_draft["control_reason_id"] = null
		_emit_draft()


func _add_choice(container: Container, option: Dictionary) -> CheckBox:
	var button := WorksheetChoice.instantiate() as CheckBox
	button.text = option["label"]
	container.add_child(button)
	return button


func _clear_buttons(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _emit_draft() -> void:
	if not read_only:
		draft_changed.emit(_draft.duplicate(true))


func _update_result() -> void:
	var likelihood: int = _draft["likelihood_id"]
	var severity: int = _draft["severity_id"]
	var result := RiskAssessment.evaluate(likelihood, severity, _case_data["risk_matrix"])
	%RiskTag.show_result(result)
	_result.text = "" if result.is_empty() else "%d × %d = %d" % [likelihood, severity, result["score"]]


func _go_to_adjacent_section(direction: int) -> void:
	_show_section(_section + direction)
	_tabs[_section].grab_focus()


func _show_section(index: int) -> void:
	_section = index
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)
		_tabs[i].theme_type_variation = &"ActiveStep" if i == index else &"WorksheetButton"
	_update_section_labels()
	_scroll.scroll_vertical = 0


func _update_section_labels() -> void:
	var titles := SHORT_SECTION_TITLES if _compact else SECTION_TITLES
	%SectionTitle.text = "Identify hazard" if _compact and _section == 0 else SECTION_TITLES[_section]
	%Previous.visible = _section > 0
	if _section > 0:
		%Previous.text = "← " + titles[_section - 1]
	%Next.visible = _section < _pages.size() - 1
	if _section < _pages.size() - 1:
		%Next.text = titles[_section + 1] + " →"


func _update_layout() -> void:
	var narrow := size.x < size.y
	var frame: MarginContainer = %Frame
	# The portrait canvas expands in landscape. Size this overlay in landscape
	# design units so the game's canvas stretch doesn't shrink its touch targets.
	var viewport_scale := get_viewport().get_final_transform().get_scale().y
	var frame_scale := 1.0 if narrow else maxf(size.y / landscape_design_height, 1.0 / viewport_scale)
	var layout_size := size / frame_scale
	frame.scale = Vector2.ONE * frame_scale
	frame.offset_right = layout_size.x - size.x
	frame.offset_bottom = layout_size.y - size.y
	_compact = layout_size.x < compact_width
	var horizontal_margin := maxi(minimum_margins.x, roundi((layout_size.x - content_size.x) * 0.5))
	var vertical_margin := clampi(roundi((layout_size.y - content_size.y) * 0.5), minimum_margins.y, max_vertical_margin)
	frame.add_theme_constant_override("margin_left", horizontal_margin)
	frame.add_theme_constant_override("margin_right", horizontal_margin)
	frame.add_theme_constant_override("margin_top", vertical_margin)
	frame.add_theme_constant_override("margin_bottom", vertical_margin)
	var dock: ScrollContainer = %HazardDock
	var dock_parent: Container = %Layout if narrow else %SideTabs
	if dock.get_parent() != dock_parent:
		dock.reparent(dock_parent, false)
		dock_parent.move_child(dock, 0)
	dock.custom_minimum_size = Vector2(0, %GeneralTab.custom_minimum_size.y) if narrow else Vector2(%GeneralTab.custom_minimum_size.x, 0)
	%SideTabs.visible = not narrow
	dock.clip_contents = narrow
	dock.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if narrow else ScrollContainer.SCROLL_MODE_DISABLED
	dock.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if narrow else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	%DockContents.vertical = not narrow
	%GeneralTab.get_node("Join").visible = %GeneralTab.button_pressed and not narrow
	%Hazards.vertical = not narrow
	for tab: Button in _hazard_tabs.values():
		tab.get_node("Join").visible = tab.button_pressed and not narrow
	%Body.vertical = narrow
	%Context.custom_minimum_size.x = 0.0 if narrow else clampf(layout_size.x * context_width_ratio, context_width_limits.x, context_width_limits.y)
	%Context.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
	%HazardPhoto.custom_minimum_size.y = clampf(layout_size.y * photo_height_ratio, photo_height_limits.x, photo_height_limits.y)
	for field in [%HazardFieldPanel, %PossibleHarmFieldPanel, %ExistingControlFieldPanel,
			%LikelihoodFieldPanel, %SeverityFieldPanel, %ControlExistingFieldPanel, %MeasureFieldPanel]:
		field.set_stacked(narrow or _compact)
	%Title.theme_type_variation = &"CompactWorksheetTitle" if _compact else &"WorksheetTitle"
	for i in _tabs.size():
		_tabs[i].text = SHORT_SECTION_TITLES[i] if _compact else TAB_TITLES[i]
	_update_section_labels()


func update_general(presentation: Dictionary) -> void:
	%GeneralSheet.configure(_case_data, presentation)
	%GeneralSheet.refresh()
	_apply_read_only()

func show_general() -> void:
	%GeneralSheet.show()
	for control: Control in [%EmptyState, %Steps, %Scroll, %Footer]:
		control.hide()
	for tab: Button in _hazard_tabs.values():
		tab.set_pressed_no_signal(false)
		tab.z_index = 0
		tab.get_node("Join").hide()
	%GeneralTab.set_pressed_no_signal(true)
	%GeneralTab.z_index = 1
	%GeneralTab.get_node("Join").visible = size.x >= size.y

func _general_ratings_requested(id: StringName) -> void:
	hazard_requested.emit(id)
	_show_section(1)

func configure_stage(stage: String, reviewing: bool) -> void:
	read_only = reviewing or stage == "complete"
	%Title.text = "Initial assessment · Submitted" if reviewing else ("Reassessment · Submitted" if stage == "complete" else ("HIRAC worksheet" if stage == "initial" else "Reassessment"))
	_apply_read_only()

## Navigate to an incomplete answer without adding a global message row.
func show_completion_gap(field: String) -> void:
	var fields := {"hazard_option_id": _hazard_option, "possible_harm_option_id": _harm_option, "existing_control_option_id": _existing, "likelihood_id": _likelihood, "severity_id": _severity, "control_option_id": _measure}
	_show_section(1 if field in ["likelihood_id", "severity_id", "existing_control_option_id"] else (2 if field in ["control_option_id", "control_reason_id"] else 0))
	var target: Control = fields.get(field, _exposed_choices.get_child(0) if field == "exposed_group_ids" and _exposed_choices.get_child_count() > 0 else _reason_choices.get_child(0) if _reason_choices.get_child_count() > 0 else _close)
	target.grab_focus()

func _apply_read_only() -> void:
	for option in [_hazard_option, _harm_option, _existing, _control_existing, _likelihood, _severity, _measure]:
		if is_instance_valid(option): option.disabled = read_only
	for container in [_exposed_choices, _reason_choices]:
		if is_instance_valid(container):
			for choice in container.get_children():
				if choice is BaseButton: choice.disabled = read_only
	%GeneralSheet.set_read_only(read_only)
