extends "res://systems/simulation/hirac_bridge.gd"

signal leave(action: String, previous: Dictionary)

const LEVEL = preload("res://content/cases/work_at_height/work_at_height.tres")
const Generator = preload("res://systems/simulation/hazard_generator.gd")
const Changes = preload("res://systems/simulation/changing_hazards.gd")
const PhotoStore = preload("res://systems/assessment/photo_store.gd")
const ObjectPoolClass = preload("res://systems/simulation/object_pool.gd")
const TaskManagerClass = preload("res://systems/simulation/task_manager.gd")
const HazardManagerClass = preload("res://systems/simulation/hazard_manager.gd")
const EventsManagerClass = preload("res://systems/simulation/events_manager.gd")
const CinematicManagerClass = preload("res://systems/simulation/cinematic_camera_manager.gd")
const EquippableManagerClass = preload("res://systems/simulation/equippable_manager.gd")
const ConditionsManagerClass = preload("res://systems/simulation/conditions_manager.gd")
const SiteDocumentClass = preload("res://systems/simulation/site_document.gd")
const SlipperyPuddleScene = preload("res://content/shared/hazards/weather/slippery_puddle.tscn")
const WetWiringScene = preload("res://content/shared/hazards/weather/wet_wiring_spark.tscn")
const FireSourceScene = preload("res://content/shared/hazards/weather/fire_source.tscn")
const QuakeDebrisScene = preload("res://content/shared/hazards/weather/quake_debris.tscn")
const TaskGuideScene = preload("res://content/shared/construction/task_guide_3d.tscn")
const Matrix = preload("res://content/cases/hot_work/hot_work_case.gd").DATA.risk_matrix
const LADDER := preload("res://content/cases/work_at_height/textures/ladder.jpg")
const GLOVES := preload("res://content/shared/construction/grip.tres")
const LOG_TEX := preload("res://content/cases/work_at_height/textures/log.png")
const PLATE := preload("res://content/cases/work_at_height/textures/plate.png")
const PERMIT_TEX := preload("res://content/cases/work_at_height/textures/permit.png")
const REPLACEMENT := preload("res://content/cases/work_at_height/textures/replacement.png")

const LADDERS := [
	{"bottom": Vector3(5.70, 4.21, -7.0), "lip": Vector3(5.70, 7.41, -7.0), "top": Vector3(7.05, 7.41, -7.0)},
	{"bottom": Vector3(7.45, 7.41, -5.8), "lip": Vector3(7.45, 10.61, -5.8), "top": Vector3(8.85, 10.61, -5.8)},
	{"bottom": Vector3(9.05, 10.61, -7.0), "lip": Vector3(9.05, 13.81, -7.0), "top": Vector3(10.55, 13.81, -7.0)},
]

@onready var ppe_station := $Practice/PpeStation
@onready var gear := $Practice/PpeStation/Layout/Fitting/Gear
@onready var preview := $Practice/PpeStation/Layout/Fitting/Preview
@onready var fitting := $Practice/PpeStation/Layout/Fitting/Preview/Stage
@onready var inspect_bar := $Practice/PpeStation/Layout/InspectBar/Row
@onready var ppe_inspect := $Practice/PpeInspect
@onready var tpass_minigame := $Practice/TpassMinigame
@onready var event_banner := $Practice/EventBanner
@onready var cinematic_bar := $Practice/CinematicBar
@onready var document_folder := $Practice/DocumentFolder
@onready var held_extinguisher := $Player/Camera3D/HeldExtinguisher
var climb_up := false
var active_ladder_index := 0
var _inspect_return_mode := ""
var object_pool: ObjectPool
var task_manager: TaskManager
var hazard_manager: HazardManager
var events_manager: EventsManager
var cinematic_manager: CinematicCameraManager
var equippable_manager: EquippableManager
var conditions_manager: ConditionsManager
var case_documents: Array[SiteDocument] = []
var show_npc_paths := false
var _ui_tick := 0.0
var _quake_rng := RandomNumberGenerator.new()
var _shake_bases: Dictionary = {}
var _props_shaken := false
var _facade_wobble_t := 0.0

var repository
var run: Dictionary
var mode := ""
var checkpoint_time := 0.0
var pending: Dictionary
@onready var body = $Practice/Shade/Card/Body


var previous_scale_mode: Window.ContentScaleMode


@onready var folder_tabs := $Practice/Menu/Center/Shell/FolderTabs
@onready var menu := $Practice/Menu/Center/Shell/Card/Stack
@onready var conditions := $Practice/Menu/Center/Shell/Card/Stack/Conditions
@onready var settings_panel := $Practice/Menu/Center/Shell/Card/Stack/Settings
@onready var progress_panel := $Practice/Menu/Center/Shell/Card/Stack/Progress
@onready var exit_confirm := $Practice/Menu/Center/Shell/Card/Stack/ExitConfirm
@onready var guide_panel := $Practice/GuidePanel
@onready var guide_toggle: Button = $Practice/GuidePanel/Stack/HeaderRow/Toggle
@onready var guide_body: VBoxContainer = $Practice/GuidePanel/Stack/Body
@onready var objective_label: Label = $Practice/GuidePanel/Stack/Body/Paper/PaperStack/Objective
@onready var sign_overlay: ColorRect = $Practice/SignOverlay
@onready var sign_image: TextureRect = $Practice/SignOverlay/Center/SignHolder/SignImage
@onready var dev_debugger := $Practice/DevDebugger
var task_guide: Node3D
var guide_expanded := true
var development_mode: bool = OS.is_debug_build()
var drill := ""
var inspection_pose: Transform3D
var inspection_pitch: float
var crew_held := false


func _bind_menu() -> void:
	folder_tabs.get_node("MenuTab").pressed.connect(_show_pause)
	folder_tabs.get_node("SettingsTab").pressed.connect(_show_settings)
	folder_tabs.get_node("ProgressTab").pressed.connect(_show_progress)
	menu.get_node("Main/Resume").pressed.connect(_action.bind(0))
	menu.get_node("Main/Exit").pressed.connect(_action.bind(1))
	exit_confirm.get_node("Actions/Confirm").pressed.connect(_action.bind(0))
	exit_confirm.get_node("Actions/Cancel").pressed.connect(_action.bind(1))
	conditions.get_node("Back").pressed.connect(func(): _action(0))
	guide_toggle.toggled.connect(_set_guide_expanded)
	$Practice/Menu.gui_input.connect(_on_menu_backdrop_input)
	sign_overlay.gui_input.connect(_on_sign_overlay_input)
	$Practice/SignOverlay/Center/SignHolder/CloseSign.pressed.connect(func(): _action(0))
	conditions.get_node("Freeze").toggled.connect(func(held: bool):
		crew_held = held
		conditions.get_node("Freeze").text = "Crew paused · Tap to resume" if held else "Crew moving · Tap to pause"
		dev_debugger.set_crew_frozen(held)
	)
	for button in conditions.get_node("Drills").get_children():
		button.pressed.connect(_start_drill.bind(str(button.name)))
	_bind_debugger()
	set_development_mode(development_mode)


func _set_guide_expanded(expanded: bool) -> void:
	guide_expanded = expanded
	guide_body.visible = expanded
	_refresh_guide_header()


func _refresh_guide_header() -> void:
	if task_manager != null:
		guide_toggle.text = task_manager.header_text(run, guide_expanded, drill)
		return
	var arrow := "▾" if guide_expanded else "▸"
	if not drill.is_empty():
		guide_toggle.text = "%s  %s drill" % [arrow, drill]
	elif not run.get("entered", false):
		guide_toggle.text = "%s  Check-in guide" % arrow
	else:
		guide_toggle.text = "%s  Tasks · %d of 3" % [arrow, run.get("records", []).size()]


func set_development_mode(enabled: bool) -> void:
	development_mode = enabled
	if not is_node_ready():
		return
	dev_debugger.visible = enabled
	if not enabled:
		dev_debugger.set_popup_open(false)
		if mode == "conditions":
			_show_pause()


func _sync_folder_tabs(active_name: String) -> void:
	for tab in folder_tabs.get_children():
		if tab is Button:
			tab.set_pressed_no_signal(tab.name == active_name)


func _bind_debugger() -> void:
	dev_debugger.state_provider = _debug_snapshot
	dev_debugger.popup_toggled.connect(_on_debugger_popup_toggled)
	dev_debugger.action_requested.connect(_on_debugger_action)
	dev_debugger.set_crew_frozen(crew_held)


func _debug_snapshot() -> Dictionary:
	var pos: Vector3 = _player.position if _player != null else Vector3.ZERO
	var count := 0
	for key in run.get("photos", {}):
		if str(key).begins_with(str(run.get("state", "initial")) + "/"):
			count += 1
	var ppe_list: Array = run.get("ppe", [])
	return {
		"stage": run.get("state", "initial"),
		"entered": run.get("entered", false),
		"weather": run.get("weather", "afternoon"),
		"records": "%d/3" % run.get("records", []).size(),
		"photos": str(count),
		"ppe": ", ".join(ppe_list) if not ppe_list.is_empty() else "None",
		"pos": "(%.1f, %.1f, %.1f)" % [pos.x, pos.y, pos.z],
		"crew_held": crew_held,
	}


func _on_debugger_popup_toggled(open: bool) -> void:
	if _player == null:
		return
	if open:
		if mode == "":
			_player.set_input_enabled(false)
	else:
		if mode == "" and not _worksheet.visible and not _assessment.visible and not climbing:
			_player.set_input_enabled(true)


