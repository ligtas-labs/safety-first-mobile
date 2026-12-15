extends "res://systems/simulation/hirac_bridge.gd"

signal leave(action: String, previous: Dictionary)

const LEVEL = preload("res://content/cases/work_at_height/work_at_height.tres")
const Generator = preload("res://systems/simulation/hazard_generator.gd")
const Changes = preload("res://systems/simulation/changing_hazards.gd")
const PhotoStore = preload("res://systems/assessment/photo_store.gd")
const TaskGuideScene = preload("res://content/shared/construction/task_guide_3d.tscn")
const Matrix = preload("res://content/cases/hot_work/hot_work_case.gd").DATA.risk_matrix
const LADDER := preload("res://content/cases/work_at_height/textures/ladder.jpg")
const GLOVES := preload("res://content/shared/construction/grip.tres")
const PLATE := preload("res://content/cases/work_at_height/textures/plate.png")
const REPLACEMENT := preload("res://content/cases/work_at_height/textures/replacement.png")

@onready var gear := $Practice/Shade/Card/Body/Fitting/Gear
@onready var preview := $Practice/Shade/Card/Body/Fitting/Preview
@onready var fitting := $Practice/Shade/Card/Body/Fitting/Preview/Stage
@onready var inspect_bar := $Practice/Shade/Card/Body/InspectBar
@onready var ppe_inspect := $Practice/PpeInspect
var climb_up := false
var _inspect_return_mode := ""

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
		&"pause":
			pause_game()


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
	var total_hazards: int = 1 if changed else run.get("selection", {}).size()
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
		["Register", "Office log"],
		["Plate", "Unit plate"],
		["Permit", "Work permit"],
	]
	for entry in record_defs:
		var node := $Site.get_node_or_null(entry[0])
		var read: bool = node != null and run.get("records", []).has(node.get_meta("record"))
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
	mode = ""
	$Practice/Shade.hide()
	$HUD.show()
	_player.set_input_enabled(true)
	objective_label.text = "Use a green exit. Reach the assembly point outside the west gate."
	_refresh_guide_header()


