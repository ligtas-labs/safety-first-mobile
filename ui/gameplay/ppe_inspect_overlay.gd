extends Control
## Tomb Raider-style 3D Artifact Inspect Mode for PPE items.
## Rotate any picked-up PPE model 360 degrees to locate hidden safety inspection details
## with visual proximity cues, synthesized chime audio, and Android haptic feedback.

signal closed
signal equip_toggled(piece: StringName, equipped: bool)
signal detail_discovered(piece: StringName, detail_id: String)

const ITEMS: Array[StringName] = [
	&"Helmet",
	&"Boots",
	&"Vest",
	&"Gloves",
	&"Glasses",
	&"Earplugs",
	&"Mask",
	&"Harness",
]

const LABELS := {
	&"Helmet": "Hard hat",
	&"Boots": "Safety boots",
	&"Vest": "Hi-vis vest",
	&"Gloves": "Safety gloves",
	&"Glasses": "Safety glasses",
	&"Earplugs": "Ear protection",
	&"Mask": "Respirator",
	&"Harness": "Safety harness",
}

const HOTSPOTS := {
	&"Helmet": [
		{
			"id": "crown",
			"title": "Reinforced crown & brim",
			"note": "Check the outer shell for dents, cracks, or UV chalking before entering a drop zone.",
			"dir": Vector3(0.0, 0.85, 0.52),
			"marker": Vector3(0.0, 0.11, 0.06),
		},
		{
			"id": "suspension",
			"title": "Interior suspension cradle",
			"note": "Rotate underneath to verify the harness suspension keeps clearance between skull and shell.",
			"dir": Vector3(0.0, -0.92, 0.38),
			"marker": Vector3(0.0, -0.07, 0.03),
		},
	],
	&"Gloves": [
		{
			"id": "palm",
			"title": "Dipped nitrile grip palm",
			"note": "Inspect coated palms and fingertips for punctures or tears that reduce cut and grip protection.",
			"dir": Vector3(0.0, -0.15, -0.98),
			"marker": Vector3(0.08, 0.01, -0.06),
		},
		{
			"id": "cuff",
			"title": "Snug ribbed wrist cuffs",
			"note": "Elastic knit cuffs seal around the wrist to block debris and keep gloves secure while climbing.",
			"dir": Vector3(0.0, -0.68, 0.73),
			"marker": Vector3(-0.08, -0.14, 0.05),
		},
	],
	&"Glasses": [
		{
			"id": "lens",
			"title": "Clear polycarbonate shield",
			"note": "Check the wraparound lens for scratches or fogging so sightlines stay unobstructed.",
			"dir": Vector3(0.0, 0.1, 0.99),
			"marker": Vector3(0.0, 0.01, 0.12),
		},
		{
			"id": "temples",
			"title": "Side temple arms & ear grips",
			"note": "Inspect hinges and rubberized temple tips to ensure a snug, slip-free fit.",
			"dir": Vector3(0.95, 0.05, 0.30),
			"marker": Vector3(0.18, 0.0, -0.02),
		},
	],
	&"Boots": [
		{
			"id": "toe",
			"title": "Reinforced safety toe cap",
			"note": "Protects feet against falling materials and heavy rolling loads on the deck.",
			"dir": Vector3(0.0, 0.35, 0.93),
			"marker": Vector3(0.11, -0.04, 0.14),
		},
		{
			"id": "sole",
			"title": "Slip-resistant outsole tread",
			"note": "Rotate underneath to check tread depth and puncture resistance for wet concrete and ladders.",
			"dir": Vector3(0.0, -0.96, 0.28),
			"marker": Vector3(0.11, -0.11, 0.02),
		},
	],
	&"Vest": [
		{
			"id": "front_strips",
			"title": "Front reflective bands",
			"note": "High-visibility fabric and retroreflective stripes keep you visible to crane and yard crews.",
			"dir": Vector3(0.0, 0.12, 0.99),
			"marker": Vector3(0.0, 0.02, 0.15),
		},
		{
			"id": "back_strips",
			"title": "Rear 360-degree visibility",
			"note": "Inspect the back panels so equipment operators can spot you from behind in low light or rain.",
			"dir": Vector3(0.0, 0.12, -0.99),
			"marker": Vector3(0.0, 0.04, -0.15),
		},
	],
	&"Earplugs": [
		{
			"id": "cups",
			"title": "Acoustic ear cup cushions",
			"note": "Check cup seals for cracks or hardening so noisy tools and machinery are attenuated properly.",
			"dir": Vector3(0.96, -0.1, 0.25),
			"marker": Vector3(0.19, -0.04, 0.02),
		},
		{
			"id": "band",
			"title": "Overhead tension band",
			"note": "Verify even headband tension so both ear cups seal comfortably without slipping.",
			"dir": Vector3(0.0, 0.95, 0.30),
			"marker": Vector3(0.0, 0.15, 0.02),
		},
	],
	&"Mask": [
		{
			"id": "filters",
			"title": "Dual particulate cartridges",
			"note": "Confirm both filter cartridges are seated tightly and clean before dusty masonry or facade work.",
			"dir": Vector3(0.75, 0.0, 0.66),
			"marker": Vector3(0.14, 0.0, 0.06),
		},
		{
			"id": "seal",
			"title": "Inner facepiece seal",
			"note": "Rotate to the rear rim to check that the cushion is clean and intact for an airtight seal.",
			"dir": Vector3(0.0, 0.0, -1.0),
			"marker": Vector3(0.0, 0.0, -0.11),
		},
	],
	&"Harness": [
		{
			"id": "chest",
			"title": "Chest strap & buckle",
			"note": "Keep the chest buckle centered and locked so shoulder straps cannot slip during a fall.",
			"dir": Vector3(0.0, 0.22, 0.97),
			"marker": Vector3(0.0, 0.12, 0.06),
		},
		{
			"id": "webbing",
			"title": "Load-bearing webbing & leg loops",
			"note": "Check every strap along the back and legs for fraying, cuts, or chemical damage.",
			"dir": Vector3(0.0, -0.25, -0.96),
			"marker": Vector3(0.0, -0.06, -0.06),
		},
	],
}