func _on_debugger_action(action: StringName) -> void:
	if not development_mode:
		return
	match action:
		&"conditions":
			if mode == "":
				pause_game()
			_show_conditions()
		&"ppe":
			_open_locker()
		&"equip_required":
			var chosen: Array = run.ppe.duplicate()
			for item in LEVEL.required_ppe:
				if not chosen.has(item):
					chosen.append(item)
			run.ppe = chosen
			run.entered = true
			_apply_world()
			_save()
		&"toggle_freeze":
			crew_held = not crew_held
			conditions.get_node("Freeze").set_pressed_no_signal(crew_held)
			conditions.get_node("Freeze").text = "Crew paused · Tap to resume" if crew_held else "Crew moving · Tap to pause"
			dev_debugger.set_crew_frozen(crew_held)
			_hold_crew(crew_held)
		&"trigger_fire":
			if events_manager != null:
				dev_debugger.set_popup_open(false)
				run.entered = true
				run["office_briefed"] = true
				_apply_world()
				events_manager.resolve_event()
				events_manager.trigger_event("fire", true)
		&"trigger_quake":
			if events_manager != null:
				dev_debugger.set_popup_open(false)
				run.entered = true
				run["office_briefed"] = true
				_apply_world()
				events_manager.resolve_event()
				events_manager.trigger_event("earthquake", true)
		&"toggle_paths":
			_set_npc_paths_visible(not show_npc_paths)
		&"pause":
			pause_game()


func _set_npc_paths_visible(enabled: bool) -> void:
	show_npc_paths = enabled
	var paths_root := $Site.get_node_or_null("NpcPaths")
	if paths_root != null:
		for child in paths_root.get_children():
			if child.has_method("set_debug_visible"):
				child.set_debug_visible(enabled)
	if dev_debugger != null and dev_debugger.has_method("set_paths_visible"):
		dev_debugger.set_paths_visible(enabled)


func _hold_crew(held: bool) -> void:
	for actor in $Site.get_children() + response.get_children():
		if actor.has_node("Walker") or actor.has_method("apply_uniform"):
			# Keep the capsule solid while the animation and patrol are paused.
			actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
			actor.process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT


func _on_menu_backdrop_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var shell: Control = $Practice/Menu/Center/Shell
	if shell.get_global_rect().has_point(event.global_position):
		return
	if mode == "exit":
		_show_pause()
	elif mode in ["pause", "settings", "progress", "conditions"]:
		_action(0)


func _on_sign_overlay_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var img_rect: Rect2 = sign_image.get_global_rect()
	if not img_rect.has_point(event.global_position):
		_action(0)


func _show_pause() -> void:
	_dialog("pause", "", "", [])
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.show()
	_sync_folder_tabs("MenuTab")
	menu.get_node("Top/Heading").text = "Menu"
	menu.get_node("Main").show()
	menu.get_node("Main/SummaryCard/Summary").text = "%s · %d of 3 records · %s" % [
		("Inspection" if run.state == "initial" else "Reassessment") if run.entered else "Check-In", run.records.size(), run.weather.capitalize()]
	conditions.hide()
	settings_panel.hide()
	progress_panel.hide()
	exit_confirm.hide()


func _show_settings() -> void:
	mode = "settings"
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.show()
	_sync_folder_tabs("SettingsTab")
	menu.get_node("Top/Heading").text = "Settings"
	menu.get_node("Main").hide()
	conditions.hide()
	progress_panel.hide()
	exit_confirm.hide()
	settings_panel.show()
	settings_panel.get_node("Controls").refresh()


func _show_progress() -> void:
	mode = "progress"
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.show()
	_sync_folder_tabs("ProgressTab")
	menu.get_node("Top/Heading").text = "Case Progress"
	menu.get_node("Main").hide()
	conditions.hide()
	settings_panel.hide()
	exit_confirm.hide()
	progress_panel.show()
	_refresh_progress_panel()


func _refresh_progress_panel() -> void:
	var changed: bool = run.get("state", "initial") == "reassessment"
	var stage_label := "Check-In"
	if run.get("entered", false):
		if run.get("state", "initial") == "complete":
			stage_label = "Complete"
		elif changed:
			stage_label = "Reassessment"
		else:
			stage_label = "Initial Inspection"
	var weather_label := str(run.get("weather", "afternoon")).capitalize()
	progress_panel.get_node("Metrics/StageTile/Box/StageValue").text = stage_label
	progress_panel.get_node("Metrics/StageTile/Box/WeatherValue").text = "%s · %s" % [
		weather_label, "Site entry cleared" if run.get("entered", false) else "At visitor gate"]

	var photo_count := 0
	var prefix := str(run.get("state", "initial")) + "/"
	for key in run.get("photos", {}):
		if str(key).begins_with(prefix):
			photo_count += 1
	var total_hazards: int = _total_stage_hazards()
	var identified_count := 0
	if _attempt != null and _attempt.active != null:
		var state: Dictionary = _attempt.active.priority_state()
		identified_count = state.get("identified", []).size()
	progress_panel.get_node("Metrics/HazardsTile/Box/HazardsValue").text = "%d of %d photographed" % [photo_count, total_hazards]
	progress_panel.get_node("Metrics/HazardsTile/Box/HiracValue").text = "HIRAC: %d of %d identified" % [identified_count, total_hazards]

	var total_milestones: int = 1 + 3 + maxi(total_hazards, 1)
	var done_milestones: int = (1 if run.get("entered", false) else 0) + mini(run.get("records", []).size(), 3) + mini(photo_count, total_hazards)
	var pct := roundi(100.0 * float(done_milestones) / float(total_milestones))
	progress_panel.get_node("ProgressCard/BarStack/Row/Percent").text = "%d%%" % pct
	progress_panel.get_node("ProgressCard/BarStack/OverallBar").value = float(pct)

	var record_lines := PackedStringArray()
	var record_defs := [
		["log", "Office daily log"],
		["plate", "Unit compliance tag"],
		["permit", "Work-at-height permit"],
	]
	for entry in record_defs:
		var read: bool = run.get("records", []).has(entry[0])
		record_lines.append(("%s %s") % ["✓" if read else "○", entry[1]])
	progress_panel.get_node("Details/RecordsTile/Box/RecordsValue").text = "\n".join(record_lines)

	var ppe_list: Array = run.get("ppe", [])
	var ppe_names := PackedStringArray()
	for id in ppe_list:
		var btn := gear.get_node_or_null(str(id)) as Button
		ppe_names.append(btn.text if btn != null else str(id))
	progress_panel.get_node("Details/PpeTile/Box/PpeStatus").text = (
		"Cleared · %d equipped" % ppe_list.size() if run.get("entered", false) else "Required at blue locker"
	)
	progress_panel.get_node("Details/PpeTile/Box/PpeItems").text = (
		", ".join(ppe_names) if not ppe_names.is_empty() else "No gear equipped yet"
	)


func _show_exit_confirm() -> void:
	mode = "exit"
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.hide()
	menu.get_node("Top/Heading").text = "Save And Exit"
	menu.get_node("Main").hide()
	conditions.hide()
	settings_panel.hide()
	progress_panel.hide()
	exit_confirm.show()


func _show_conditions() -> void:
	if not development_mode:
		return
	mode = "conditions"
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.hide()
	menu.get_node("Top/Heading").text = "Site Conditions"
	menu.get_node("Main").hide()
	settings_panel.hide()
	progress_panel.hide()
	exit_confirm.hide()
	conditions.show()
	conditions.get_node("Hint").text = "Practice from the yard, then return to your inspection." if run.entered else "Enter the site to unlock evacuation drills."
	for button in conditions.get_node("Drills").get_children():
		button.disabled = not run.entered


# Drills use a temporary yard position. Never write it into an inspection save.
func _start_drill(kind: String) -> void:
	if not run.entered or not drill.is_empty(): return
	_set_workers_evacuating(true, kind == "Earthquake")
	if kind == "Earthquake" and OS.has_feature("android"):
		Input.vibrate_handheld(220)
	drill = kind
	inspection_pose = _player.transform
	inspection_pitch = _camera.rotation.x
	_player.position = Vector3(-3.6, 1.02, 6.7)
	_player.rotation.y = 2.66
	_player.velocity = Vector3.ZERO
	_controls.inspection_enabled = false
	_controls.inspect_button.hide()
	_camera.rotation.x = 0.0
	if kind == "Fire":
		_dialog("response", "Fire drill", "Smoke is reported by the equipment store. The marked exit route is clear. What is your first response?", ["Collect tools", "Raise alarm and exit"])
	else:
		_dialog("response", "Earthquake drill", "Shaking begins in the open yard, clear of buildings and lines. What do you do?", ["Drop and protect head", "Run indoors"])


func _evacuate() -> void:
	_hold_crew(crew_held)
	mode = ""
	$Practice/Shade.hide()
	$HUD.show()
	_player.set_input_enabled(true)
	objective_label.text = "Use a green exit. Reach the assembly point outside the west gate."
	_refresh_guide_header()


func _end_drill() -> void:
	_set_workers_evacuating(false)
	_player.transform = inspection_pose
	_player.velocity = Vector3.ZERO
	_camera.rotation.x = inspection_pitch
	drill = ""
	_controls.inspection_enabled = not _camera_layer.camera_equipped
	_controls.inspect_button.visible = _controls.inspection_enabled
	_refresh_tasks()


func _enter_tree() -> void:
	previous_scale_mode = get_window().content_scale_mode
	super()
	if OS.has_feature("android"):
		# Render once at the landscape design size on low-end phones.
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT


func _exit_tree() -> void:
	get_window().content_scale_mode = previous_scale_mode
	super()


const Response = preload("res://content/cases/work_at_height/response.tscn")
@onready var response := Response.instantiate()