func _end_drill() -> void:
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
	if run.is_empty():
		run = Generator.start(LEVEL, [])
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
	_set_weather(run.get("weather","afternoon"))
	_place_hazards()
	for actor in response.get_children():
		if actor.has_method("apply_uniform"):
			actor.apply_uniform(str(run.id).hash())
	if OS.has_feature("android"):
		for branch in [$Neighborhood, $Site/Steel, $Site/MeshScreen0, $Site/MeshScreen1]:
			for mesh in branch.find_children("*", "MeshInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if branch is MeshInstance3D:
				branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		$Sun.directional_shadow_max_distance = 20.0
	var first := Generator.worksheet(LEVEL, run, false, Matrix)
	var second := Generator.worksheet(LEVEL, run, true, Matrix)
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
	_apply_world()
	if not _save(): return
	if not run.entered:
		_dialog("brief","Visitor check-in","Choose PPE at the blue locker on the left. Read three teal-framed records, photograph six hazards and complete HIRAC. Reassess after one site change.",["Continue"])
		return
	if run.state == "reassessment":
		_dialog("change", "Resume reassessment", "Site conditions changed. Repeat checks and photograph the changed condition. Records remaining: %d" % (3 - run.records.size()), ["Continue"])
		return
	_dialog("brief", "Work at height", "Check the office log and two deck records via the right stairs. The west stairs reach floor 2. Photograph hazards, complete HIRAC and submit your decision.", ["Continue"])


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
	_camera_layer.set_reassessment_available(changed)
	$Site/Plate/Paper.texture = REPLACEMENT if changed and run.variant == 0 else PLATE
	_refresh_tasks()


func _refresh_tasks() -> void:
	_refresh_guide_header()
	if not run.entered:
		objective_label.text = "☐ Equip PPE at blue locker\n☐ Enter site to start checks"
		_update_task_guide()
		return
	var changed: bool = run.state == "reassessment"
	var count := 0
	for key in run.photos:
		if key.begins_with(run.state + "/"): count += 1
	var lines := PackedStringArray()
	lines.append("☑ PPE check-in cleared")
	var record_names := {"Register": "Office log", "Plate": "Unit plate", "Permit": "Work permit"}
	for record in [$Site/Register, $Site/Plate, $Site/Permit]:
		var read: bool = run.records.has(record.get_meta("record"))
		record.get_node("Highlight").visible = not read
		lines.append(("%s %s") % ["☑" if read else "☐", record_names.get(str(record.name), str(record.name))])
	var total: int = 1 if changed else run.selection.size()
	var photos_done := count >= total and total > 0
	lines.append(("%s Photos (%d of %d)") % ["☑" if photos_done else "☐", count, total])
	if run.records.size() == 3 and photos_done:
		lines.append("☐ Complete HIRAC & submit")
	objective_label.text = "\n".join(lines)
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
	if not run.entered:
		task_guide.set_target($Site/Locker.global_position)
		return
	# Point to the nearest unread non-hazard record. Once all 3 records are read, hide
	# the 3D arrow completely (no directional arrow for hazards!).
	var best_pos := Vector3.ZERO
	var best_dist := INF
	var found := false
	for record in [$Site/Register, $Site/Plate, $Site/Permit]:
		if run.records.has(record.get_meta("record")):
			continue
		var d: float = _player.global_position.distance_squared_to(record.global_position)
		if d < best_dist:
			best_dist = d
			best_pos = record.global_position
			found = true
	if found:
		task_guide.set_target(best_pos)
	else:
		task_guide.clear_target()


func _aimed_hazard_id() -> StringName:
	if not run.entered: return &""
	var id := super()
	if run.state == "reassessment" and id != &"":
		var target = _capture_ray.get_collider()
		if target.get_meta("variant", -1) != run.variant: return &""
	return id


func _set_camera_hands(equipped: bool) -> void:
	super(equipped)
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
	var id: String = target.get_meta("record")
	if not run.records.has(id):
		run.records.append(id)
		run.events.append({"record": id, "stage": run.state})
	_apply_world()
	if not _save(): return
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
			var asset = LEVEL.variants.get(run.selection[id].id)
			missed.append(asset.fields.hazard if asset else LEVEL.hazards[id].hazard)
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
	_update_prompt()
	_update_task_guide()
	$Practice/Pause.visible = _camera_layer.visible and not _capture_in_progress
	guide_panel.visible = $Practice/Pause.visible and not _camera_layer.camera_equipped
	if not $Practice/Pause.visible: return
	checkpoint_time += delta
	if checkpoint_time > 5:
		checkpoint_time = 0
		_save()


func _dialog(kind: String, title: String, text: String, actions: Array) -> void:
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	mode = kind
	$Practice/Interact.hide()
	$Practice/Menu.hide()
	sign_overlay.hide()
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
	body.get_node("Fitting").visible = kind in ["locker","outfit"]
	inspect_bar.visible = kind in ["locker","outfit"]
	var picture := kind == "ladder"
	body.get_node("Sign").visible = picture
	body.get_node("Message").visible = not picture
	var modal_card: PanelContainer = $Practice/Shade/Card
	var wide_modal := kind in ["locker", "outfit"]
	modal_card.custom_minimum_size = Vector2(592, 0) if wide_modal else Vector2(380, 0)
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
	sign_overlay.hide()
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
		if dev_debugger.popup_open: dev_debugger.set_popup_open(false)
		elif mode == "ppe_inspect": ppe_inspect.close_inspect()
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
	if run.entered and focused_record and focused_record.has_meta("record"):
		nearby = "Inspect " + str(focused_record.name).to_lower()
	elif run.entered and focused_record and focused_record.has_meta("ppe_item"):
		nearby = "Inspect " + str(focused_record.get_meta("ppe_label", focused_record.get_meta("ppe_item")))
	elif sign:
		nearby = "Read sign"
		$Practice/Shade/Card/Body/Sign.texture = sign.get_node("Face").texture
	elif not run.entered and pos.distance_to(Vector3(-2.75,1,13.55)) < 2.8:
		nearby = "Equip PPE"
	elif not run.entered and pos.distance_to(Vector3(0,1,12.4)) < 2.4:
		nearby = "Find locker"
	elif pos.distance_to(Vector3(5,4.2,-4.8)) < 1.15:
		nearby = "Climb ladder"
	elif pos.distance_to(Vector3(5,7.4,-6)) < 1.05:
		nearby = "Descend ladder"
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
	controls_bar.get_node("ZoomOut").pressed.connect(preview.adjust_zoom.bind(-1.0))
	controls_bar.get_node("ZoomIn").pressed.connect(preview.adjust_zoom.bind(1.0))
	preview.inspected_changed.connect(_refresh_inspector)
	ppe_inspect.closed.connect(_close_ppe_inspect)
	ppe_inspect.equip_toggled.connect(_on_ppe_inspect_equip_toggled)
	_refresh_inspector(preview.inspected_piece, preview.closeup_active)


func _open_ppe_inspect(piece: StringName, return_mode: String = "") -> void:
	if dev_debugger != null and dev_debugger.popup_open:
		dev_debugger.set_popup_open(false)
	_inspect_return_mode = return_mode
	mode = "ppe_inspect"
	$Practice/Interact.hide()
	$Practice/Shade.hide()
	$Practice/Menu.hide()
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


func _refresh_inspector(_piece: StringName, closeup: bool) -> void:
	var controls_bar := inspect_bar.get_node("Controls")
	controls_bar.get_node("ModeToggle").text = "Full avatar" if closeup else "Close-up view"
	controls_bar.get_node("PrevItem").visible = closeup
	controls_bar.get_node("NextItem").visible = closeup
	inspect_bar.get_node("Caption").text = preview.caption_text()


func _dress(enabled: bool, piece: StringName) -> void:
	preview.set_piece_equipped(piece, enabled)
	preview.set_inspected_piece(piece)


func _interact() -> void:
	if nearby.begins_with("Inspect "):
		_player._inspect()
		return
	match nearby:
		"Read sign": _dialog("sign","Site notice","",["Close"])
		"Find locker": _dialog("record","Gate closed","Use the blue PPE locker left of the entrance.",["Close"])
		"Equip PPE":
			_open_locker()
		"Climb ladder", "Descend ladder":
			climb_up = nearby == "Climb ladder"
			$Practice/Interact.show()
			_begin_climb(climb_up)


func _open_locker() -> void:
	for option in gear.get_children():
		option.mouse_filter = Control.MOUSE_FILTER_IGNORE if run.entered else Control.MOUSE_FILTER_STOP
		option.focus_mode = Control.FOCUS_NONE if run.entered else Control.FOCUS_ALL
		option.button_pressed = run.ppe.has(str(option.name))
	preview.set_closeup_mode(false)
	var first_item: StringName = StringName(run.ppe[0]) if not run.ppe.is_empty() else &"Helmet"
	preview.set_inspected_piece(first_item)
	if run.entered:
		_dialog("outfit","Equipped PPE","Your gear for this visit. Use Close-up view to inspect each PPE model.",["Close"])
	else:
		_dialog("locker","PPE station","Select inspection gear or open Close-up view to inspect each PPE model.",["Equip and check","Cancel"])
	fitting.render_target_update_mode = SubViewport.UPDATE_ONCE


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
		body.get_node("Message").text = "Still required: " + ", ".join(missing)
		return
	_dialog("record","Entry cleared","PPE equipped. Inspect the office log and both deck records. Photograph hazards before completing HIRAC.",["Enter"])


func _begin_climb(up: bool) -> void:
	if climbing or not run.entered: return
	climb_origin = _player.position
	_player.set_input_enabled(false)
	$HUD.hide()
	_camera_layer.hide()
	$Practice/Interact.text = "Cancel climb"
	var bottom := Vector3(5,4.21,-4.78)
	var top := Vector3(5,7.41,-6.05)
	var lip := Vector3(5,7.41,-4.78)
	climbing = create_tween()
	climbing.tween_property(_player,"position",bottom if up else lip,0.38)
	climbing.tween_property(_player,"position",lip if up else bottom,1.65)
	if up: climbing.tween_property(_player,"position",top,0.42)
	climbing.tween_callback(_end_climb.bind(false))


func _end_climb(cancel: bool) -> void:
	if cancel:
		climbing.kill()
		_player.position = climb_origin
	climbing = null
	_close_worksheet()
	_save()

const CONDITIONS := {
	"morning": {"angle":Vector3(-29,61,0), "sun":Color("ffd49a"), "energy":0.78, "sky":0.85, "fog":0.009},
	"afternoon": {"angle":Vector3(-47,-35,0), "sun":Color("fff3d9"), "energy":0.68, "sky":1.0, "fog":0.005},
	"rainy": {"angle":Vector3(-68,12,0), "sun":Color("cee1f2"), "energy":0.22, "sky":0.42, "fog":0.015},
	"evening": {"angle":Vector3(-12,-65,0), "sun":Color("ff995c"), "energy":0.28, "sky":0.22, "fog":0.013}
}


func _choose_weather(key: String) -> void:
	_set_weather(key)
	_save()


func _set_weather(key: String) -> void:
	if not CONDITIONS.has(key): key = "afternoon"
	var preset: Dictionary = CONDITIONS[key]
	run.weather = key
	var rain := key == "rainy"
	for option in conditions.get_node("Options").get_children():
		option.set_pressed_no_signal(str(option.name).to_lower() == key)
	$Sun.rotation_degrees = preset.angle
	$Sun.light_color = preset.sun
	$Sun.light_energy = preset.energy
	# At dusk the floodlights carry the scene. Avoid another shadow pass on phones.
	$Sun.shadow_enabled = not rain and not (key == "evening" and OS.has_feature("android"))
	var env: Environment = $Sky.environment
	env.fog_density = preset.fog
	env.fog_light_color = Color("635779") if key == "evening" else Color("c5d1d9")
	env.ambient_light_energy = 0.29 if key == "evening" else 0.46
	env.background_energy_multiplier = preset.sky
	env.fog_sky_affect = 0.75 if rain else (0.31 if key == "evening" else 0.0)
	$Site/Ground/Mesh.material_override.set_shader_parameter("rain",1.0 if rain else 0.0)
	$Atmosphere/Rain.visible = rain
	$Atmosphere/Rain.emitting = rain
	$Atmosphere/Lights.visible = rain or key == "evening"
