@abstract
extends "res://systems/levels/hirac_bridge.gd"
## Shared inspection scene contract. The case supplies placement, art and camera direction.

@abstract func _prepare_site() -> void
@abstract func _optimize_backdrop() -> void
@abstract func _sync_plate(changed: bool) -> void
@abstract func _place_hazards_for_case() -> void

signal leave(action: String, previous: Dictionary)
signal field_completed

const Progress = preload("res://systems/levels/case_progress.gd")
const Generator = preload("res://systems/hazards/hazard_generator.gd")
const Changes = preload("res://systems/hazards/changing_hazards.gd")
const PhotoStore = preload("res://systems/assessment/photo_store.gd")
const LadderTravel = preload("res://systems/levels/ladder_travel.gd")
const CrewResponse = preload("res://systems/events/crew_response.gd")
const SiteControls = preload("res://systems/hazards/site_controls.gd")
const SlipperyPuddleScene = preload("res://content/shared/hazards/weather/slippery_puddle.tscn")
const WetWiringScene = preload("res://content/shared/hazards/weather/wet_wiring_spark.tscn")
const FireSourceScene = preload("res://content/shared/hazards/weather/fire_source.tscn")
const QuakeDebrisScene = preload("res://content/shared/hazards/weather/quake_debris.tscn")
const Matrix = preload("res://content/cases/hot_work/hot_work_case.gd").DATA.risk_matrix

@export_group("Level Setup")
## Level configuration resource (hazards, pool, variants, PPE, documents, conditions).
@export var level_definition: LevelDefinition
## Number of active hazards selected per attempt for this level (0 uses LevelDefinition.hazard_count).
@export_range(0, 20, 1) var hazard_count: int = 0

## Enable the diagnostic overlay only in debug builds.
@export var enable_debugger := true
## Reusable per-level CinematicCameraManager node (instance res://systems/cinematics/cinematic_camera.tscn).
@export var cinematic_camera_path := NodePath("CinematicCamera")

@onready var ladders := [$Site/Ladder]

@onready var ppe_station := $Practice/PpeStation
@onready var gear := $Practice/PpeStation/Layout/Fitting/Gear
@onready var preview := $Practice/PpeStation/Layout/Fitting/Preview
@onready var fitting := $Practice/PpeStation/Layout/Fitting/Preview/Stage
@onready var inspect_bar := $Practice/PpeStation/Layout/InspectBar/Row
@onready var tpass_minigame := $Practice/TpassMinigame
@onready var event_banner := $Practice/EventBanner
@onready var cinematic_bar := $Practice/CinematicBar
@onready var document_folder := $Practice/DocumentFolder
@onready var held_extinguisher := $Player/Camera3D/HeldExtinguisher
var warming_up := false
var _intro_pending := false
var climb_up := false
var active_ladder_index := 0
@onready var object_pool: ObjectPool = $Simulation/ObjectPool
@onready var task_manager: TaskManager = $Simulation/TaskManager
@onready var hazard_manager: HazardManager = $Simulation/HazardManager
@onready var events_manager: EventsManager = $Simulation/EventsManager
@onready var cinematic_manager: CinematicCameraManager = get_node_or_null(cinematic_camera_path) as CinematicCameraManager
@onready var equippable_manager: EquippableManager = $Simulation/EquippableManager
@onready var conditions_manager: ConditionsManager = $Simulation/ConditionsManager
var case_documents: Array[SiteDocument] = []
var show_npc_paths := false
var _ui_tick := 0.0
var _quake_rng := RandomNumberGenerator.new()
var _shake_bases: Dictionary = {}
var _props_shaken := false
const PAUSE_MODES := ["pause", "settings", "progress", "conditions", "exit", "drill_pause"]
var _facade_wobble_t := 0.0

var repository
var run: Dictionary
var mode := ""
var checkpoint_time := 0.0
var pending: Dictionary
@onready var body = $Practice/Shade/Card/Body


var previous_scale_mode: Window.ContentScaleMode
var previous_world_scale: float
var quit_requested := false
var previous_disable_3d: bool


@onready var folder_tabs := $Practice/Menu/Center/Shell/FolderTabs
@onready var menu := $Practice/Menu/Center/Shell/Card/Stack
@onready var conditions := $Practice/Menu/Center/Shell/Card/Stack/Conditions
@onready var settings_panel := $Practice/Menu/Settings
@onready var progress_panel := $Practice/Menu/Center/Shell/Card/Stack/Progress
@onready var exit_confirm := $Practice/Menu/Center/Shell/Card/Stack/ExitConfirm
@onready var guide_panel := $Practice/GuidePanel
@onready var guide_toggle: Button = $Practice/GuidePanel/Stack/HeaderRow/Toggle
@onready var guide_body: VBoxContainer = $Practice/GuidePanel/Stack/Body
@onready var objective_label: Label = $Practice/GuidePanel/Stack/Body/Paper/PaperStack/Objective
@onready var sign_overlay: ColorRect = $Practice/SignOverlay
@onready var sign_image: TextureRect = $Practice/SignOverlay/Center/SignHolder/SignImage
@onready var dev_debugger := $Practice/DevDebugger
@onready var waypoint = $Practice/Waypoint
@onready var task_guide: Node3D = $Player/TaskGuide3D
var guide_expanded := true
var development_mode: bool = OS.is_debug_build()
var drill := ""
var inspection_pose: Transform3D
var inspection_pitch: float
var crew_held := false


func active_level() -> LevelDefinition:
	return level_definition


func required_ppe() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(run.get("required_ppe", active_level().required_ppe))
	return ids


func effective_hazard_count() -> int:
	return Generator.resolve_hazard_count(active_level(), hazard_count)


func _bind_menu() -> void:
	settings_panel.back.connect(_show_pause)
	settings_panel.visibility_changed.connect(func():
		$Practice/Menu/Center.visible = not settings_panel.visible
		if dev_debugger:
			dev_debugger.visible = development_mode and not settings_panel.visible
	)
	folder_tabs.get_node("MenuTab").pressed.connect(_show_pause)
	folder_tabs.get_node("SettingsTab").pressed.connect(_show_settings)
	folder_tabs.get_node("ProgressTab").pressed.connect(_show_progress)
	menu.get_node("Main/Options").pressed.connect(_show_settings)
	menu.get_node("Main/Resume").pressed.connect(_action.bind(0))
	menu.get_node("Main/Destinations/Exit").pressed.connect(_action.bind(1))
	menu.get_node("Main/Destinations/Quit").pressed.connect(_show_exit_confirm.bind(true))
	exit_confirm.get_node("Actions/Confirm").pressed.connect(_action.bind(0))
	exit_confirm.get_node("Actions/Cancel").pressed.connect(_action.bind(1))
	conditions.get_node("Back").pressed.connect(func(): _action(0))
	guide_toggle.toggled.connect(_set_guide_expanded)
	$Practice/Menu.gui_input.connect(_on_menu_backdrop_input)
	sign_overlay.gui_input.connect(_on_sign_overlay_input)
	$Practice/SignOverlay/Center/SignHolder/CloseSign.pressed.connect(func(): _action(0))
	conditions.get_node("Freeze").toggled.connect(func(held: bool):
		crew_held = held
		conditions.get_node("Freeze").text = "Resume crew" if held else "Pause crew"
		dev_debugger.set_crew_frozen(held)
	)
	for button in conditions.get_node("Drills").get_children():
		button.pressed.connect(_start_drill.bind(str(button.name)))
	if OS.is_debug_build() and enable_debugger:
		dev_debugger.get_node("LevelAdapter").attach(self)
	set_development_mode(enable_debugger and development_mode)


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
		guide_toggle.text = "%s  Tasks   %s" % [arrow, SiteRecords.progress(run)]