func _ready() -> void:
	$Site.add_child(response)
	# Split the solid west fence into two panels around the second exit.
	var fence = $Site/Hoarding0
	fence.hide()
	fence.get_node("Collision").disabled = true
	for panel in [response.get_node("Panel0/Mesh"), response.get_node("Panel1/Mesh")]:
		panel.material_override = fence.get_node("Model").mesh.material
	$Site/Assembly.position = Vector3(-9.2,0,16.9)
	$Site/Assembly.rotation.y = 2.48
	$Site/BackWall.position.z = -17.53
	$Site/Fire.position = Vector3(-10.66, 0, 3.86)
	$Site/Fire.rotation.y = 0.3
	for index in 6:
		var barrier = $Site.get_node("Fence%d" % index)
		barrier.get_node("Model").scale.x = 0.747
		var collider = barrier.get_node("Collision")
		collider.shape = collider.shape.duplicate()
		collider.shape.size.x = 1.5
	for prop_name in ["Fence0", "Fence1", "Fence2", "Fence3", "Fence4", "Fence5", "Fire", "Drop"]:
		var prop := $Site.get_node_or_null(prop_name) as Node3D
		if prop != null:
			_shake_bases[prop_name] = prop.position
	if run.is_empty():
		run = Generator.start(LEVEL, [])
	_setup_managers()
	_bind_menu()
	for option in gear.get_children():
		option.toggled.connect(_dress.bind(option.name))
	_bind_inspector()
	for option in conditions.get_node("Options").get_children():
		option.pressed.connect(_choose_weather.bind(str(option.name).to_lower()))
	# Each attempt owns the mutable sky and paving materials.
	$Sky.environment = $Sky.environment.duplicate()
	$Site/Ground/Mesh.material_override = $Site/Ground/Mesh.mesh.material.duplicate()
	$Site/Outside/Model.material_override = $Site/Ground/Mesh.material_override
	_place_hazards()
	$Site/FloorPatrol.evacuation_path = $Site/FloorPatrol.get_path_to(response.get_node("UpperExit"))
	preview.apply_uniform(str(run.id).hash())
	for actor in $Site.get_children() + response.get_children():
		if actor.has_method("apply_uniform"):
			actor.apply_uniform(str(run.id).hash())
	_set_weather(run.get("weather","afternoon"))
	if OS.has_feature("android"):
		# Mobile 30+ FPS optimization: disable shadow casting on heavy backdrop & net meshes,
		# tighten shadow distance, and prevent per-frame sky radiance cubemap rebaking.
		for branch in [$Neighborhood, $Site/Steel, $Site/MeshScreen0, $Site/MeshScreen1, $Site/MeshScreenWest, $Site/MeshScreenEast, $Site/MeshScreenBack, $Site/MeshScreenBlockwork, $Site/City0, $Site/City1, $Site/City2, $Site/City3]:
			if branch == null:
				continue
			for mesh in branch.find_children("*", "MeshInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if branch is MeshInstance3D:
				branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		$Sun.directional_shadow_max_distance = 16.0
		if $Sky.environment != null:
			$Sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			if $Sky.environment.sky != null:
				$Sky.environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
				$Sky.environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var first := Generator.worksheet(LEVEL, run, false, Matrix)
	var second := Generator.worksheet(LEVEL, run, true, Matrix)
	for dyn_kind in run.get("dynamic_hazards", []):
		var dyn_entry := HazardManagerClass.build_event_hazard_entry(str(dyn_kind))
		var dyn_id: StringName = dyn_entry.hazard_id
		if first.hazards.all(func(h): return h.get("hazard_id") != dyn_id):
			first.hazards.append(dyn_entry)
		if second.hazards.all(func(h): return h.get("hazard_id") != dyn_id):
			second.hazards.append(dyn_entry.duplicate(true))
	_restore_captured_photos(first, "initial")
	_restore_captured_photos(second, "reassessment")
	_attempt = Attempt.new(first, second)
	_attempt.attempt_id = run.id
	_restore_sheet(_attempt.initial, run.get("initial", {}))
	if run.state != "initial":
		_attempt.complete()
		_restore_sheet(_attempt.active, run.get("reassessment", {}))
	_session = _attempt.active
	_capture_ray.target_position = Vector3(0, 0, -10)
	super()
	_player.position = run.get("position", _player.position)
	_player.rotation.y = run.get("yaw", 0.0)
	_camera.rotation.x = run.get("pitch", 0.0)
	_player.inspected.connect(_inspect_record)
	_player.contextual_interact = _try_contextual_interact
	task_guide = TaskGuideScene.instantiate()
	_player.add_child(task_guide)
	_camera_layer.get_node("Title").position.x = 124
	_camera_layer.documents_requested.connect(_open_document_folder)
	_camera_layer.extinguisher_selected.connect(_on_extinguisher_slot_toggled)
	_controls.reserved_controls.append($Practice/Pause)
	_controls.reserved_controls.append($Practice/Interact)
	_controls.reserved_controls.append(guide_panel)
	_controls.reserved_controls.append(dev_debugger.bar)
	$Practice/Interact.pressed.connect(func():
		if climbing: _end_climb(true)
		else: _interact()
	)
	$Practice/Pause.pressed.connect(pause_game)
	for button in body.get_node("Actions").get_children():
		button.pressed.connect(_action.bind(button.get_index()))
	_worksheet.priority_move_requested.connect(func(_id, _direction): _save())
	_worksheet.rating_order_requested.connect(_save)
	_worksheet.draft_changed.connect(func(_draft): _save())
	_restore_dynamic_event_hazards()
	_sync_rain_dynamic_hazards(run.get("weather", "afternoon"))
	_apply_world()
	if not _save(): return
	if not run.entered:
		var is_new_attempt: bool = not bool(run.get("intro_seen", false))
		run["intro_seen"] = true
		_save()
		if is_new_attempt and DisplayServer.get_name() != "headless":
			_play_intro_cinematic()
			return
		_dialog("brief","Visitor check-in","Choose PPE at the blue locker on the left, then visit the Site Office window to collect your compliance files & tasks.",["Continue"])
		return
	if run.state == "reassessment":
		_dialog("change", "Resume reassessment", "Site conditions changed. Review updated Site Office files and photograph the changed condition. Files remaining: %d" % (3 - run.records.size()), ["Continue"])
		return
	_dialog("brief", "Work at Height and Pre-Work Checks", "Collect Site Files at the Office window, check compliance, photograph hazards, and complete HIRAC.", ["Continue"])


func _setup_managers() -> void:
	object_pool = ObjectPoolClass.new()
	object_pool.name = "ObjectPool"
	add_child(object_pool)
	task_manager = TaskManagerClass.new()
	task_manager.name = "TaskManager"
	add_child(task_manager)
	hazard_manager = HazardManagerClass.new()
	hazard_manager.name = "HazardManager"
	add_child(hazard_manager)
	hazard_manager.setup(object_pool, $Site, SlipperyPuddleScene, FireSourceScene, QuakeDebrisScene, WetWiringScene)
	conditions_manager = ConditionsManagerClass.new()
	conditions_manager.name = "ConditionsManager"
	add_child(conditions_manager)
	for custom_cond in LEVEL.conditions:
		conditions_manager.register_preset(custom_cond)
	equippable_manager = EquippableManagerClass.new()
	equippable_manager.name = "EquippableManager"
	add_child(equippable_manager)
	equippable_manager.register_defaults()
	for custom_eq in LEVEL.equippables:
		equippable_manager.register_item(custom_eq)
	events_manager = EventsManagerClass.new()
	events_manager.name = "EventsManager"
	add_child(events_manager)
	var already_triggered: bool = bool(run.get("urgent_event_triggered", false)) or bool(run.get("urgent_event_done", false))
	events_manager.configure_for_attempt(str(run.get("id", "attempt")), already_triggered)
	events_manager.event_started.connect(_on_urgent_event_started)
	events_manager.event_stage_changed.connect(_on_urgent_event_stage_changed)
	events_manager.event_resolved.connect(_on_urgent_event_resolved)
	cinematic_manager = CinematicManagerClass.new()
	cinematic_manager.name = "CinematicCameraManager"
	add_child(cinematic_manager)
	cinematic_manager.setup(self, cinematic_bar)
	cinematic_manager.cinematic_started.connect(_on_cinematic_started)
	cinematic_manager.cinematic_finished.connect(_on_cinematic_finished)
	case_documents = _build_case_documents()
	document_folder.document_viewed.connect(_on_document_viewed)
	document_folder.closed.connect(_on_document_folder_closed)
	tpass_minigame.completed.connect(_on_tpass_completed)
	tpass_minigame.cancelled.connect(_on_tpass_cancelled)
	tpass_minigame.twist_changed.connect(func(p: float): held_extinguisher.set_twist_progress(p))
	tpass_minigame.pull_changed.connect(func(p: float): held_extinguisher.set_pull_progress(p))
	tpass_minigame.aim_changed.connect(func(xy: Vector2): held_extinguisher.set_aim_offset(xy))
	tpass_minigame.squeeze_changed.connect(func(on: bool): held_extinguisher.set_squeezing(on))
	tpass_minigame.sweep_pulse.connect(_on_tpass_sweep_pulse)


func _build_case_documents() -> Array[SiteDocument]:
	if not LEVEL.documents.is_empty():
		return LEVEL.documents.duplicate()
	var docs: Array[SiteDocument] = []
	var d1 := SiteDocumentClass.new()
	d1.record_id = "log"
	d1.doc_code = "DOC-01"
	d1.category = "SITE OFFICE FILE"
	d1.title = "Daily Induction & Site Log"
	d1.summary = "Active shift headcount, authorized ground zones, and mandatory visitor PPE."
	d1.compliance_notes = PackedStringArray([
		"Authorized shift: Facade preparation & suspended platform inspection.",
		"Mandatory PPE: Hard hat, safety boots, hi-vis vest (+ harness on cradle).",
		"Verify no unauthorized ground work under suspended drop zone.",
	])
	d1.attachment_texture = LOG_TEX
	docs.append(d1)

	var d2 := SiteDocumentClass.new()
	d2.record_id = "plate"
	d2.doc_code = "DOC-02"
	d2.category = "EQUIPMENT CERTIFICATE"
	d2.title = "Suspended Platform Unit Tag"
	d2.summary = "Registered hoist serial, safe working load (SWL 500 kg), and inspection tag."
	d2.compliance_notes = PackedStringArray([
		"Compare registered Unit ID against the physical plate by the deck cradle.",
		"Confirm guardrails, toe-boards, and tie-backs match certified specs.",
		"Report any tag mismatch or uncertified swap immediately in HIRAC.",
	])
	d2.attachment_texture = PLATE
	d2.reassessment_texture = REPLACEMENT
	d2.reassessment_note = "Replacement unit delivered on shift change — re-verify serial & load rating!"
	docs.append(d2)

	var d3 := SiteDocumentClass.new()
	d3.record_id = "permit"
	d3.doc_code = "DOC-03"
	d3.category = "PERMIT TO WORK"
	d3.title = "Work-at-Height Permit (PTW)"
	d3.summary = "Authorized elevation scope, emergency rescue plan, and simultaneous work limits."
	d3.compliance_notes = PackedStringArray([
		"Permit valid for facade work only while perimeter drop zone is barricaded.",
		"Defer work for qualified review if unresolved fall/overlap hazards exist.",
		"Emergency assembly point: Green Assembly sign outside West Gate.",
	])
	d3.attachment_texture = PERMIT_TEX
	d3.reassessment_note = "Shift handover requires fresh PTW review before authorizing work."
	docs.append(d3)
	return docs


func _open_document_folder() -> void:
	if not run.entered or not task_manager.is_office_briefed(run):
		return
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	mode = "documents"
	$Practice/Interact.hide()
	$Practice/Menu.hide()
	$Practice/Shade.hide()
	sign_overlay.hide()
	_sync_event_banner_visibility(false)
	_hold_crew(true)
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	document_folder.open_binder(case_documents, run.get("records", []), run.state == "reassessment", 0)


func _on_document_viewed(record_id: String) -> void:
	if not run.records.has(record_id):
		run.records.append(record_id)
		run.events.append({"record": record_id, "stage": run.state})
		_refresh_tasks()
		_save()


func _on_document_folder_closed() -> void:
	mode = ""
	_hold_crew(crew_held)
	_close_worksheet()


func _on_extinguisher_slot_toggled(equipped: bool) -> void:
	if equippable_manager != null and equipped:
		equippable_manager.equip(&"extinguisher")
	_set_held_extinguisher_visible(equipped and events_manager != null and events_manager.has_extinguisher)


func _sync_rain_dynamic_hazards(weather: String) -> void:
	if weather == "rainy":
		_register_dynamic_event_hazard("slippery_floor")
		_register_dynamic_event_hazard("wet_wiring")


func _sync_event_banner_visibility(allow: bool) -> void:
	if event_banner == null:
		return
	event_banner.visible = allow and not event_banner.theme_kind.is_empty()


func _open_worksheet(opener: Button) -> void:
	super(opener)
	_sync_event_banner_visibility(false)


func _open_assessment(opener: Button) -> void:
	super(opener)
	_sync_event_banner_visibility(false)


func _close_worksheet() -> void:
	super()
	_sync_event_banner_visibility(mode == "")


func _on_cinematic_started(_tag: String) -> void:
	if _player != null:
		_player.set_input_enabled(false)
		var fps_hands := _player.get_node_or_null("Camera3D/Hands") as Node3D
		if fps_hands != null:
			fps_hands.visible = false
	$HUD.hide()
	_camera_layer.hide()
	$Practice/Pause.hide()
	guide_panel.hide()
	_sync_event_banner_visibility(false)
	if dev_debugger != null:
		dev_debugger.set_popup_open(false)
		dev_debugger.visible = false


func _on_cinematic_finished(tag: String, _skipped: bool) -> void:
	if dev_debugger != null:
		dev_debugger.visible = development_mode
	if _player != null:
		var fps_hands := _player.get_node_or_null("Camera3D/Hands") as Node3D
		if fps_hands != null:
			fps_hands.visible = not _camera_layer.camera_equipped and not (held_extinguisher != null and held_extinguisher.visible)
	if tag == "intro" and not run.entered:
		_dialog("brief", "Visitor check-in", "Choose PPE at the blue locker on the left, then report to the Site Office to receive your pre-work inspection tasks.", ["Continue"])
		return
	if mode == "" and not _worksheet.visible and not _assessment.visible:
		$HUD.show()
		_camera_layer.show()
		if _player != null:
			_player.set_input_enabled(true)
		$Practice/Pause.visible = true
		guide_panel.visible = not _camera_layer.camera_equipped
		_sync_event_banner_visibility(true)


func _play_intro_cinematic() -> void:
	var shots: Array = [
		{
			"from_pos": Vector3(-5.8, 2.7, 17.6),
			"to_pos": Vector3(2.8, 2.4, 16.6),
			"look_from": Vector3(-2.7, 1.3, 13.5),
			"look_to": Vector3(-2.7, 1.3, 13.0),
			"duration": 3.0,
			"heading": "SITE BRIEFING · STEP 1 OF 3",
			"dialogue": "Welcome to the site. First, stop at the blue PPE Locker on the left to inspect and equip your required safety gear.",
		},
		{
			"from_pos": Vector3(3.5, 3.6, 10.2),
			"to_pos": Vector3(-2.5, 2.8, 7.4),
			"look_from": Vector3(-8.0, 1.4, 3.2),
			"look_to": Vector3(-8.0, 1.3, 3.6),
			"duration": 3.2,
			"heading": "SITE BRIEFING · STEP 2 OF 3",
			"dialogue": "Once cleared through the gate, visit the Site Office window to collect your Daily Log, Unit Certificate, and Work Permit.",
		},
		{
			"from_pos": Vector3(-2.8, 5.4, 6.2),
			"to_pos": Vector3(2.8, 8.2, 3.4),
			"look_from": Vector3(1.5, 5.2, -9.2),
			"look_to": Vector3(9.0, 9.2, -6.4),
			"duration": 3.4,
			"heading": "SITE BRIEFING · STEP 3 OF 3",
			"dialogue": "Use the stairs and East Observation Tower to inspect work at height, photograph every hazard, and complete your HIRAC.",
		},
	]
	cinematic_manager.play_sequence("intro", shots, _camera, "SITE BRIEFING · STEP 1 OF 3")


func _play_fire_cinematic() -> void:
	var fp: Vector3 = events_manager.FIRE_POS
	var shots: Array = [
		{
			"from_pos": fp + Vector3(3.8, 2.6, 4.4),
			"to_pos": fp + Vector3(2.2, 1.8, 3.0),
			"look_from": fp + Vector3(0.0, 0.9, 0.0),
			"look_to": fp + Vector3(0.0, 0.8, 0.0),
			"duration": 2.4,
			"heading": "EMERGENCY · FIRE ALARM",
			"dialogue": "Fire outbreak! Flammable wood planks ignited in the yard — crew is evacuating to the assembly point!",
		},
		{
			"from_pos": Vector3(-7.6, 2.4, 7.6),
			"to_pos": Vector3(-8.4, 1.9, 6.4),
			"look_from": $Site/Fire.global_position + Vector3(0.3, 1.0, 0.0),
			"look_to": $Site/Fire.global_position + Vector3(0.3, 0.9, 0.0),
			"duration": 2.0,
			"heading": "ACTION REQUIRED · T-PASS",
			"dialogue": "Grab the red fire extinguisher at the Fire Point and use T-PASS before the planks collapse!",
		},
	]
	cinematic_manager.play_sequence("fire", shots, _camera, "EMERGENCY · FIRE ALARM", "fire")


func _play_quake_cinematic() -> void:
	var shots: Array = [
		{
			"from_pos": Vector3(2.0, 2.6, 9.8),
			"to_pos": Vector3(0.5, 3.2, 7.8),
			"look_from": Vector3(0.0, 5.2, -10.5),
			"look_to": Vector3(0.0, 4.4, -10.5),
			"duration": 2.1,
			"shake": 0.09,
			"heading": "EMERGENCY · EARTHQUAKE",
			"dialogue": "Earthquake! Duck, Cover & Hold while the structure shakes and debris falls from the facade!",
		},
		{
			"from_pos": Vector3(-1.5, 2.5, 4.8),
			"to_pos": Vector3(2.4, 2.0, 6.8),
			"look_from": Vector3(-1.8, 0.4, -3.2),
			"look_to": Vector3(3.2, 0.8, 5.5),
			"duration": 2.1,
			"shake": 0.07,
			"heading": "ACTION REQUIRED · EVACUATE & INSPECT",
			"dialogue": "Evacuate to the green Assembly Point for headcount, then photograph the new fallen debris hazards.",
		},
	]
	cinematic_manager.play_sequence("earthquake", shots, _camera, "EMERGENCY · EARTHQUAKE", "earthquake")


func _register_dynamic_event_hazard(kind: String) -> void:
	var list: Array = run.get("dynamic_hazards", [])
	if not list.has(kind):
		list.append(kind)
		run["dynamic_hazards"] = list
	if _attempt != null:
		_attempt.add_dynamic_hazard(HazardManagerClass.build_event_hazard_entry(kind))


func _restore_dynamic_event_hazards() -> void:
	for kind in run.get("dynamic_hazards", []):
		var kind_str := str(kind)
		if _attempt != null:
			_attempt.add_dynamic_hazard(HazardManagerClass.build_event_hazard_entry(kind_str))
		if kind_str == "quake_debris" and hazard_manager != null:
			hazard_manager.spawn_quake_debris()
		elif kind_str == "event_fire" and hazard_manager != null and events_manager != null:
			hazard_manager.spawn_fire_at(events_manager.FIRE_POS)
			hazard_manager.extinguish_fire()


func _total_stage_hazards() -> int:
	if _attempt != null and not _attempt.current_data().is_empty():
		return _attempt.current_data().get("hazards", []).size()
	if run.get("state", "initial") == "reassessment":
		return 1
	return run.get("selection", {}).size()


func _set_workers_evacuating(evacuate: bool, duck_first: bool = false) -> void:
	var rain: bool = not evacuate and run.weather == "rainy"
	var slot_index := 0
	for actor in $Site.get_children() + response.get_children():
		if not actor.has_method("start_evacuation"):
			continue
		# Leave a centre aisle from the west gate to the player's muster point.
		var slot := Vector3([-8.95, -7.9, -6.1, -5.05][slot_index % 4], 0, 14.5 + floorf(slot_index / 4.0) * 1.1)
		if not actor.indoor:
			slot_index += 1
		if not actor.visible:
			continue
		if evacuate:
			if duck_first:
				actor.start_duck_cover(true, 4.2, slot)
			else:
				actor.start_evacuation(slot, "fire")
		elif rain:
			if actor.state not in ["rain", "sheltered"]:
				if run.entered:
					actor.start_evacuation(slot, "rain")
				else:
					# Both gates are closed during check-in.
					actor.wait_under_cover(slot)
		elif actor.state not in ["idle", "patrol"]:
			actor.stop_evacuation()


func _set_extinguisher_prop_visible(visible_state: bool) -> void:
	var ext_prop := $Site/Fire.get_node_or_null("Extinguisher") as Node3D
	if ext_prop != null:
		ext_prop.visible = visible_state


func _set_held_extinguisher_visible(visible_state: bool) -> void:
	if held_extinguisher != null:
		held_extinguisher.visible = visible_state
		if visible_state:
			held_extinguisher.reset_pose()
		else:
			held_extinguisher.set_squeezing(false)
	var hands := _player.get_node_or_null("Camera3D/Hands") as Node3D
	if hands != null:
		hands.visible = not visible_state and not _camera_layer.camera_equipped


func _on_tpass_sweep_pulse(amount: float) -> void:
	var fire_node := hazard_manager.active_fire_node()
	if fire_node != null and fire_node.has_method("apply_extinguish"):
		fire_node.apply_extinguish(amount)


func _on_urgent_event_started(kind: String, _stage: String) -> void:
	run["urgent_event_triggered"] = true
	if kind == "fire":
		_set_workers_evacuating(true, false)
		_set_extinguisher_prop_visible(true)
		hazard_manager.spawn_fire_at(events_manager.FIRE_POS)
		_register_dynamic_event_hazard("event_fire")
		task_manager.set_urgent_task(
			"fire",
			"Fire Started",
			"Grab the red fire extinguisher at the Fire Point and use T-PASS.",
			$Site/Fire.global_position,
			true
		)
		event_banner.show_event(
			"fire",
			"FIRE ALARM · FLAMMABLE PLANKS IGNITED",
			"Workers are evacuating! Grab the extinguisher at Fire Point and use T-PASS before planks collapse."
		)
		if DisplayServer.get_name() != "headless":
			_play_fire_cinematic()
	else:
		_set_workers_evacuating(true, true)
		hazard_manager.spawn_quake_debris()
		_register_dynamic_event_hazard("quake_debris")
		task_manager.set_urgent_task(
			"earthquake",
			"Earthquake Alert",
			"Duck, Cover & Hold, then evacuate to Assembly Point. Photograph new debris hazards.",
			events_manager.ASSEMBLY_POS,
			true
		)
		event_banner.show_event(
			"earthquake",
			"EARTHQUAKE ALERT · DUCK, COVER & HOLD",
			"Building shaking & rubble fell! Evacuate to Assembly Point, then photograph new debris hazards."
		)
		if DisplayServer.get_name() != "headless":
			_play_quake_cinematic()
	_refresh_tasks()
	_save()


func _on_urgent_event_stage_changed(kind: String, stage: String) -> void:
	if kind == "fire" and stage == "extinguish":
		_set_extinguisher_prop_visible(false)
		if equippable_manager != null:
			equippable_manager.unlock_item(&"extinguisher", true)
		_camera_layer.set_extinguisher_unlocked(true, true)
		_set_held_extinguisher_visible(true)
		task_manager.set_urgent_task(
			"fire",
			"Extinguish Fire (T-PASS)",
			"Approach the burning planks and tap Interact to run T-PASS.",
			events_manager.FIRE_POS,
			true
		)
		event_banner.show_event(
			"fire",
			"EXTINGUISHER READY · USE T-PASS",
			"Walk near the burning wood planks and tap Interact to twist, pull, aim, squeeze & sweep!"
		)
	elif stage == "evacuate":
		if equippable_manager != null:
			equippable_manager.lock_item(&"extinguisher")
		_camera_layer.set_extinguisher_unlocked(false)
		_set_held_extinguisher_visible(false)
		task_manager.set_urgent_task(
			kind,
			"Evacuate To Assembly",
			"Head to the green Assembly Point outside the west gate for headcount.",
			events_manager.ASSEMBLY_POS,
			true
		)
	_refresh_tasks()


func _on_urgent_event_resolved(_kind: String) -> void:
	run["urgent_event_done"] = true
	run["urgent_event_triggered"] = true
	if equippable_manager != null:
		equippable_manager.lock_item(&"extinguisher")
	_camera_layer.set_extinguisher_unlocked(false)
	_set_extinguisher_prop_visible(true)
	_set_held_extinguisher_visible(false)
	event_banner.dismiss()
	task_manager.clear_urgent_task()
	hazard_manager.extinguish_fire()
	_set_workers_evacuating(false)
	_refresh_tasks()
	_save()


func _on_tpass_completed() -> void:
	mode = ""
	_set_held_extinguisher_visible(false)
	if dev_debugger != null:
		dev_debugger.visible = development_mode
	hazard_manager.extinguish_fire()
	events_manager.complete_tpass()
	_hold_crew(crew_held)
	_close_worksheet()
	event_banner.show_event(
		"fire",
		"FIRE EXTINGUISHED",
		"Great T-PASS execution! Head to the green Assembly Point outside the west gate for headcount."
	)


func _on_tpass_cancelled() -> void:
	mode = ""
	if held_extinguisher != null:
		held_extinguisher.set_squeezing(false)
	if dev_debugger != null:
		dev_debugger.visible = development_mode
	if events_manager != null and events_manager.active_event == "fire":
		event_banner.show()
	_hold_crew(crew_held)
	_close_worksheet()


func _restore_sheet(sheet, saved: Dictionary) -> void:
	if saved.is_empty(): return
	for id in saved.identified:
		sheet.identify_hazard(id)
		sheet.update_draft(saved.drafts[id])
	if saved.manual:
		for i in saved.order.size():
			var id = saved.order[i]
			while sheet.priority_order().find(id) > i:
				sheet.move_priority(id, -1)
		sheet.manual_priority = true


func _apply_world() -> void:
	$CameraLayer/SubmitAssessment.visible = run.entered
	$CameraLayer/ItemSelector.visible = run.entered
	var briefed: bool = task_manager != null and task_manager.is_office_briefed(run)
	if equippable_manager != null:
		if briefed:
			equippable_manager.unlock_item(&"documents")
		else:
			equippable_manager.lock_item(&"documents")
	_camera_layer.set_documents_unlocked(run.entered and briefed)
	var office_hi := $Site/Office.get_node_or_null("OfficeWindow/Highlight") as Node3D
	if office_hi != null:
		office_hi.visible = run.entered and not briefed
	var office_folder := $Site/Office.get_node_or_null("OfficeWindow/FolderProp") as Node3D
	if office_folder != null:
		office_folder.visible = not briefed
	_player.set_gloves_equipped("Gloves" in run.ppe)
	$Site/Gate.visible = not run.entered
	response.get_node("WestDoor").visible = not run.entered
	response.get_node("WestDoor/Collision").disabled = run.entered
	$Site/Gate/Collision.disabled = run.entered
	var changed: bool = run.state == "reassessment"
	for item in $Site.get_children():
		if item.has_meta("variant"):
			var enabled: bool = changed and item.get_meta("variant") == run.variant
			item.visible = enabled
			item.get_node("Collision").disabled = not enabled
	if run.weather == "rainy" and drill.is_empty() and events_manager.active_event.is_empty():
		_set_workers_evacuating(false)
	_camera_layer.set_reassessment_available(changed)
	if $Site.has_node("Plate/Paper"):
		$Site/Plate/Paper.texture = REPLACEMENT if changed and run.variant == 0 else PLATE
	_refresh_tasks()


func _refresh_tasks() -> void:
	_refresh_guide_header()
	if not run.entered:
		objective_label.text = "☐ Equip PPE at blue locker\n☐ Enter site and visit Office window"
		_update_task_guide()
		return
	var count := 0
	for key in run.photos:
		if key.begins_with(run.state + "/"): count += 1
	var total: int = _total_stage_hazards()
	objective_label.text = task_manager.checklist_text(run, count, total, drill)
	_update_task_guide()


func _update_task_guide() -> void:
	if task_guide == null:
		return
	if mode != "" or climbing or _camera_layer.camera_equipped or _capture_in_progress:
		task_guide.clear_target()
		return
	if not drill.is_empty():
		task_guide.set_target(Vector3(-7.0, 0.0, 16.0))
		return
	var office_window := $Site/Office.get_node_or_null("OfficeWindow") as Node3D
	var guide_info: Dictionary = task_manager.compute_guide_target(
		run,
		_player.global_position,
		$Site/Locker.global_position,
		office_window,
		[]
	)
	if guide_info.active:
		task_guide.set_target(guide_info.target)
	else:
		task_guide.clear_target()


func _aimed_hazard_id() -> StringName:
	if not run.entered: return &""
	var id := super()
	if run.state == "reassessment" and id != &"":
		var target = _capture_ray.get_collider()
		var is_dynamic_hazard: bool = target != null and (
			target.has_meta("event_debris") or target.has_meta("event_fire") or target.has_meta("rain_hazard")
			or id in [&"quake_debris", &"event_fire", &"slippery_floor", &"wet_wiring"]
		)
		if not is_dynamic_hazard and target.get_meta("variant", -1) != run.variant:
			return &""
	return id


func _set_camera_hands(equipped: bool) -> void:
	super(equipped)
	var holding_ext: bool = _camera_layer.extinguisher_equipped and events_manager != null and events_manager.has_extinguisher
	if held_extinguisher != null:
		held_extinguisher.visible = not equipped and holding_ext
		if held_extinguisher.visible:
			$Player/Camera3D/Hands.visible = false
	_controls.inspection_enabled = not equipped
	_controls.inspect_button.visible = not equipped


func _take_photo() -> void:
	if _capture_in_progress: return
	var id := _aimed_hazard_id()
	if id != &"" and _camera_layer.camera_equipped:
		run.events.append({"photo": id, "stage": run.state})
		var key: String = str(run.state) + "/" + str(id)
		if not run.photos.has(key):
			run.photos[key] = true
	await super()
	_refresh_tasks()
	_save()


func _set_capture_chrome_visible(visible_state: bool) -> void:
	$Practice/Pause.visible = visible_state
	guide_panel.visible = visible_state and not _camera_layer.camera_equipped
	_sync_event_banner_visibility(visible_state)
	if task_guide != null and not visible_state:
		task_guide.clear_target()
	if dev_debugger != null:
		dev_debugger.visible = visible_state and development_mode


func _on_photo_captured(hazard_id: StringName, image: Image) -> void:
	var saved_path := PhotoStore.save_photo(str(run.id), str(run.state), hazard_id, image)
	if not saved_path.is_empty():
		run.photos[str(run.state) + "/" + str(hazard_id)] = saved_path


func _restore_captured_photos(target_data: Dictionary, stage: String) -> void:
	var prefix := stage + "/"
	for key in run.get("photos", {}):
		var key_str := str(key)
		if not key_str.begins_with(prefix):
			continue
		var entry = run.photos[key]
		if entry is String and not entry.is_empty():
			var tex := PhotoStore.load_photo(entry)
			if tex != null:
				_apply_captured_photo(target_data, StringName(key_str.substr(prefix.length())), tex)


func _inspect_record(target: Node) -> void:
	if not drill.is_empty(): return
	if target != null and target.has_meta("ppe_item"):
		_open_ppe_inspect(StringName(str(target.get_meta("ppe_item"))), "")
		return
	if not run.entered: return
	if target != null and target.has_meta("office_window"):
		run["office_briefed"] = true
		_apply_world()
		_save()
		_open_document_folder()
		return
	if target == null or not target.has_meta("record"):
		return
	var id: String = target.get_meta("record")
	_on_document_viewed(id)
	_apply_world()
	if target.has_node("Paper") and target.has_node("Sign"):
		$Practice/Shade/Card/Body/Sign.texture = target.get_node("Paper").texture
		_dialog("record", target.get_node("Sign").text, "", ["Close"])


func _submit_stage() -> void:
	if _assessment.mode != "confirmation" or not _assessment.visible: return
	_close_worksheet()
	if run.records.size() < 3:
		_dialog("record", "Checks outstanding", "Inspect the site log, unit plate and permit before making a decision.", ["Return"])
		return
	_dialog("decision", "May work proceed?", "Use the current records and conditions. Deferring for qualified review records a review request.", ["Proceed", "Defer for review", "Inspect more"])


func _decide(index: int) -> void:
	if not _attempt.completion_gap().is_empty(): return
	_snapshot()
	var next := Changes.decide(run, ["Proceed", "Defer for review"][index], LEVEL.changes[run.variant])
	if next.is_empty(): return
	if next.state == "reassessment":
		next.position = Vector3(0,1.02,8)
		next.yaw = 0.0
		next.pitch = 0.0
	if next.state == "complete":
		next.completed = Time.get_datetime_string_from_system(true)
		next.missed = _attempt.evidence().initial.missed
		# LIG-85 handoff: local practice only. Do not enqueue for class submission.
	if not _persist(next): return
	_finish_transition()


func _finish_transition() -> void:
	_attempt.complete()
	_session = _attempt.active
	if run.state == "reassessment":
		_player.position = run.position
		_player.rotation.y = 0
		_camera.rotation.x = 0
		_apply_world()
		_dialog("change", "Site conditions changed", "A shift update has arrived. Repeat the three checks, photograph the changed condition and reassess before your final decision.", ["Review site"])
	else:
		var missed := PackedStringArray()
		for id in _attempt.evidence().initial.missed:
			if run.selection.has(id):
				var asset = LEVEL.variants.get(run.selection[id].id)
				missed.append(asset.fields.hazard if asset else LEVEL.hazards[id].hazard)
			else:
				var fallback_name := str(id)
				for entry in _attempt.initial_data.get("hazards", []):
					if entry.get("hazard_id") == id:
						fallback_name = str(entry.get("hazard", fallback_name))
						break
				missed.append(fallback_name)
		var choices := PackedStringArray()
		for event in run.events:
			if event.has("decision"): choices.append(event.decision)
		var feedback := "Work held for qualified review." if choices[-1] != "Proceed" else "Unresolved inspection concerns remain. Review the records before authorizing work."
		_dialog("complete", "Local practice complete", "%s\n%s\nMissed: %s" % [" / ".join(choices), feedback, ", ".join(missed) if missed.size() else "None"], ["Retry", "New practice", "Modules"])


func _snapshot() -> void:
	run.position = _player.position
	run.yaw = _player.rotation.y
	run.pitch = _camera.rotation.x
	run[run.state] = _attempt.active.priority_state()


func _persist(value: Dictionary) -> bool:
	if repository != null and not repository.save(value):
		pending = value
		_dialog("error", "Save failed", "Progress is still in memory. Free storage and try again.", ["Retry save","Discard unsaved"])
		return false
	run = value
	pending = {}
	return true


func _save() -> bool:
	if not drill.is_empty(): return false
	if run.state == "complete" or not pending.is_empty() or climbing: return false
	_snapshot()
	return _persist(run)


func _process(delta: float) -> void:
	if not drill.is_empty():
		$Practice/Pause.visible = mode == ""
		guide_panel.visible = mode == ""
		_controls.inspect_button.hide()
		_update_task_guide()
		if mode == "" and _player.position.distance_to(Vector3(-7,1,16)) < 1.55:
			_dialog("muster", "Assembly point", "You reached the marked area. Report for the headcount and wait for clearance. Your inspection is saved.", ["Report and return"])
		return
	if climbing:
		$Practice/Pause.hide()
		guide_panel.hide()
		_update_task_guide()
		return
	if cinematic_manager != null and cinematic_manager.is_playing:
		# Keep earthquake wobble/props visibly shaking during the seismic cinematic!
		if events_manager != null and events_manager.quake_shake_remaining > 0.0:
			events_manager.tick(delta, false)
			_apply_quake_world_shake(delta)
		return
	if events_manager != null:
		var can_trigger: bool = mode == "" and drill.is_empty() and bool(run.get("entered", false)) \
			and task_manager.is_office_briefed(run) and not _worksheet.visible and not _assessment.visible
		var weather_ok: bool = conditions_manager == null or conditions_manager.allows_special_events(str(run.get("weather", "afternoon")))
		events_manager.tick(delta, can_trigger, weather_ok)
		if events_manager.quake_shake_remaining > 0.0:
			_apply_quake_world_shake(delta)
		elif _camera != null and (_camera.h_offset != 0.0 or _camera.v_offset != 0.0 or _props_shaken):
			_clear_quake_world_shake()
		if events_manager.active_event != "" and events_manager.event_stage == "evacuate" and mode == "":
			if _player.position.distance_to(Vector3(-7, 1, 16)) < 2.2:
				var ev_kind := events_manager.active_event
				events_manager.resolve_event()
				event_banner.show_event(
					ev_kind,
					"HEADCOUNT COMPLETE",
					"Emergency (%s) resolved and crew accounted for. Resume inspection & photograph any new event hazards." % ev_kind.capitalize(),
					5.5
				)
	_ui_tick += delta
	if _ui_tick >= 0.08:
		_ui_tick = 0.0
		_update_prompt()
		_update_task_guide()
	$Practice/Pause.visible = _camera_layer.visible and not _capture_in_progress
	guide_panel.visible = $Practice/Pause.visible and not _camera_layer.camera_equipped
	if not $Practice/Pause.visible: return
	checkpoint_time += delta
	if checkpoint_time > 5:
		checkpoint_time = 0
		_save()


func _apply_quake_world_shake(delta: float) -> void:
	_facade_wobble_t += delta
	var ratio := clampf(events_manager.quake_shake_remaining / 3.6, 0.12, 1.0)
	var intensity := ratio * 0.045
	if _camera != null:
		_camera.h_offset = _quake_rng.randf_range(-intensity, intensity)
		_camera.v_offset = _quake_rng.randf_range(-intensity, intensity)
	_props_shaken = true
	var facade := $Site.get_node_or_null("Facade") as Node3D
	if facade != null:
		facade.rotation_degrees.z = sin(_facade_wobble_t * 28.0) * 0.85 * ratio
	for prop_name in _shake_bases:
		var prop := $Site.get_node_or_null(str(prop_name)) as Node3D
		if prop != null:
			var base_pos: Vector3 = _shake_bases[prop_name]
			prop.position = base_pos + Vector3(
				_quake_rng.randf_range(-intensity * 1.5, intensity * 1.5),
				0.0,
				_quake_rng.randf_range(-intensity * 1.5, intensity * 1.5)
			)


func _clear_quake_world_shake() -> void:
	if _camera != null:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
	_props_shaken = false
	var facade := $Site.get_node_or_null("Facade") as Node3D
	if facade != null:
		facade.rotation_degrees.z = 0.0
	for prop_name in _shake_bases:
		var prop := $Site.get_node_or_null(str(prop_name)) as Node3D
		if prop != null:
			prop.position = _shake_bases[prop_name]


func _dialog(kind: String, title: String, text: String, actions: Array) -> void:
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	mode = kind
	$Practice/Interact.hide()
	$Practice/Menu.hide()
	ppe_station.hide()
	sign_overlay.hide()
	_sync_event_banner_visibility(false)
	_hold_crew(crew_held or kind != "brief")
	var picture_only := kind == "sign" or (kind == "record" and text.is_empty())
	if picture_only:
		sign_image.texture = body.get_node("Sign").texture
		_player.set_input_enabled(false)
		$HUD.hide()
		_camera_layer.hide()
		$Practice/Shade.hide()
		sign_overlay.show()
		return
	var picture := kind == "ladder"
	body.get_node("Sign").visible = picture
	body.get_node("Message").visible = not picture
	var modal_card: PanelContainer = $Practice/Shade/Card
	modal_card.custom_minimum_size = Vector2(380, 0)
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	$Practice/Shade.show()
	body.get_node("Title").text = title
	body.get_node("Message").text = text
	for button in body.get_node("Actions").get_children():
		button.visible = button.get_index() < actions.size()
		if button.visible: button.text = actions[button.get_index()]
	_center_modal_card.call_deferred()


func _center_modal_card() -> void:
	var modal_card: PanelContainer = $Practice/Shade/Card
	modal_card.size = Vector2.ZERO
	var sz: Vector2 = modal_card.get_combined_minimum_size()
	modal_card.offset_left = -sz.x * 0.5
	modal_card.offset_right = sz.x * 0.5
	modal_card.offset_top = -sz.y * 0.5
	modal_card.offset_bottom = sz.y * 0.5


func _action(index: int) -> void:
	match mode:
		"response":
			if (index == 0) != (drill == "Earthquake"):
				body.get_node("Message").text = "Stay in the open and protect your head while the ground shakes." if drill == "Earthquake" else "Do not delay for belongings. Alert the crew and use a clear exit."
				return
			if drill == "Earthquake":
				_dialog("clear", "Shaking has stopped", "The marshal has checked the route. Follow the green exit signs and report for a headcount.", ["Evacuate"])
				return
			_evacuate()
			return
		"clear":
			_evacuate()
			return
		"drill_pause":
			if index == 0:
				_evacuate()
				return
			_end_drill()
		"muster":
			_end_drill()
		"ladder":
			if index == 0:
				mode = ""
				$Practice/Shade.hide()
				$Practice/Interact.show()
				_hold_crew(crew_held)
				_begin_climb(climb_up)
				return
		"locker":
			if index == 0:
				_equip()
				return
		"complete":
			leave.emit(["retry","new","modules"][index], run)
			return
		"decision":
			if index < 2:
				_decide(index)
				return
		"error":
			if index == 1:
				leave.emit("modules", run)
				return
			var changed: bool = pending.state != run.state
			if not _persist(pending): return
			if changed:
				_finish_transition()
				return
		"pause":
			if index == 2:
				if development_mode and run.entered:
					_open_locker()
				return
			if index == 1:
				_show_exit_confirm()
				return
		"exit":
			if index == 0:
				if _save(): leave.emit("modules", run)
				return
			if index == 1:
				_show_pause()
				return
	mode = ""
	$Practice/Menu.hide()
	ppe_station.hide()
	fitting.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sign_overlay.hide()
	if dev_debugger != null:
		dev_debugger.visible = development_mode
	_hold_crew(crew_held)
	$Practice/Shade.hide()
	_close_worksheet()


func pause_game() -> void:
	if not drill.is_empty():
		_dialog("drill_pause", drill + " drill paused", "Your inspection is unchanged.", ["Resume drill", "End drill"])
		return
	if climbing: _end_climb(true)
	if _capture_in_progress or mode in ["error","complete"]: return
	if _worksheet.visible or _assessment.visible: _close_worksheet()
	if _save():
		_show_pause()


func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if mode == "":
			if _capture_in_progress: _save()
			else: pause_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if cinematic_manager != null and cinematic_manager.is_playing: cinematic_manager.skip()
		elif dev_debugger.popup_open: dev_debugger.set_popup_open(false)
		elif mode == "documents": document_folder.close_binder()
		elif mode == "ppe_inspect": ppe_inspect.close_inspect()
		elif mode == "tpass": tpass_minigame.close_btn.pressed.emit()
		elif climbing: _end_climb(true)
		elif mode in ["locker","sign","outfit","ladder"]: _action(1)
		elif mode == "complete": leave.emit("modules", run)
		elif mode in ["conditions", "settings", "progress", "exit"]: _show_pause()
		elif mode in ["response","clear"]:
			_end_drill()
			_show_pause()
		elif mode in ["drill_pause","muster"]: _action(0)
		elif mode == "pause": _action(0)
		elif mode == "decision": _action(2)
		elif mode in ["record", "brief", "change"]: _action(0)
		elif _worksheet.visible or _assessment.visible: _close_worksheet()
		else: pause_game()

@onready var signs := $Site.get_children().filter(func(item): return item.has_node("Face"))
var nearby := ""
var climbing: Tween
var climb_origin: Vector3


func _place_hazards() -> void:
	for id in run.selection:
		var pick: Dictionary = run.selection[id]
		if not LEVEL.variants.has(pick.id): continue
		var item = LEVEL.variants[pick.id].scene.instantiate()
		item.name = id
		item.position = pick.position
		$Site.add_child(item)


func _update_prompt() -> void:
	nearby = ""
	# Keep the top-center button hidden during normal gameplay so it never blocks the view;
	# route contextual interactions through the right-side Inspect / Interact button instead.
	$Practice/Interact.hide()
	if mode != "" or climbing or not _camera_layer.visible or _camera_layer.camera_equipped:
		_controls.set_action_label("Inspect", false)
		return
	var pos: Vector3 = _player.position
	var focused_record = _player.inspect_ray.get_collider() as Node
	var sign := _facing_sign()
	if run.entered and events_manager != null and events_manager.active_event == "fire":
		if events_manager.event_stage == "grab_extinguisher" and pos.distance_to($Site/Fire.global_position) < 2.6:
			nearby = "Grab extinguisher"
		elif events_manager.event_stage == "extinguish" and pos.distance_to(events_manager.FIRE_POS) < 3.4:
			nearby = "Use extinguisher (T-PASS)"
	var office_win := $Site/Office.get_node_or_null("OfficeWindow") as Node3D
	if nearby == "" and run.entered and office_win != null and (
		(focused_record != null and focused_record.has_meta("office_window"))
		or pos.distance_to(office_win.global_position) < 2.6
	):
		nearby = "Open office documents" if task_manager.is_office_briefed(run) else "Collect office documents"
	elif nearby == "" and run.entered:
		for i in LADDERS.size():
			var lad: Dictionary = LADDERS[i]
			if pos.distance_to(lad.bottom) < 1.05:
				active_ladder_index = i
				nearby = "Climb ladder"
				break
			if pos.distance_to(lad.top) < 1.05:
				active_ladder_index = i
				nearby = "Descend ladder"
				break
	if nearby == "" and run.entered and focused_record and focused_record.has_meta("ppe_item"):
		nearby = "Inspect " + str(focused_record.get_meta("ppe_label", focused_record.get_meta("ppe_item")))
	elif nearby == "" and sign:
		nearby = "Read sign"
		$Practice/Shade/Card/Body/Sign.texture = sign.get_node("Face").texture
	elif nearby == "" and not run.entered and pos.distance_to(Vector3(-2.75,1,13.55)) < 2.8:
		nearby = "Equip PPE"
	elif nearby == "" and not run.entered and pos.distance_to(Vector3(0,1,12.4)) < 2.4:
		nearby = "Find locker"
	if nearby == "":
		var aimed_ppe := focused_record != null and focused_record.has_meta("ppe_item")
		_controls.set_action_label("Inspect", aimed_ppe)
	elif nearby.begins_with("Inspect "):
		_controls.set_action_label("Inspect", true)
	else:
		_controls.set_action_label("Interact", true)


func _try_contextual_interact() -> bool:
	if nearby.is_empty():
		return false
	_interact()
	return true


func _facing_sign() -> Node3D:
	var best: Node3D
	var alignment := 0.79
	for board in signs:
		var to_face: Vector3 = board.get_node("Face").global_position - _camera.global_position
		if to_face.length_squared() > 9.0 or to_face.dot(board.global_basis.z) >= 0: continue
		var score := -_camera.global_basis.z.dot(to_face.normalized())
		if score > alignment:
			best = board
			alignment = score
	return best


func _bind_inspector() -> void:
	var controls_bar := inspect_bar.get_node("Controls")
	controls_bar.get_node("ModeToggle").pressed.connect(func():
		preview.set_closeup_mode(not preview.closeup_active)
	)
	controls_bar.get_node("ArtifactInspect").pressed.connect(func():
		_open_ppe_inspect(preview.inspected_piece, mode)
	)
	controls_bar.get_node("PrevItem").pressed.connect(preview.step_item.bind(-1))
	controls_bar.get_node("NextItem").pressed.connect(preview.step_item.bind(1))
	controls_bar.get_node("ToggleEquip").toggled.connect(_on_solo_equip_toggled)
	controls_bar.get_node("EquipAction").pressed.connect(_equip)
	controls_bar.get_node("CloseAction").pressed.connect(_action.bind(1))
	ppe_station.get_node("Layout/TopBar/Row/CloseTop").pressed.connect(_action.bind(1))
	preview.inspected_changed.connect(_refresh_inspector)
	ppe_inspect.closed.connect(_close_ppe_inspect)
	ppe_inspect.equip_toggled.connect(_on_ppe_inspect_equip_toggled)
	_refresh_inspector(preview.inspected_piece, preview.closeup_active)


func _on_solo_equip_toggled(equipped: bool) -> void:
	if run.entered:
		return
	var piece_name := String(preview.inspected_piece)
	var btn := gear.get_node_or_null(piece_name) as Button
	if btn != null and btn.button_pressed != equipped:
		btn.button_pressed = equipped
	_refresh_inspector(preview.inspected_piece, preview.closeup_active)


func _refresh_ppe_equipped_badge() -> void:
	var badge := ppe_station.get_node_or_null("Layout/TopBar/Row/EquippedBadge") as Label
	if badge == null:
		return
	var req_done := 0
	for req_id in LEVEL.required_ppe:
		var btn := gear.get_node_or_null(str(req_id)) as Button
		if btn != null and btn.button_pressed:
			req_done += 1
	var req_total: int = LEVEL.required_ppe.size()
	if req_done >= req_total:
		badge.text = "✓ Ready (%d/%d required)" % [req_done, req_total]
		badge.add_theme_color_override("font_color", Color(0.34, 0.94, 0.62, 1.0))
	else:
		badge.text = "Required: %d/%d" % [req_done, req_total]
		badge.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34, 1.0))