const DEFAULT_YAW := -24.0
const DEFAULT_PITCH := -10.0
const DEFAULT_DISTANCE := 0.92
const MIN_DISTANCE := 0.52
const MAX_DISTANCE := 1.45
const ALIGN_HINT_DOT := 0.66
const ALIGN_DISCOVER_DOT := 0.87

@onready var stage_view: SubViewportContainer = $StageView
@onready var stage: SubViewport = $StageView/Stage
@onready var camera: Camera3D = $StageView/Stage/Camera
@onready var pivot: Node3D = $StageView/Stage/Pivot
@onready var models_root: Node3D = $StageView/Stage/Pivot/Models
@onready var poi_marker: MeshInstance3D = $StageView/Stage/Pivot/PoiMarker
@onready var title_label: Label = $Hud/TopBar/TitleBox/ItemTitle
@onready var progress_label: Label = $Hud/TopBar/TitleBox/ProgressLabel
@onready var prev_button: Button = $Hud/TopBar/NavButtons/PrevButton
@onready var next_button: Button = $Hud/TopBar/NavButtons/NextButton
@onready var close_button: Button = $Hud/TopBar/NavButtons/CloseButton
@onready var reticle_ring: Panel = $Hud/CenterReticle/Ring
@onready var cue_label: Label = $Hud/CenterReticle/CueLabel
@onready var detail_title: Label = $Hud/BottomBar/CommentaryCard/TextStack/DetailTitle
@onready var detail_note: Label = $Hud/BottomBar/CommentaryCard/TextStack/DetailNote
@onready var equip_button: Button = $Hud/BottomBar/Controls/EquipButton
@onready var chime_player: AudioStreamPlayer = $ChimePlayer

var current_piece: StringName = &"Helmet"
var can_equip := true
var equipped_pieces: Dictionary = {}
var discovered_details: Dictionary = {}

var _dragging := false
var _touches: Dictionary = {}
var _prev_pinch_dist := 0.0
var _haptic_zoom_accum := 0.0
var _yaw := DEFAULT_YAW
var _pitch := DEFAULT_PITCH
var _distance := DEFAULT_DISTANCE
var _pulse_time := 0.0
var _active_detail_id := ""
var _reticle_style: StyleBoxFlat