func set_development_mode(enabled: bool) -> void:
	enabled = enabled and OS.is_debug_build() and enable_debugger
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


func _site_actors() -> Array[Node]:
	var actors := $Site.get_children() + response.get_children()
	actors.append($Site/Office/Engineer)
	return actors


func _hold_crew(held: bool) -> void:
	var workshop := $Site.get_node_or_null("Workshop") as AudioStreamPlayer3D
	if workshop: workshop.stream_paused = held or not drill.is_empty() or not events_manager.active_event.is_empty()
	for actor in _site_actors():
		if actor.has_meta("elevated"):
			actor = actor.get_node("Observer")
		if actor.has_node("Walker") or actor.has_method("apply_uniform"):
			# Keep the capsule solid while the animation and patrol are paused.
			if actor.has_node("Work/Sound"):
				actor.get_node("Work/Sound").stream_paused = held
			actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
			if actor.get_meta("removed_by_control", false) or (actor in [$Site/YardPatrol, $Site/FloorPatrol] and not actor.visible):
				continue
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
	menu.get_node("Main/SummaryCard/Summary").text = Progress.next_task(run)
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
	settings_panel.open(run)


func _show_progress() -> void:
	mode = "progress"
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.show()
	_sync_folder_tabs("ProgressTab")
	menu.get_node("Top/Heading").text = "Case progress"
	menu.get_node("Main").hide()
	conditions.hide()
	settings_panel.hide()
	exit_confirm.hide()
	progress_panel.show()
	_refresh_progress_panel()