func _open_ppe_inspect(piece: StringName, return_mode: String = "") -> void:
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	_inspect_return_mode = return_mode
	mode = "ppe_inspect"
	$Practice/Interact.hide()
	$Practice/Shade.hide()
	$Practice/Menu.hide()
	ppe_station.hide()
	_sync_event_banner_visibility(false)
	_hold_crew(true)
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	var current_equipped: Array = []
	if return_mode == "locker":
		for option in gear.get_children():
			if option.button_pressed:
				current_equipped.append(str(option.name))
	else:
		current_equipped = run.ppe.duplicate()
	ppe_inspect.open_item(piece, current_equipped, not run.entered)


func _close_ppe_inspect() -> void:
	var back := _inspect_return_mode
	_inspect_return_mode = ""
	if back in ["locker", "outfit"]:
		_open_locker()
		return
	mode = ""
	_hold_crew(crew_held)
	_close_worksheet()


func _on_ppe_inspect_equip_toggled(piece: StringName, equipped: bool) -> void:
	if run.entered:
		return
	var piece_name := String(piece)
	var btn := gear.get_node_or_null(piece_name) as Button
	if btn != null:
		btn.button_pressed = equipped
	if equipped and not run.ppe.has(piece_name):
		run.ppe.append(piece_name)
	elif not equipped and run.ppe.has(piece_name):
		run.ppe.erase(piece_name)
	_player.set_gloves_equipped("Gloves" in run.ppe)


