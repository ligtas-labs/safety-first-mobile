extends Control

@onready var gear := $Layout/Fitting/Gear
@onready var preview := $Layout/Fitting/Preview
@onready var inspect_bar := $Layout/InspectBar/Row


func selection() -> Array:
	var chosen := []
	for option in gear.get_children():
		if option.button_pressed:
			chosen.append(str(option.name))
	return chosen


func refresh_badge(required: Array[String]) -> void:
	var badge := get_node_or_null("Layout/TopBar/Row/EquippedBadge") as Label
	if badge == null:
		return
	var req_done := 0
	for req_id in required:
		var btn := gear.get_node_or_null(str(req_id)) as Button
		if btn != null and btn.button_pressed:
			req_done += 1
	var req_total: int = required.size()
	if req_done >= req_total:
		badge.text = "Ready   %d / %d" % [req_done, req_total]
		badge.add_theme_color_override("font_color", Color(0.34, 0.94, 0.62, 1.0))
	else:
		badge.text = "Required   %d / %d" % [req_done, req_total]
		badge.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34, 1.0))


func refresh_preview(piece: StringName, closeup: bool, entered: bool, required: Array[String]) -> void:
	var controls_bar := inspect_bar.get_node("Controls")
	controls_bar.get_node("ModeToggle").text = "Full avatar" if closeup else "Close-up view"
	controls_bar.get_node("PrevItem").visible = closeup
	controls_bar.get_node("NextItem").visible = closeup
	var toggle_btn := controls_bar.get_node("ToggleEquip") as Button
	toggle_btn.visible = closeup
	toggle_btn.disabled = entered
	var gear_btn := gear.get_node_or_null(String(piece)) as Button
	var is_on: bool = gear_btn != null and gear_btn.button_pressed
	var item_label: String = str(preview.LABELS.get(piece, String(piece)))
	toggle_btn.set_pressed_no_signal(is_on)
	toggle_btn.text = ("✓ %s" % item_label) if is_on else ("Equip %s" % item_label)
	inspect_bar.get_node("Caption").text = preview.caption_text()
	refresh_badge(required)
	if gear != null and "show_lines" in gear:
		gear.show_lines = not closeup
		gear.queue_redraw()