func _ready() -> void:
	prev_button.pressed.connect(step_item.bind(-1))
	next_button.pressed.connect(step_item.bind(1))
	close_button.pressed.connect(close_inspect)
	equip_button.toggled.connect(_on_equip_toggled)
	stage_view.gui_input.connect(_on_stage_gui_input)
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_reticle_style = reticle_ring.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	reticle_ring.add_theme_stylebox_override("panel", _reticle_style)
	_setup_chime_audio()
	_apply_piece()


func open_item(piece: StringName, equipped_list: Array, allow_equip: bool) -> void:
	can_equip = allow_equip
	equipped_pieces.clear()
	for entry in equipped_list:
		equipped_pieces[StringName(entry)] = true
	current_piece = piece if ITEMS.has(piece) else &"Helmet"
	_reset_orbit()
	visible = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_apply_piece()


func close_inspect() -> void:
	if not visible:
		return
	_dragging = false
	_touches.clear()
	_prev_pinch_dist = 0.0
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	visible = false
	closed.emit()


func step_item(delta: int) -> void:
	var idx := ITEMS.find(current_piece)
	if idx < 0:
		idx = 0
	current_piece = ITEMS[posmod(idx + delta, ITEMS.size())]
	_reset_orbit()
	_apply_piece()


func adjust_zoom(delta: float) -> void:
	var prev_dist := _distance
	_distance = clampf(_distance - delta * 0.14, MIN_DISTANCE, MAX_DISTANCE)
	_haptic_zoom_accum += absf(_distance - prev_dist)
	if _haptic_zoom_accum >= 0.075:
		_haptic_zoom_accum = 0.0
		if OS.has_feature("android") or OS.has_feature("ios"):
			Input.vibrate_handheld(10)
	_apply_transform()


func set_orbit_degrees(yaw_deg: float, pitch_deg: float) -> void:
	_yaw = wrapf(yaw_deg, -180.0, 180.0)
	_pitch = clampf(pitch_deg, -75.0, 75.0)
	_apply_transform()
	_evaluate_hotspots()


func discovered_count(piece: StringName = current_piece) -> int:
	var found: Dictionary = discovered_details.get(piece, {})
	return found.size()


func total_details(piece: StringName = current_piece) -> int:
	return HOTSPOTS.get(piece, []).size()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	if poi_marker.visible:
		var pulse := 1.0 + 0.18 * sin(_pulse_time * 5.0)
		poi_marker.scale = Vector3.ONE * pulse


func _reset_orbit() -> void:
	_yaw = DEFAULT_YAW
	_pitch = DEFAULT_PITCH
	_distance = DEFAULT_DISTANCE
	_active_detail_id = ""


func _apply_piece() -> void:
	if not is_node_ready():
		return
	for child in models_root.get_children():
		child.visible = child.name == String(current_piece)
	title_label.text = LABELS.get(current_piece, str(current_piece))
	equip_button.visible = can_equip
	var is_worn := bool(equipped_pieces.get(current_piece, false))
	equip_button.set_pressed_no_signal(is_worn)
	equip_button.text = "Equipped" if is_worn else "Equip PPE"
	_active_detail_id = ""
	_apply_transform()
	_refresh_progress_and_default_copy()
	_evaluate_hotspots()


func _apply_transform() -> void:
	if not is_node_ready():
		return
	pivot.rotation_degrees = Vector3(_pitch, _yaw, 0.0)
	camera.position = Vector3(0.0, 0.02, _distance)


func _on_stage_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_prev_pinch_dist = 0.0
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _prev_pinch_dist > 1.0:
				var delta_px: float = dist - _prev_pinch_dist
				adjust_zoom(delta_px * 0.015)
			_prev_pinch_dist = dist
		else:
			_rotate_by(sd.relative)
		accept_event()
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		adjust_zoom((mg.factor - 1.0) * 6.0)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			adjust_zoom(1.0)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust_zoom(-1.0)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_rotate_by(mm.relative)
		accept_event()


func _rotate_by(delta: Vector2) -> void:
	# Frame-rate-independent pixel-delta orbit so inspection never spins wildly at high FPS.
	_yaw = wrapf(_yaw + delta.x * 0.55, -180.0, 180.0)
	_pitch = clampf(_pitch + delta.y * 0.48, -75.0, 75.0)
	_apply_transform()
	_evaluate_hotspots()