func _refresh_inspector(piece: StringName, closeup: bool) -> void:
	var controls_bar := inspect_bar.get_node("Controls")
	controls_bar.get_node("ModeToggle").text = "Full avatar" if closeup else "Close-up view"
	controls_bar.get_node("PrevItem").visible = closeup
	controls_bar.get_node("NextItem").visible = closeup
	var toggle_btn := controls_bar.get_node("ToggleEquip") as Button
	toggle_btn.visible = closeup
	toggle_btn.disabled = run.entered
	var gear_btn := gear.get_node_or_null(String(piece)) as Button
	var is_on: bool = gear_btn != null and gear_btn.button_pressed
	var item_label: String = str(preview.LABELS.get(piece, String(piece)))
	toggle_btn.set_pressed_no_signal(is_on)
	toggle_btn.text = ("✓ %s" % item_label) if is_on else ("☐ Equip %s" % item_label)
	inspect_bar.get_node("Caption").text = preview.caption_text()
	_refresh_ppe_equipped_badge()
	if gear != null and "show_lines" in gear:
		gear.show_lines = not closeup
		gear.queue_redraw()


func _dress(enabled: bool, piece: StringName) -> void:
	preview.set_piece_equipped(piece, enabled)
	preview.set_inspected_piece(piece)
	_refresh_ppe_equipped_badge()