func _refresh_progress_panel() -> void:
	var changed: bool = run.get("state", "initial") == "reassessment"
	var stage_label := "Check-in"
	if run.get("entered", false):
		if run.get("state", "initial") == "complete":
			stage_label = "Complete"
		elif changed:
			stage_label = "Reassessment"
		else:
			stage_label = "Initial inspection"
	var weather_label := str(run.get("weather", "afternoon")).capitalize()
	progress_panel.get_node("Metrics/StageTile/Box/StageValue").text = stage_label
	progress_panel.get_node("Metrics/StageTile/Box/WeatherValue").text = "%s    %s" % [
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

	var pct := roundi(100.0 * Progress.completed(run) / (Progress.TASKS.size() - 1))
	progress_panel.get_node("ProgressCard/BarStack/Row/Percent").text = "%d%%" % pct
	progress_panel.get_node("ProgressCard/BarStack/OverallBar").value = float(pct)

	var record_lines := PackedStringArray()
	for doc in case_documents:
		var reviewed: bool = doc.record_id in run.records
		record_lines.append(("%s %s") % ["✓" if reviewed else "○", doc.title])
	progress_panel.get_node("Details/RecordsTile/Box/RecordsValue").text = "\n".join(record_lines)

	var ppe_list: Array = run.get("ppe", [])
	var ppe_names := PackedStringArray()
	for id in ppe_list:
		var btn := gear.get_node_or_null(str(id)) as Button
		ppe_names.append(btn.text if btn != null else str(id))
	progress_panel.get_node("Details/PpeTile/Box/PpeStatus").text = (
		"Cleared with %d items" % ppe_list.size() if run.get("entered", false) else "Required at blue locker"
	)
	progress_panel.get_node("Details/PpeTile/Box/PpeItems").text = (
		", ".join(ppe_names) if not ppe_names.is_empty() else "No gear equipped yet"
	)


func _show_exit_confirm(quit_app := false) -> void:
	quit_requested = quit_app
	mode = "exit"
	$Practice/Shade.hide()
	sign_overlay.hide()
	$Practice/Menu.show()
	folder_tabs.show()
	menu.get_node("Top/Heading").text = "Quit game?" if quit_app else "Return to main menu?"
	exit_confirm.get_node("Actions/Confirm").text = "Save and quit" if quit_app else "Save and return"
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


var previous_msaa: Viewport.MSAA


func _apply_graphics() -> void:
	var prefs := get_node("/root/SettingsManager")
	var sky_material := $Sky.environment.sky.sky_material as ShaderMaterial
	if sky_material:
		sky_material.set_shader_parameter("show_clouds", prefs.clouds)
	get_viewport().msaa_3d = Viewport.MSAA_2X if prefs.anti_aliasing else Viewport.MSAA_DISABLED
	var weather := conditions_manager.current_id
	var preset := conditions_manager.get_preset(weather)
	$Sun.shadow_enabled = prefs.shadows and not preset.is_rainy and not (weather == "evening" and OS.has_feature("android"))


func _enter_tree() -> void:
	previous_msaa = get_viewport().msaa_3d
	previous_scale_mode = get_window().content_scale_mode
	previous_disable_3d = get_viewport().disable_3d
	previous_world_scale = get_window().scaling_3d_scale
	super()
	if OS.has_feature("android"):
		# Keep text and controls at display resolution. Budget only the site for 390 vertical pixels.
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		var screen := DisplayServer.screen_get_size()
		get_window().scaling_3d_scale = clampf(390.0 / maxf(1.0, minf(screen.x, screen.y)), 0.25, 1.0)


func _exit_tree() -> void:
	get_viewport().msaa_3d = previous_msaa
	get_node("/root/AudioManager").leave_site()
	get_window().content_scale_mode = previous_scale_mode
	get_viewport().disable_3d = previous_disable_3d
	get_window().scaling_3d_scale = previous_world_scale
	super()


@onready var response := $Site/Response


func _ready() -> void:
	if has_node("Results/Score"):
		$Results/Score.close_requested.connect(func(): $Results/Score.hide())
		$Results/Score.retry_requested.connect(func(_independent): _action(0))
	_prepare_site()
	var review := $CameraLayer/SubmitAssessment as Button
	review.text = "Check report"
	review.tooltip_text = "Review HIRAC progress. Submit at the Site Office window."
	review.accessibility_name = "Check HIRAC report"
	if run.is_empty():
		run = Generator.start(active_level(), [], {}, effective_hazard_count())
	if run.is_empty():
		push_error("No compatible hazard selection. Review Level Setup and the required hazard groups.")
		set_process(false)
		return
	Changes.migrate(run, active_level())
	_setup_managers()
	for i in 2:
		var patrol: Node3D = [$Site/YardPatrol, $Site/FloorPatrol][i]
		if i >= run.get("patrol_count", active_level().patrol_count):
			patrol.hide()
			patrol.process_mode = Node.PROCESS_MODE_DISABLED
	_bind_menu()
	for option in gear.get_children():
		option.toggled.connect(_dress.bind(option.name))
	_bind_inspector()
	ppe_station.visibility_changed.connect(_update_site_rendering)
	document_folder.visibility_changed.connect(_update_site_rendering)
	for option in conditions.get_node("Options").get_children():
		var allowed: Array = run.get("enabled_conditions", active_level().enabled_conditions)
		option.visible = allowed.is_empty() or str(option.name).to_lower() in allowed
		option.pressed.connect(_choose_weather.bind(str(option.name).to_lower()))
	# Each attempt owns the mutable sky and paving materials.
	$Sky.environment = $Sky.environment.duplicate()
	$Site/Ground/Mesh.material_override = $Site/Ground/Mesh.mesh.material.duplicate()
	$Site/Outside/Model.material_override = $Site/Ground/Mesh.material_override
	_place_hazards_for_case()
	preview.apply_uniform(str(run.id).hash())
	ppe_station.portrait.apply_uniform(str(run.id).hash())
	for actor in _site_actors():
		if actor.has_method("apply_uniform"):
			actor.apply_uniform(str(run.id).hash())
	get_node("/root/AudioManager/Voices").setup($Player, _site_actors(), events_manager, cinematic_bar)
	_set_weather(run.get("weather","afternoon"))
	_optimize_backdrop()
	get_node("/root/SettingsManager").graphics_changed.connect(_apply_graphics)
	_apply_graphics()
	var first := Generator.worksheet(active_level(), run, false, Matrix)
	var second := Generator.worksheet(active_level(), run, true, Matrix)
	_restore_captured_photos(first, "initial")
	_restore_captured_photos(second, "reassessment")
	_attempt = Attempt.new(first, second)
	_attempt.attempt_id = run.id
	_restore_sheet(_attempt.initial, run.get("initial", {}))
	if run.state != "initial":
		if not run.has("effects"):
			var deferred: bool = run.events.any(func(entry): return entry.get("stage") == "initial" and entry.get("decision") == "Defer for review")
			SiteControls.record(active_level(), run, _attempt.initial, "initial", deferred)
		_attempt.complete()
		_restore_sheet(_attempt.active, run.get("reassessment", {}))
		if run.state == "complete":
			if not run.effects.keys().any(func(k): return str(k).begins_with("reassessment/")):
				var deferred_re: bool = run.events.any(func(entry): return entry.get("stage") == "reassessment" and entry.get("decision") == "Defer for review")
				SiteControls.record(active_level(), run, _attempt.active, "reassessment", deferred_re)
			_attempt.complete()
	_session = _attempt.active
	_capture_ray.target_position = Vector3(0, 0, -10)
	super()
	_player.position = run.get("position", _player.position)
	_player.rotation.y = run.get("yaw", 0.0)
	_camera.rotation.x = run.get("pitch", 0.0)
	_player.inspected.connect(_inspect_record)
	_player.contextual_interact = _try_contextual_interact
	task_guide.main_gate = $Site/Gate
	task_guide.west_gate = response.get_node("WestDoor")
	task_guide.upper_exit = response.get_node("UpperExit")
	_camera_layer.get_node("Title").position.x = 124
	_camera_layer.documents_requested.connect(_open_document_folder)
	_camera_layer.extinguisher_selected.connect(_on_extinguisher_slot_toggled)
	_controls.reserved_controls.append($Practice/Pause)
	_controls.reserved_controls.append($Practice/Interact)
	_controls.reserved_controls.append(guide_panel)
	_controls.hazard_book.opened.connect(guide_panel.hide)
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
	SiteControls.project($Site, object_pool, run)
	if run.state != "complete" and not _save(): return
	if not run.entered:
		var is_new_attempt: bool = not bool(run.get("intro_seen", false))
		run["intro_seen"] = true
		_save()
		if is_new_attempt and DisplayServer.get_name() != "headless":
			if warming_up:
				_intro_pending = true
			else:
				_play_intro_cinematic()
			return
		_dialog("brief","Visitor check-in","Collect your site files at the office on the right. Equip required PPE at the blue locker, then enter through the gate.",["Continue"])
		return
	if run.has("legacy_response"):
		_resume_response(run.legacy_response, run.response_stage)
		return
	if run.state == "reassessment":
		_dialog("change", "Resume reassessment", "Site conditions changed. Review updated Site Office files and photograph the changed condition. Files remaining: %d" % SiteRecords.remaining(run), ["Continue"])
		return
	if run.state == "complete":
		_dialog("complete", "Local practice complete", "This practice attempt is already submitted.", ["Start new attempt", "Modules"])
		_show_practice_score()
		return
	_dialog("brief", "Work at Height and Pre-Work Checks", "Collect Site Files at the Office window, check compliance, photograph hazards, and complete HIRAC.", ["Continue"])


func _setup_managers() -> void:
	hazard_manager.setup(object_pool, $Site, SlipperyPuddleScene, FireSourceScene, QuakeDebrisScene, WetWiringScene)
	for custom_cond in active_level().conditions:
		conditions_manager.register_preset(custom_cond)
	equippable_manager.register_defaults()
	for custom_eq in active_level().equippables:
		equippable_manager.register_item(custom_eq)
	var already_triggered: bool = bool(run.get("urgent_event_triggered", false)) or bool(run.get("urgent_event_done", false))
	events_manager.configure_for_attempt(str(run.get("id", "attempt")), already_triggered)
	events_manager.event_started.connect(_on_urgent_event_started)
	events_manager.event_stage_changed.connect(_on_urgent_event_stage_changed)
	events_manager.event_resolved.connect(_on_urgent_event_resolved)
	if cinematic_manager != null:
		cinematic_manager.setup(null, cinematic_bar)
		cinematic_manager.cinematic_started.connect(_on_cinematic_started)
		cinematic_manager.cinematic_finished.connect(_on_cinematic_finished)
	case_documents = active_level().documents.duplicate()
	if not run.has("required_records"):
		run.required_records = case_documents.map(func(doc): return doc.record_id)
	document_folder.detail_answered.connect(func(id, answer, correct):
		run.events.append({"stage":run.state, "detail":id, "answer":answer, "correct":correct})
		if not correct: _save()
	)
	document_folder.document_viewed.connect(_on_document_viewed)
	document_folder.closed.connect(_on_document_folder_closed)
	tpass_minigame.completed.connect(_on_tpass_completed)
	tpass_minigame.cancelled.connect(_on_tpass_cancelled)
	tpass_minigame.squeeze_changed.connect(func(on: bool):
		if on:
			get_node("/root/AudioManager").cue("spray")
		else:
			get_node("/root/AudioManager/spray").stop()
	)


func _update_site_rendering() -> void:
	# The opaque panels cover the site. Their item previews have independent viewports.
	if is_inside_tree():
		get_viewport().disable_3d = previous_disable_3d or ppe_station.is_visible_in_tree() or document_folder.is_visible_in_tree()


func _open_document_folder() -> void:
	if not task_manager.is_office_briefed(run):
		return
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	mode = "documents"
	dev_debugger.hide()
	$Practice/Interact.hide()
	$Practice/Menu.hide()
	$Practice/Shade.hide()
	sign_overlay.hide()
	_sync_event_banner_visibility(false)
	_hold_crew(true)
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	document_folder.configure_case(run)
	document_folder.open_binder(case_documents, run.get("records", []), run.state == "reassessment", 0)


func _on_document_viewed(record_id: String) -> void:
	if SiteRecords.review(run, record_id):
		_refresh_tasks()
		_save()


func _on_document_folder_closed() -> void:
	dev_debugger.visible = development_mode
	mode = ""
	_hold_crew(crew_held)
	_close_worksheet()


func _on_extinguisher_slot_toggled(equipped: bool) -> void:
	if equippable_manager != null and equipped:
		equippable_manager.equip(&"extinguisher")
	_set_held_extinguisher_visible(equipped and events_manager != null and events_manager.has_extinguisher)


func _sync_rain_dynamic_hazards(weather: String) -> void:
	if weather == "rainy" and (run.state == "initial" or run.event_id == "rain"):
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
	_assessment.get_node("%Submit").text = "Check report"
	_sync_event_banner_visibility(false)


func _close_worksheet() -> void:
	super()
	_refresh_tasks()
	_sync_event_banner_visibility(mode == "")


func _play_intro_cinematic() -> void:
	if cinematic_manager != null:
		cinematic_manager.play_tag("intro", _camera, Vector3.ZERO, self)


func _play_fire_cinematic() -> void:
	if cinematic_manager != null:
		cinematic_manager.play_tag("fire", _camera, events_manager.FIRE_POS, self)


func _play_quake_cinematic() -> void:
	if cinematic_manager != null:
		cinematic_manager.play_tag("earthquake", _camera, Vector3.ZERO, self)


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
		_dialog("brief", "Visitor check-in", "Collect your site files at the office on the right. Equip required PPE at the blue locker, then enter through the gate.", ["Continue"])
		return
	if mode == "" and not _worksheet.visible and not _assessment.visible:
		$HUD.show()
		_camera_layer.show()
		if _player != null:
			_player.set_input_enabled(true)
		$Practice/Pause.visible = true
		guide_panel.visible = not _controls.book_is_open and not _camera_layer.camera_equipped
		_sync_event_banner_visibility(true)


func finish_warmup() -> void:
	warming_up = false
	process_mode = Node.PROCESS_MODE_INHERIT
	if _intro_pending:
		_intro_pending = false
		_play_intro_cinematic()


func _register_dynamic_event_hazard(kind: String) -> void:
	var list: Array = run.get("dynamic_hazards", [])
	if not list.has(kind):
		list.append(kind)
		run["dynamic_hazards"] = list
	if _attempt != null:
		_attempt.add_dynamic_hazard(HazardManager.build_event_hazard_entry(kind))


func _restore_dynamic_event_hazards() -> void:
	for kind in run.get("dynamic_hazards", []):
		var kind_str := str(kind)
		if _attempt != null:
			_attempt.add_dynamic_hazard(HazardManager.build_event_hazard_entry(kind_str))
		if kind_str == "quake_debris" and hazard_manager != null:
			hazard_manager.spawn_quake_debris()
		elif kind_str == "event_fire" and run.get("urgent_event_done", true) and hazard_manager != null and events_manager != null:
			hazard_manager.spawn_fire_at(events_manager.FIRE_POS)
			hazard_manager.extinguish_fire()


func _total_stage_hazards() -> int:
	if _attempt != null and not _attempt.current_data().is_empty():
		return _attempt.current_data().get("hazards", []).size()
	if run.get("state", "initial") == "reassessment":
		return 1
	return run.get("selection", {}).size()


func _set_workers_evacuating(evacuate: bool, duck_first: bool = false) -> void:
	var workshop := $Site.get_node_or_null("Workshop") as AudioStreamPlayer3D
	if workshop: workshop.stream_paused = evacuate or run.weather == "rainy"
	CrewResponse.update(_site_actors(), run, evacuate, duck_first)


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


func _on_urgent_event_started(kind: String, stage: String) -> void:
	run["urgent_event_triggered"] = true
	run.response_stage = stage
	if kind == "fire":
		_set_workers_evacuating(true, false)
		_set_extinguisher_prop_visible(true)
		hazard_manager.spawn_fire_at(events_manager.FIRE_POS)
		get_node("/root/AudioManager").start_fire(events_manager.FIRE_POS)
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
			"Fire in the yard",
			"Collect the extinguisher at the fire point"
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
			"Earthquake",
			"After shaking stops, go to the assembly point"
		)
		if DisplayServer.get_name() != "headless":
			_play_quake_cinematic()
	_refresh_tasks()
	_save()