func _evaluate_hotspots() -> void:
	var list: Array = HOTSPOTS.get(current_piece, [])
	if list.is_empty():
		poi_marker.visible = false
		return
	var found: Dictionary = discovered_details.get(current_piece, {})
	var best_spot: Dictionary = {}
	var best_dot := -2.0
	var next_unfound: Dictionary = {}
	var best_unfound_dot := -2.0
	var rot_basis := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))

	for spot in list:
		var world_dir: Vector3 = (rot_basis * (spot.dir as Vector3).normalized()).normalized()
		var alignment := world_dir.dot(Vector3.BACK)
		if alignment > best_dot:
			best_dot = alignment
			best_spot = spot
		if not found.has(spot.id) and alignment > best_unfound_dot:
			best_unfound_dot = alignment
			next_unfound = spot

	# Place the 3D glint beacon on the closest undiscovered point (or hide once all found).
	if not next_unfound.is_empty():
		poi_marker.visible = true
		poi_marker.position = next_unfound.marker
	else:
		poi_marker.visible = false

	# Check lock-on discovery!
	if not best_spot.is_empty() and best_dot >= ALIGN_DISCOVER_DOT:
		var newly_found := not found.has(best_spot.id)
		if newly_found:
			if not discovered_details.has(current_piece):
				discovered_details[current_piece] = {}
			discovered_details[current_piece][best_spot.id] = true
			_play_chime()
			if OS.has_feature("android") or OS.has_feature("ios"):
				Input.vibrate_handheld(40)
			detail_discovered.emit(current_piece, str(best_spot.id))
		_active_detail_id = str(best_spot.id)
		detail_title.text = "Detail inspected: " + str(best_spot.title)
		detail_note.text = str(best_spot.note)
		_set_reticle_state("locked")
		cue_label.text = str(best_spot.title)
		_refresh_progress_label()
		return

	if not next_unfound.is_empty() and best_unfound_dot >= ALIGN_HINT_DOT:
		_set_reticle_state("warm")
		cue_label.text = "Keep rotating — detail nearby"
	else:
		_set_reticle_state("idle")
		cue_label.text = "Drag to rotate · Pinch to zoom"


func _refresh_progress_and_default_copy() -> void:
	_refresh_progress_label()
	if _active_detail_id.is_empty():
		var count := discovered_count()
		var total := total_details()
		if count >= total and total > 0:
			detail_title.text = "Inspection complete"
			detail_note.text = "All safety details verified. Rotate anytime to review markings."
		else:
			detail_title.text = "Inspect " + LABELS.get(current_piece, str(current_piece))
			detail_note.text = "Drag to rotate 360° and locate hidden safety inspection points."


func _refresh_progress_label() -> void:
	var count := discovered_count()
	var total := total_details()
	if count >= total and total > 0:
		progress_label.text = "%d / %d details inspected" % [count, total]
		progress_label.add_theme_color_override("font_color", Color(0.42, 0.94, 0.62, 1))
	else:
		progress_label.text = "%d / %d details found" % [count, total]
		progress_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34, 1))


func _set_reticle_state(state: String) -> void:
	if _reticle_style == null:
		return
	match state:
		"locked":
			_reticle_style.border_color = Color(0.42, 0.94, 0.62, 0.95)
			cue_label.add_theme_color_override("font_color", Color(0.42, 0.94, 0.62, 1))
		"warm":
			_reticle_style.border_color = Color(1.0, 0.78, 0.24, 0.95)
			cue_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36, 1))
		_:
			_reticle_style.border_color = Color(0.75, 0.87, 0.95, 0.35)
			cue_label.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94, 0.85))


func _on_equip_toggled(pressed: bool) -> void:
	if not can_equip:
		return
	equipped_pieces[current_piece] = pressed
	equip_button.text = "Equipped" if pressed else "Equip PPE"
	equip_toggled.emit(current_piece, pressed)


func _setup_chime_audio() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.28
	chime_player.stream = gen


func _play_chime() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if chime_player == null or chime_player.stream == null:
		return
	chime_player.play()
	var pb := chime_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var rate := 22050.0
	var total_frames := mini(pb.get_frames_available(), int(rate * 0.22))
	for i in total_frames:
		var t := float(i) / rate
		var env := exp(-t * 14.0)
		var freq := 880.0 if t < 0.085 else 1318.5
		var s := sin(TAU * freq * t) * 0.22 * env
		pb.push_frame(Vector2(s, s))