func _interact() -> void:
	if nearby.begins_with("Inspect "):
		_player._inspect()
		return
	match nearby:
		"Collect office documents", "Open office documents":
			run["office_briefed"] = true
			_apply_world()
			_save()
			_open_document_folder()
		"Grab extinguisher":
			events_manager.pickup_extinguisher()
		"Use extinguisher (T-PASS)":
			mode = "tpass"
			_hold_crew(true)
			_player.set_input_enabled(false)
			$HUD.hide()
			_camera_layer.hide()
			$Practice/Shade.hide()
			event_banner.hide()
			if dev_debugger != null:
				dev_debugger.visible = false
			_set_held_extinguisher_visible(true)
			# Aim player view directly toward the real 3D burning wood planks in front of them!
			var to_fire: Vector3 = events_manager.FIRE_POS - _player.global_position
			to_fire.y = 0.0
			if to_fire.length() > 0.2:
				_player.rotation.y = atan2(-to_fire.x, -to_fire.z)
				_camera.rotation.x = -0.18
			tpass_minigame.open_minigame()
		"Read sign": _dialog("sign","Site notice","",["Close"])
		"Find locker": _dialog("record","Gate closed","Use the blue PPE locker left of the entrance.",["Close"])
		"Equip PPE":
			_open_locker()
		"Climb ladder", "Descend ladder":
			climb_up = nearby == "Climb ladder"
			$Practice/Interact.show()
			_begin_climb(climb_up)


