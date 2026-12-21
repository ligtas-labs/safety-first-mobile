extends Control
## Bottom-center live FPS text readout and pop-up developer debugger menu.
## Shown only in development builds (OS.is_debug_build()) unless explicitly toggled.

signal popup_toggled(open: bool)
signal action_requested(action: StringName)

@onready var bar: PanelContainer = $Bar
@onready var fps_label: Label = $Bar/Row/FpsLabel
@onready var debug_button: Button = $Bar/Row/DebugButton
@onready var popup_backdrop: Control = $PopupBackdrop
@onready var popup_card: PanelContainer = $PopupBackdrop/PopupCard
@onready var stats_label: Label = $PopupBackdrop/PopupCard/Content/StatsBox/StatsLabel
@onready var freeze_button: Button = $PopupBackdrop/PopupCard/Content/Actions/ToggleFreeze
@onready var paths_button: Button = $PopupBackdrop/PopupCard/Content/Actions/TogglePaths
@onready var close_header_button: Button = $PopupBackdrop/PopupCard/Content/Header/CloseButton

var state_provider: Callable
var popup_open := false
var _elapsed := 0.0


func _ready() -> void:
	debug_button.pressed.connect(toggle_popup)
	close_header_button.pressed.connect(set_popup_open.bind(false))
	popup_backdrop.gui_input.connect(_on_backdrop_input)
	var actions := $PopupBackdrop/PopupCard/Content/Actions
	actions.get_node("OpenConditions").pressed.connect(_trigger.bind(&"conditions"))
	actions.get_node("OpenPpe").pressed.connect(_trigger.bind(&"ppe"))
	actions.get_node("EquipRequired").pressed.connect(_trigger.bind(&"equip_required"))
	actions.get_node("ToggleFreeze").pressed.connect(_trigger.bind(&"toggle_freeze"))
	actions.get_node("TriggerFire").pressed.connect(_trigger.bind(&"trigger_fire"))
	actions.get_node("TriggerQuake").pressed.connect(_trigger.bind(&"trigger_quake"))
	actions.get_node("OpenPause").pressed.connect(_trigger.bind(&"pause"))
	actions.get_node("TogglePaths").pressed.connect(_trigger.bind(&"toggle_paths"))
	_refresh_fps()
	_refresh_stats()


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _elapsed < 0.25:
		return
	_elapsed = 0.0
	_refresh_fps()
	if popup_open:
		_refresh_stats()


func toggle_popup() -> void:
	set_popup_open(not popup_open)


func set_popup_open(open: bool) -> void:
	if popup_open == open and popup_backdrop.visible == open:
		return
	popup_open = open
	popup_backdrop.visible = open
	if open:
		_refresh_fps()
		_refresh_stats()
	popup_toggled.emit(open)


func set_crew_frozen(frozen: bool) -> void:
	if freeze_button != null:
		freeze_button.text = "Resume crew" if frozen else "Freeze crew"


func set_paths_visible(shown: bool) -> void:
	if paths_button != null:
		paths_button.text = "Hide NPC paths" if shown else "Show NPC paths"


func refresh_now() -> void:
	_refresh_fps()
	_refresh_stats()


func _trigger(action: StringName) -> void:
	action_requested.emit(action)
	if action in [&"conditions", &"ppe", &"pause", &"trigger_fire", &"trigger_quake"]:
		set_popup_open(false)
	else:
		_refresh_stats()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if not popup_card.get_global_rect().has_point(event.position):
			set_popup_open(false)
	elif event is InputEventScreenTouch and event.pressed:
		if not popup_card.get_global_rect().has_point(event.position):
			set_popup_open(false)


func _refresh_fps() -> void:
	var fps := Engine.get_frames_per_second()
	fps_label.text = "%d FPS" % roundi(fps)
	if fps >= 50.0:
		fps_label.add_theme_color_override("font_color", Color(0.42, 0.94, 0.62, 1))
	elif fps >= 30.0:
		fps_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3, 1))
	else:
		fps_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42, 1))


func _refresh_stats() -> void:
	var fps := Engine.get_frames_per_second()
	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var lines := PackedStringArray([
		"FPS: %d  (%.1f ms)   |   Mem: %.1f MB" % [roundi(fps), frame_ms, mem_mb],
		"Draw calls: %d   |   Primitives: %d" % [draws, prims],
	])
	if state_provider.is_valid():
		var info: Dictionary = state_provider.call()
		if not info.is_empty():
			lines.append("Stage: %s   |   Entered: %s   |   Weather: %s" % [
				str(info.get("stage", "-")),
				"yes" if bool(info.get("entered", false)) else "no",
				str(info.get("weather", "-")),
			])
			lines.append("Records: %s   |   Photos: %s   |   PPE: %s" % [
				str(info.get("records", "0/3")),
				str(info.get("photos", "0")),
				str(info.get("ppe", "None")),
			])
			lines.append("Pos: %s   |   Crew: %s" % [
				str(info.get("pos", "-")),
				"paused" if bool(info.get("crew_held", false)) else "moving",
			])
	stats_label.text = "\n".join(lines)
