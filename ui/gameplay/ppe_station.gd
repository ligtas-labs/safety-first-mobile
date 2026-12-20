extends Control

@onready var gear := $Layout/Fitting/Gear
@onready var portrait := $Layout/Fitting/Portrait
@onready var preview := $Layout/Fitting/Preview
@onready var inspect_bar := $Layout/InspectBar/Row


const CARDS := {
	&"Helmet": ["Hard hat", "Head impacts"],
	&"Glasses": ["Glasses", "Flying chips"],
	&"Mask": ["Respirator", "Dust filtration"],
	&"Gloves": ["Gloves", "Hand protection"],
	&"Earplugs": ["Earmuffs", "Loud machinery"],
	&"Vest": ["Safety vest", "High visibility"],
	&"Harness": ["Harness", "Fall arrest"],
	&"Boots": ["Boots", "Toe protection"],
}
const MOUNTED_ICON := preload("res://ui/gameplay/icons/ppe_mounted.png")
const BAND_ICON := preload("res://ui/gameplay/icons/ppe_earplugs.png")
const Inspection = preload("res://ui/gameplay/ppe_inspect_overlay.gd")
var discovered: Dictionary = {}


func _ready() -> void:
	for option: Button in gear.get_children():
		var card: Array = CARDS[option.name]
		option.get_node("Card/Name").text = card[0]
		option.get_node("Card/Use").text = card[1]
		option.accessibility_name = "%s, %s" % card
		var idle := option.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		option.add_theme_stylebox_override("normal", idle)
	preview.item_rotated.connect(_show_detail)


func _show_detail(piece: StringName, orientation: Basis) -> void:
	for spot in Inspection.HOTSPOTS.get(piece, []):
		var direction: Vector3 = orientation * spot.dir.normalized()
		if direction.dot(Vector3.BACK) >= Inspection.ALIGN_DISCOVER_DOT:
			discovered.get_or_add(piece, {})[spot.id] = true
			if piece == &"Earplugs" and spot.id == "band" and gear.get_node("Helmet").button_pressed:
				$Layout/TopBar/Row/Subtitle.text = "Check both clips where the arms meet the helmet."
				inspect_bar.get_node("Caption").text = "Helmet mounts"
			else:
				$Layout/TopBar/Row/Subtitle.text = spot.note
				inspect_bar.get_node("Caption").text = spot.title
			return


func selection() -> Array:
	var chosen := []
	for option in gear.get_children():
		if option.button_pressed:
			chosen.append(str(option.name))
	return chosen


func refresh_badge(required: Array[String]) -> void:
	gear.get_node("Earplugs").icon = MOUNTED_ICON if gear.get_node("Helmet").button_pressed else BAND_ICON
	var badge := get_node_or_null("Layout/TopBar/Row/EquippedBadge") as Label
	if badge == null:
		return
	for option in gear.get_children():
		var needed: bool = required.has(str(option.name)) and not option.button_pressed
		var idle := option.get_theme_stylebox("normal") as StyleBoxFlat
		idle.border_color = Color("f49921") if needed else Color("c9d9ea")
		option.get_node("Card/Required").visible = needed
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
	$Layout/TopBar/Row/Subtitle.text = "Drag to rotate" if entered else "Tap to equip    Drag to rotate"
	var controls_bar := inspect_bar.get_node("Controls")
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