func _open_locker() -> void:
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	for option in gear.get_children():
		option.mouse_filter = Control.MOUSE_FILTER_IGNORE if run.entered else Control.MOUSE_FILTER_STOP
		option.focus_mode = Control.FOCUS_NONE if run.entered else Control.FOCUS_ALL
		option.button_pressed = run.ppe.has(str(option.name))
	preview.set_closeup_mode(false)
	var first_item: StringName = StringName(run.ppe[0]) if not run.ppe.is_empty() else &"Helmet"
	preview.set_inspected_piece(first_item)
	mode = "outfit" if run.entered else "locker"
	$Practice/Interact.hide()
	$Practice/Menu.hide()
	$Practice/Shade.hide()
	sign_overlay.hide()
	_sync_event_banner_visibility(false)
	_hold_crew(true)
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	var controls_bar := inspect_bar.get_node("Controls")
	controls_bar.get_node("EquipAction").visible = not run.entered
	controls_bar.get_node("CloseAction").text = "Close" if run.entered else "Cancel"
	ppe_station.get_node("Layout/TopBar/Row/Title").text = "EQUIPPED PPE" if run.entered else "PPE CHECK-IN STATION"
	if dev_debugger != null:
		dev_debugger.visible = false
	ppe_station.show()
	preview.refresh_viewport()