func _on_urgent_event_stage_changed(kind: String, stage: String) -> void:
	run.response_stage = stage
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
			"Extinguisher ready",
			"Approach the planks and tap Interact"
		)
	elif stage == "evacuate":
		if equippable_manager != null:
			equippable_manager.lock_item(&"extinguisher")
		_camera_layer.set_extinguisher_unlocked(false)
		_set_held_extinguisher_visible(false)
		task_manager.set_urgent_task(
			kind,
			"Go to the assembly point",
			"Head to the green Assembly Point outside the west gate for headcount.",
			events_manager.ASSEMBLY_POS,
			true
		)
	_refresh_tasks()
	_save()


func _on_urgent_event_resolved(kind: String) -> void:
	if kind == "earthquake":
		_clear_quake_world_shake()
	run.erase("legacy_response")
	run.response_stage = "done"
	run["urgent_event_done"] = true
	run["urgent_event_triggered"] = true
	if equippable_manager != null:
		equippable_manager.lock_item(&"extinguisher")
	_camera_layer.set_extinguisher_unlocked(false)
	_set_extinguisher_prop_visible(true)
	_set_held_extinguisher_visible(false)
	event_banner.dismiss()
	task_manager.clear_urgent_task()
	get_node("/root/AudioManager").stop_fire()
	hazard_manager.extinguish_fire()
	_set_workers_evacuating(false)
	_refresh_tasks()
	_save()