func _equip() -> void:
	var chosen := []
	for option in gear.get_children():
		if option.button_pressed: chosen.append(str(option.name))
	var missing := PackedStringArray()
	for id in LEVEL.required_ppe:
		if not chosen.has(id): missing.append(gear.get_node(id).text)
	run.ppe = chosen
	run.events.append({"ppe":chosen,"missing":Array(missing)})
	run.entered = missing.is_empty()
	if not _save(): return
	_apply_world()
	if not run.entered:
		inspect_bar.get_node("Caption").text = "Still required: " + ", ".join(missing)
		return
	ppe_station.hide()
	fitting.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_dialog("record","Entry cleared","PPE equipped. Report to the Site Office first to receive your pre-work inspection tasks.",["Enter"])


func _begin_climb(up: bool) -> void:
	if climbing or not run.entered: return
	climb_origin = _player.position
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	$Practice/Interact.text = "Cancel climb"
	var lad: Dictionary = LADDERS[clampi(active_ladder_index, 0, LADDERS.size() - 1)]
	var bottom: Vector3 = lad.bottom
	var top: Vector3 = lad.top
	var lip: Vector3 = lad.lip
	climbing = create_tween()
	climbing.tween_property(_player,"position",bottom if up else lip,0.35)
	climbing.tween_property(_player,"position",lip if up else bottom,1.45)
	if up: climbing.tween_property(_player,"position",top,0.38)
	climbing.tween_callback(_end_climb.bind(false))


func _end_climb(cancel: bool) -> void:
	if cancel:
		climbing.kill()
		_player.position = climb_origin
	climbing = null
	_close_worksheet()
	_save()


func _choose_weather(key: String) -> void:
	_set_weather(key)
	_save()


func _set_weather(key: String) -> void:
	if conditions_manager == null:
		conditions_manager = ConditionsManagerClass.new()
	var preset := conditions_manager.apply_to_scene(
		key,
		$Sun,
		$Sky,
		$Site/Ground/Mesh.material_override as ShaderMaterial,
		$Atmosphere/Rain,
		$Atmosphere/Lights
	)
	run.weather = preset.condition_id
	response.get_node("RainShelter").visible = preset.is_rainy
	for option in conditions.get_node("Options").get_children():
		option.set_pressed_no_signal(str(option.name).to_lower() == preset.condition_id)
	if hazard_manager != null:
		hazard_manager.sync_weather(preset.condition_id)
	if drill.is_empty() and events_manager.active_event.is_empty():
		_set_workers_evacuating(false)
	if preset.is_rainy:
		_sync_rain_dynamic_hazards(preset.condition_id)
		_refresh_tasks()