func _leave_tpass() -> void:
	_controls.movement_only = false
	_controls.inspect_button.visible = _controls.inspection_enabled
	_player.set_input_enabled(true)


func _on_tpass_completed() -> void:
	_leave_tpass()
	mode = ""
	_set_held_extinguisher_visible(false)
	if dev_debugger != null:
		dev_debugger.visible = development_mode
	get_node("/root/AudioManager").stop_fire()
	events_manager.complete_tpass()
	_hold_crew(crew_held)
	_close_worksheet()
	event_banner.show_event(
		"fire",
		"Fire out",
		"Go to the assembly point outside the west gate"
	)


func _on_tpass_cancelled() -> void:
	_leave_tpass()
	get_node("/root/AudioManager/spray").stop()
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
		office_hi.visible = not briefed or _report_ready()
	var office_folder := $Site/Office.get_node_or_null("OfficeWindow/FolderProp") as Node3D
	if office_folder != null:
		office_folder.visible = not briefed
	_player.set_gloves_equipped("Gloves" in run.ppe)
	$Site/Gate.visible = not run.entered
	response.get_node("WestDoor").visible = not run.entered
	response.get_node("WestDoor/Collision").disabled = run.entered
	$Site/Gate/Collision.disabled = run.entered
	var changed: bool = run.state == "reassessment" and run.event_id in Changes.LEGACY
	for item in $Site.get_children():
		if item.has_meta("variant"):
			var enabled: bool = changed and item.get_meta("variant") == run.variant and not item.get_meta("removed_by_control", false)
			item.visible = enabled
			item.get_node("Collision").disabled = not enabled
	if run.weather == "rainy" and drill.is_empty() and events_manager.active_event.is_empty():
		_set_workers_evacuating(false)
	_camera_layer.set_reassessment_available(run.state == "reassessment")
	_sync_plate(changed)
	_refresh_tasks()


func _refresh_tasks() -> void:
	_refresh_guide_header()
	if not run.entered:
		objective_label.text = task_manager.checklist_text(run, 0, 0)
		_update_task_guide()
		return
	var count := 0
	for key in run.photos:
		if key.begins_with(run.state + "/"): count += 1
	var total: int = _total_stage_hazards()
	objective_label.text = task_manager.checklist_text(run, count, total, drill, _report_ready())
	_update_task_guide()


func _hide_guidance() -> void:
	waypoint.hide()
	task_guide.clear_target()


func _guide_to(destination: Vector3, title: String, hint: String, action := "") -> void:
	task_guide.set_target(destination)
	var feet: Vector3 = _player.global_position - Vector3.UP
	var ready_to_interact := not action.is_empty() and nearby == action
	waypoint.track(_camera, feet, destination, title, hint, ready_to_interact)


func _update_task_guide() -> void:
	if task_guide == null:
		return
	if mode != "" or climbing or _camera_layer.camera_equipped or _capture_in_progress or not _camera.current:
		_hide_guidance()
		return
	if not drill.is_empty():
		_guide_to(EventsManager.ASSEMBLY_POS, "Assembly point", "Report for headcount")
		return
	var office_window := $Site/Office.get_node_or_null("OfficeWindow") as Node3D
	var guide_info: Dictionary = task_manager.compute_guide_target(
		run,
		_player.global_position,
		$Site/Locker.global_position,
		office_window,
		[], _report_ready()
	)
	if not guide_info.active:
		_hide_guidance()
	elif task_manager.has_urgent_task() and task_manager.urgent_has_target:
		if events_manager.quake_shake_remaining > 0.0:
			_hide_guidance()
		elif guide_info.target == EventsManager.ASSEMBLY_POS:
			_guide_to(guide_info.target, "Assembly point", "Report for headcount")
		elif guide_info.target == EventsManager.FIRE_POS:
			_guide_to(guide_info.target, "Fire response", "Start the T-PASS drill", "Use extinguisher (T-PASS)")
		else:
			_guide_to(guide_info.target, "Fire point", "Collect the extinguisher", "Grab extinguisher")
	elif _report_ready():
		_guide_to(guide_info.target, "Site office", "Submit your HIRAC report", "Submit HIRAC Report")
	elif not task_manager.is_office_briefed(run):
		_guide_to(guide_info.target, "Site office", "Collect your site files", "Collect office documents")
	else:
		_guide_to(guide_info.target, "PPE locker", "Equip your required PPE", "Equip PPE")


func _aimed_hazard_id() -> StringName:
	if not run.entered: return &""
	var id := super()
	if run.state == "reassessment" and id != &"":
		var target = _capture_ray.get_collider()
		var is_dynamic_hazard: bool = target != null and (
			target.has_meta("event_debris") or target.has_meta("event_fire") or target.has_meta("rain_hazard")
			or id in [&"quake_debris", &"event_fire", &"slippery_floor", &"wet_wiring"]
		)
		if not is_dynamic_hazard and (run.event_id in Changes.INCIDENTS or target.get_meta("variant", -1) != run.variant):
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
	await super()
	_refresh_tasks()
	_save()


func _set_capture_chrome_visible(visible_state: bool) -> void:
	$Practice/Pause.visible = visible_state
	guide_panel.visible = visible_state and not _controls.book_is_open and not _camera_layer.camera_equipped
	_sync_event_banner_visibility(visible_state)
	if task_guide != null and not visible_state:
		_hide_guidance()
	if dev_debugger != null:
		dev_debugger.visible = visible_state and development_mode


func _on_photo_captured(hazard_id: StringName, image: Image) -> bool:
	var saved_path := PhotoStore.save_photo(str(run.id), str(run.state), hazard_id, image)
	if saved_path.is_empty():
		return false
	run.photos[str(run.state) + "/" + str(hazard_id)] = saved_path
	run.events.append({"photo": hazard_id, "stage": run.state})
	return true


func _restore_captured_photos(target_data: Dictionary, stage: String) -> void:
	var prefix := stage + "/"
	for key in run.photos.keys():
		var key_str := str(key)
		if not key_str.begins_with(prefix):
			continue
		var entry = run.photos[key]
		var tex := PhotoStore.load_photo(entry) if entry is String else null
		if tex == null:
			run.photos.erase(key)
			continue
		_apply_captured_photo(target_data, StringName(key_str.substr(prefix.length())), tex)


func _inspect_record(target: Node) -> void:
	if not drill.is_empty(): return
	if target != null and target.has_meta("ppe_item"):
		_open_locker()
		preview.set_inspected_piece(StringName(str(target.get_meta("ppe_item"))))
		return
	if target != null and target.has_meta("office_window"):
		_visit_office()
		return
	if not run.entered or target == null or not target.has_meta("record"):
		return
	var id: String = target.get_meta("record")
	if run.get("field_version") == "wah_site_1":
		_open_document_folder()
		document_folder.show_page(run.required_records.find(id))
		return
	_on_document_viewed(id)
	_apply_world()
	if target.has_node("Paper") and target.has_node("Sign"):
		$Practice/Shade/Card/Body/Sign.texture = target.get_node("Paper").texture
		_dialog("record", target.get_node("Sign").text, "", ["Close"])


func _report_ready() -> bool:
	return (run.get("entered", false) and _attempt != null and _attempt.stage != "complete"
		and events_manager.active_event.is_empty() and SiteRecords.remaining(run) == 0
		and (run.state != "reassessment" or _has_changed_evidence(false)) and _attempt.completion_gap().is_empty())


func _at_window() -> bool:
	return _player.global_position.distance_to($Site/Office/OfficeWindow.global_position) < 2.6


func _visit_office() -> void:
	if not _at_window(): return
	if _report_ready() and _at_window():
		_dialog("office_submit", "Site Office", "Review your completed report.", ["Submit HIRAC Report", "Site Documents", "Return"])
		return
	run["office_briefed"] = true
	_apply_world()
	_save()
	_open_document_folder()


func _request_submission() -> void:
	if not _attempt.completion_gap().is_empty():
		super()
		return
	_assessment.show_notice("Site Office", "Return to the Site Office window to submit your HIRAC report.")


func _submit_stage() -> void:
	if _assessment.mode != "confirmation" or not _assessment.visible: return
	_close_worksheet()
	if not events_manager.active_event.is_empty():
		_dialog("record", "Response in progress", "Complete the emergency response before submitting", ["Return"])
		return
	if run.state == "reassessment" and not _has_changed_evidence():
		_dialog("record", "Check the changed area", "Photograph and assess each new hazard before submitting", ["Return"])
		return
	if SiteRecords.remaining(run) > 0:
		_dialog("record", "Checks outstanding", "Review the remaining site records before deciding", ["Return"])
		return
	if not _at_window() or not _report_ready():
		_dialog("record", "Submission paused", "Return to the Site Office window.", ["Return"])
		return
	_dialog("decision", "May work proceed?", "Use the current records and conditions. Deferring for qualified review records a review request.", ["Proceed", "Defer for review", "Inspect more"])


func _has_changed_evidence(verify_files := true) -> bool:
	var required: Array = Changes.INCIDENTS.get(run.event_id, [active_level().changes[run.variant].affected])
	var identified: Array = _attempt.active.identified_hazard_ids()
	for id in required:
		var path = run.photos.get("reassessment/" + str(id))
		if id not in identified or not path is String or path.is_empty():
			return false
		if verify_files and PhotoStore.load_photo(path) == null:
			return false
	return true


func _decide(index: int) -> void:
	if not pending.is_empty() or run.state == "complete":
		return
	if not _at_window() or not _report_ready():
		return
	for id in _attempt.active.identified_hazard_ids():
		var path = run.photos.get(run.state + "/" + str(id))
		if not path is String or PhotoStore.load_photo(path) == null:
			_dialog("record", "Photo unavailable", "Retake the photo for " + str(id).capitalize(), ["Return"])
			return
	_snapshot()
	var next := Changes.decide(run, ["Proceed", "Defer for review"][index], active_level().changes[run.variant])
	if next.is_empty(): return
	SiteControls.record(active_level(), next, _session, run.state, index == 1)
	if next.state == "reassessment":
		next.position = Vector3(0,1.02,8)
		next.yaw = 0.0
		next.pitch = 0.0
	if next.state == "complete":
		next.completed = Time.get_datetime_string_from_system(true)
		next.missed = _attempt.evidence().initial.missed
		next.debrief = Progress.debrief(next, active_level())
		var items := []
		var feedback := SiteControls.review_sheet(active_level(), next.initial, _attempt.initial_data, "Initial inspection", false, items, "initial")
		feedback.append_array(SiteControls.review_sheet(active_level(), next.reassessment, _attempt.changed_data, "Reassessment", run.event_id in Changes.LEGACY, items, "reassessment"))
		next.practice_rubric = Progress.practice_rubric(next, feedback)
		var score := preload("res://systems/assessment/hirac_area_scoring.gd").calculate(items)
		if not score.is_empty():
			score.items = items
			score.labels = {}
			for entry in _attempt.initial_data.hazards + _attempt.changed_data.hazards:
				score.labels[str(entry.hazard_id)] = entry.get("tab_label", "Site condition")
			next.practice_rubric.score = score
			next.practice_rubric.version = 3
		# LIG-85 handoff: local practice only. Do not enqueue for class submission.
	if not _persist(next): return
	_finish_transition()


func _finish_transition() -> void:
	if run.state == "complete" and run.get("field_version") == "wah_site_1":
		field_completed.emit()
	SiteControls.project($Site, object_pool, run)
	_attempt.complete()
	_session = _attempt.active
	if run.state == "reassessment":
		_player.position = run.position
		_player.rotation.y = 0
		_camera.rotation.x = 0
		_apply_world()
		_dialog("change", "Site conditions changed", "A shift update has arrived. Review the updated records, photograph the changed condition and reassess before your final decision.", ["Review site"])
	else:
		var choices := PackedStringArray()
		for event in run.events:
			if event.has("decision"): choices.append(event.decision)
		var summary := " / ".join(choices) + "\n" + Progress.debrief(run, active_level())
		_dialog("complete", "Local practice complete", summary, ["Start new attempt", "Modules"])
		_show_practice_score()


func _show_practice_score() -> void:
	if has_node("Results/Score") and run.get("practice_rubric", {}).has("score"):
		var score: Dictionary = run.practice_rubric.score
		$Results/Score.open(score, {}, score.labels)
		$Results/Score.get_node("%Retry").text = "Start new attempt"
		$Results/Score.get_node("%ConfirmRetry").title = "Start a new attempt?"
		$Results/Score.get_node("%ConfirmRetry").ok_button_text = "Start new attempt"
		$Results/Score.get_node("%Title").text = "Practice score"
		$Results/Score.get_node("%Outcome").text = "Practice only"
		$Results/Score.get_node("%Note").text = "Review your inspection. This is not a graded attempt."
		$Results/Score.get_node("%ReviewInitial").hide()
		$Results/Score.get_node("%ReviewReassessment").hide()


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


func _at_muster() -> bool:
	var zone: CollisionShape3D = response.get_node("Muster/Bounds")
	var half: Vector3 = zone.shape.size * 0.5
	return AABB(-half, half * 2.0).has_point(zone.to_local(_player.global_position))


func _process(delta: float) -> void:
	if task_guide.visible and (mode != "" or not _camera.current or _camera_layer.camera_equipped):
		_hide_guidance()
	if mode in PAUSE_MODES:
		return
	if mode == "tpass":
		var offset: Vector3 = events_manager.FIRE_POS - _player.global_position
		var distance := Vector2(offset.x, offset.z).length()
		if distance > 0.1:
			_player.rotation.y = atan2(-offset.x, -offset.z)
			_camera.rotation.x = -atan2(_camera.global_position.y - 0.15, distance) + 0.17
		if distance > 5.0:
			tpass_minigame.close_btn.pressed.emit()
	if not drill.is_empty():
		$Practice/Pause.visible = mode == ""
		guide_panel.visible = mode == "" and not _controls.book_is_open
		_controls.inspect_button.hide()
		_update_task_guide()
		if mode == "" and _at_muster():
			_dialog("muster", "Assembly point", "You reached the marked area. Report for the headcount and wait for clearance. Your inspection is saved.", ["Report and return"])
		return
	if climbing:
		$Practice/Pause.hide()
		guide_panel.hide()
		_update_task_guide()
		return
	if cinematic_manager != null and cinematic_manager.is_playing:
		# Keep earthquake wobble/props visibly shaking during the seismic cinematic!
		if events_manager != null and events_manager.active_event == "earthquake":
			events_manager.tick(delta, false)
			if events_manager.quake_shake_remaining > 0:
				_apply_quake_world_shake(delta)
			elif _props_shaken:
				_clear_quake_world_shake()
		return
	if events_manager != null:
		events_manager.tick(delta, false)
		if events_manager.quake_shake_remaining > 0.0:
			_apply_quake_world_shake(delta)
		elif _camera != null and (_camera.h_offset != 0.0 or _camera.v_offset != 0.0 or _props_shaken):
			_clear_quake_world_shake()
		if events_manager.active_event != "" and events_manager.event_stage == "evacuate" and mode == "":
			if _at_muster():
				var ev_kind := events_manager.active_event
				events_manager.resolve_event()
				event_banner.show_event(
					ev_kind,
					"Headcount complete",
					"Return to the site and photograph the changed condition",
					5.5
				)
	_ui_tick += delta
	if _ui_tick >= 0.08:
		_ui_tick = 0.0
		_update_prompt()
		_update_task_guide()
	$Practice/Pause.visible = _camera_layer.visible and not _capture_in_progress
	guide_panel.visible = $Practice/Pause.visible and not _controls.book_is_open and not _camera_layer.camera_equipped and not event_banner.visible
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
	if kind in ["pause", "drill_pause"]:
		if _props_shaken:
			_clear_quake_world_shake()
		if cinematic_manager:
			cinematic_manager.set_process(false)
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


func _resume_response(kind: String, stage: String) -> void:
	events_manager.restore_response(kind, stage)
	_set_workers_evacuating(true)
	if kind == "fire":
		hazard_manager.spawn_fire_at(events_manager.FIRE_POS)
		if stage == "evacuate":
			hazard_manager.extinguish_fire()
		else:
			get_node("/root/AudioManager").start_fire(events_manager.FIRE_POS)
	if stage == "grab_extinguisher":
		task_manager.set_urgent_task(kind, "Fire in the yard", "Collect the extinguisher", $Site/Fire.global_position, true)
		event_banner.show_event(kind, "Fire in the yard", "Collect the extinguisher at the fire point")
	else:
		_on_urgent_event_stage_changed(kind, stage)
		if stage == "evacuate":
			event_banner.show_event(kind, "Evacuate", "Go to the assembly point for headcount")
	_refresh_tasks()


func _begin_site_change() -> void:
	var kind: String = run.event_id
	if kind in ["earthquake", "fire"]:
		if run.get("urgent_event_done", false):
			return
		var saved: String = run.get("response_stage", "")
		if saved.is_empty():
			events_manager.trigger_event(kind)
		else:
			_resume_response(kind, saved)
	elif kind == "rain":
		_set_weather("rainy")
		event_banner.show_event(kind, "Heavy rain", "Inspect wet wiring and slippery walkways", 6.0)
	else:
		event_banner.show_event(kind, "Site change", "Review the new site records and inspect the changed area", 6.0)


func _action(index: int) -> void:
	if cinematic_manager and mode in PAUSE_MODES and mode != "exit" and (index == 0 or mode == "drill_pause"):
		cinematic_manager.set_process(true)
	var start_change := mode == "change"
	var inspect_more := mode == "decision" and index == 2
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
			leave.emit("new" if index == 0 else "modules", run)
			return
		"office_submit":
			if index < 2:
				mode = ""
				$Practice/Shade.hide()
				if index == 1 or not _at_window() or not _report_ready():
					_open_document_folder()
				else:
					_open_assessment($CameraLayer/SubmitAssessment)
					_assessment.show_confirmation()
				return
		"decision":
			if index < 2:
				if not _at_window() or not _report_ready():
					_dialog("record", "Submission paused", "Review the report at the Site Office window.", ["Return"])
					return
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
				if _save():
					if quit_requested:
						get_tree().quit()
					else:
						leave.emit("main_menu", run)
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
	if start_change:
		_begin_site_change()
	elif inspect_more:
		_open_worksheet(_worksheet_opener)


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
		if _controls.handle_book_back():
			return
		if cinematic_manager != null and cinematic_manager.is_playing: cinematic_manager.skip()
		elif dev_debugger.popup_open: dev_debugger.set_popup_open(false)
		elif mode == "documents": document_folder.close_binder()
		elif mode == "tpass": tpass_minigame.close_btn.pressed.emit()
		elif climbing: _end_climb(true)
		elif mode in ["locker","sign","outfit","ladder"]: _action(1)
		elif mode == "complete" and has_node("Results/Score") and $Results/Score.visible:
			$Results/Score.hide()
		elif mode == "complete": leave.emit("modules", run)
		elif mode in ["conditions", "settings", "progress", "exit"]: _show_pause()
		elif mode in ["response","clear"]:
			_end_drill()
			_show_pause()
		elif mode in ["drill_pause","muster"]: _action(0)
		elif mode == "pause": _action(0)
		elif mode in ["office_submit", "decision"]: _action(2)
		elif mode in ["record", "brief", "change"]: _action(0)
		elif _worksheet.visible or _assessment.visible: _close_worksheet()
		else: pause_game()

@onready var signs := $Site.find_children("Face", "Sprite3D", true, true).map(func(face): return face.get_parent())
var nearby := ""
var climbing: Tween
var climb_origin: Vector3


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
	if nearby == "" and office_win != null and (
		(focused_record != null and focused_record.has_meta("office_window"))
		or (not sign and pos.distance_to(office_win.global_position) < 2.6)
	):
		nearby = "Open office documents" if task_manager.is_office_briefed(run) else "Collect office documents"
		if _at_window() and _report_ready(): nearby = "Submit HIRAC Report"
	elif nearby == "" and run.entered:
		for i in ladders.size():
			var lad: Node3D = ladders[i]
			if pos.distance_to(lad.get_node("Bottom").global_position) < 1.05:
				active_ladder_index = i
				nearby = "Climb ladder"
				break
			if pos.distance_to(lad.get_node("Top").global_position) < 1.05:
				active_ladder_index = i
				nearby = "Descend ladder"
				break
	if nearby == "" and run.entered and focused_record and focused_record.has_meta("ppe_item"):
		nearby = "Inspect " + str(focused_record.get_meta("ppe_label", focused_record.get_meta("ppe_item")))
	elif nearby == "" and sign:
		nearby = "Read sign"
		$Practice/Shade/Card/Body/Sign.texture = sign.get_node("Face").texture
	elif nearby == "" and not run.entered and pos.distance_to($Site/Locker.global_position + Vector3.UP) < 2.8:
		nearby = "Equip PPE" if task_manager.is_office_briefed(run) else "Collect files first"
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
	controls_bar.get_node("PrevItem").pressed.connect(preview.step_item.bind(-1))
	controls_bar.get_node("NextItem").pressed.connect(preview.step_item.bind(1))
	controls_bar.get_node("ToggleEquip").toggled.connect(_on_solo_equip_toggled)
	controls_bar.get_node("EquipAction").pressed.connect(_equip)
	ppe_station.get_node("Layout/TopBar/Row/CloseTop").pressed.connect(_action.bind(1))
	preview.inspected_changed.connect(_refresh_inspector)
	_refresh_inspector(preview.inspected_piece, preview.closeup_active)


func _on_solo_equip_toggled(equipped: bool) -> void:
	if run.entered:
		return
	var piece_name := String(preview.inspected_piece)
	var btn := gear.get_node_or_null(piece_name) as Button
	if btn != null and btn.button_pressed != equipped:
		btn.button_pressed = equipped
	_refresh_inspector(preview.inspected_piece, preview.closeup_active)


func _refresh_inspector(piece: StringName, closeup: bool) -> void:
	ppe_station.refresh_preview(piece, closeup, run.entered, required_ppe())


func _dress(enabled: bool, piece: StringName) -> void:
	if mode == "locker":
		get_node("/root/AudioManager").cue("gear")
	ppe_station.portrait.set_piece_equipped(piece, enabled)
	preview.set_piece_equipped(piece, enabled)
	preview.set_inspected_piece(piece)
	ppe_station.refresh_badge(required_ppe())


func _interact() -> void:
	if nearby.begins_with("Inspect "):
		_player._inspect()
		return
	match nearby:
		"Collect office documents", "Open office documents", "Submit HIRAC Report":
			_visit_office()
		"Grab extinguisher":
			events_manager.pickup_extinguisher()
		"Use extinguisher (T-PASS)":
			mode = "tpass"
			_player.set_input_enabled(true)
			_controls.movement_only = true
			_controls.inspect_button.hide()
			tpass_minigame.joystick = _controls.base
			$HUD.show()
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
			tpass_minigame.open_minigame(hazard_manager.active_fire_node(), held_extinguisher)
		"Read sign": _dialog("sign","Site notice","",["Close"])
		"Collect files first": _dialog("record", "Site Office", "Collect the files at the office window before choosing PPE.", ["Return"])
		"Find locker": _dialog("record","Gate closed","Use the blue PPE locker left of the entrance.",["Close"])
		"Equip PPE":
			_open_locker()
		"Climb ladder", "Descend ladder":
			climb_up = nearby == "Climb ladder"
			$Practice/Interact.show()
			_begin_climb(climb_up)


func _open_locker() -> void:
	if not run.entered and not task_manager.is_office_briefed(run):
		_dialog("record", "Collect your site files", "Visit the Site Office window first.", ["Return"])
		return
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	for option in gear.get_children():
		option.mouse_filter = Control.MOUSE_FILTER_IGNORE if run.entered else Control.MOUSE_FILTER_STOP
		option.focus_mode = Control.FOCUS_NONE if run.entered else Control.FOCUS_ALL
		option.button_pressed = run.ppe.has(str(option.name))
		ppe_station.portrait.set_piece_equipped(option.name, option.button_pressed)
		preview.set_piece_equipped(option.name, option.button_pressed)
	preview.set_closeup_mode(true)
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
	ppe_station.get_node("Layout/TopBar/Row/Title").text = "Your equipment" if run.entered else "Choose PPE"
	if dev_debugger != null:
		dev_debugger.visible = false
	ppe_station.show()
	preview.refresh_viewport()


func _equip() -> void:
	if not task_manager.is_office_briefed(run): return
	var chosen: Array = ppe_station.selection()
	var missing := PackedStringArray()
	for id in required_ppe():
		if not chosen.has(id): missing.append(preview.LABELS.get(id, id))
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
	_dialog("record","Entry cleared","PPE equipped. Enter through the gate, inspect the site and return to the office to submit your HIRAC report.",["Enter"])


func _begin_climb(up: bool) -> void:
	if climbing or not run.entered: return
	climb_origin = _player.position
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	$Practice/Interact.text = "Cancel climb"
	var lad: Node3D = ladders[clampi(active_ladder_index, 0, ladders.size() - 1)]
	climbing = LadderTravel.start(_player, lad, up)
	climbing.finished.connect(_end_climb.bind(false))


func _end_climb(cancel: bool) -> void:
	if cancel:
		climbing.kill()
		_player.position = climb_origin
	climbing = null
	_close_worksheet()
	_save()


func _choose_weather(key: String) -> void:
	if run.state == "reassessment" and run.event_id == "rain" and key != "rainy":
		return
	_set_weather(key)
	_save()


func _set_weather(key: String) -> void:
	var preset := conditions_manager.apply_to_scene(
		key,
		$Sun,
		$Sky,
		$Site/Ground/Mesh.material_override as ShaderMaterial,
		$Atmosphere/Rain,
		$Atmosphere/Lights
	)
	run.weather = preset.condition_id
	_apply_graphics()
	for group in ["weather", "electrical"]:
		var surface := $Site.get_node_or_null(group)
		if surface != null and surface.has_method("set_rainfall"):
			surface.set_rainfall(preset.is_rainy)
	response.get_node("RainShelter").visible = preset.is_rainy
	get_node("/root/AudioManager").weather(preset.is_rainy, preset.condition_id)
	for option in conditions.get_node("Options").get_children():
		option.set_pressed_no_signal(str(option.name).to_lower() == preset.condition_id)
	if hazard_manager != null:
		hazard_manager.sync_weather(preset.condition_id)
	if drill.is_empty() and events_manager.active_event.is_empty():
		_set_workers_evacuating(false)
	if preset.is_rainy:
		_sync_rain_dynamic_hazards(preset.condition_id)
		_refresh_tasks()
