extends PanelContainer

const Changes = preload("res://systems/hazards/changing_hazards.gd")
const Progress = preload("res://systems/levels/case_progress.gd")
const Repository = preload("res://systems/attempts/attempt_repository.gd")
const Generator = preload("res://systems/hazards/hazard_generator.gd")
const DefaultLevel = preload("res://content/cases/work_at_height/work_at_height.tres")
const HistoryEntryScene = preload("res://ui/modules/history_entry.tscn")
const LevelLoaderScene = preload("res://ui/shared/level_loader.tscn")
const HEIGHT_BG = preload("res://content/cases/work_at_height/textures/overview.jpg")
const HOTWORK_BG = preload("res://content/cases/hot_work/overview.jpg")
const MAP = "res://content/cases/work_at_height/work_at_height.tscn"
var Level := Generator.scene_definition(MAP, DefaultLevel)
const DEMO = "res://content/cases/hot_work/hirac_tutorial.tscn"

var guest := false
var list_scroll := 0
var history_scroll := 0
var selected_entry: Control
var host
var store
var history: Array
var current := {}
var scene
var back_default: bool
var _launching := false


func _ready() -> void:
	%OpenHeight.pressed.connect(_details.bind(false))
	$List/Height/Body/Open.pressed.connect(_open_case)
	$List/TutorialCard/Body/Open.pressed.connect(_details.bind(true))
	%OpenTutorialCard.pressed.connect(_details.bind(true))
	$Details/%Play.pressed.connect(_play)
	$Details/%Restart.pressed.connect(func(): $Confirm.show())
	$Details/%OverviewTab.pressed.connect(_select_module_tab.bind(false))
	$Details/%HistoryTab.pressed.connect(_select_module_tab.bind(true))
	$Confirm/Scrim/Center/Card/Stack/Actions/Confirm.pressed.connect(func():
		$Confirm.hide()
		_restart()
	)
	$Confirm/Scrim/Center/Card/Stack/Actions/Cancel.pressed.connect(func(): $Confirm.hide())
	$Confirm/Scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			if not $Confirm/Scrim/Center/Card.get_global_rect().has_point(ev.global_position):
				$Confirm.hide()
	)
	$Workshop/%Tutorial.pressed.connect(_open_tutorial)
	resized.connect(_update_responsive_hero)


func _update_responsive_hero() -> void:
	$List.columns = 2 if size.x >= 480 else 1
	var hero := $Details.get_node_or_null("%Hero") as BoxContainer
	if hero != null:
		hero.vertical = size.x < 480.0


func prepare(account, owner: String) -> void:
	host = account
	guest = get_parent().get_node("Guest").visible
	list_scroll = 0
	_list()
	store = Repository.new()
	if not store.open(owner):
		_error()
		return
	_refresh()


func close_details() -> void:
	if is_instance_valid(selected_entry):
		selected_entry.get_node("%Toggle").button_pressed = false
		return
	if $Confirm.visible:
		$Confirm.hide()
		return
	_list()


func _list() -> void:
	$List.show()
	$Details.hide()
	$Workshop.hide()
	var page := get_parent()
	page.get_node("Title").show()
	page.get_node("Description").show()
	page.get_node("Guest").visible = guest
	page.get_node("Manual").visible = not guest
	if host != null and host.has_method("set_module_detail_title"):
		host.set_module_detail_title("")
	if host != null:
		host.scroll.set_deferred("scroll_vertical", list_scroll)


func _open_tutorial() -> void:
	if guest:
		_launch(DEMO, {})
	else:
		host._choose_hot_work()


func _open_case() -> void:
	if current.is_empty():
		_details(false)
	else:
		_play()


func _details(tutorial: bool) -> void:
	list_scroll = host.scroll.scroll_vertical if host != null else 0
	for name in ["Title", "Description", "Manual", "Guest"]:
		get_parent().get_node(name).hide()
	$List.hide()
	$Details.visible = not tutorial
	$Workshop.visible = tutorial
	if not tutorial:
		_select_module_tab(false)
		_update_responsive_hero()
	if host != null and host.has_method("set_module_detail_title"):
		host.set_module_detail_title("Hot work" if tutorial else "Work at height")
	if host != null:
		host.scroll.set_deferred("scroll_vertical", 0)


func _select_module_tab(show_history: bool) -> void:
	if is_instance_valid(selected_entry):
		selected_entry.get_node("%Toggle").button_pressed = false
	$Details/%OverviewTab.set_pressed_no_signal(not show_history)
	$Details/%HistoryTab.set_pressed_no_signal(show_history)
	$Details/%OverviewPanel.visible = not show_history
	$Details/%HistoryPanel.visible = show_history
	if show_history:
		_populate_history()


func _progress() -> void:
	var latest: Dictionary = current
	if current.is_empty() and history and history[0] != null and history[0].state == "complete":
		latest = history[0]
	var count := Progress.completed(latest)
	var total := Progress.TASKS.size() - 1
	$List/Height/Body/Row/State.text = "Completed" if count == total else ("In progress" if current else "Practice")
	$List/Height/Body/Summary.text = Progress.next_task(latest)
	$List/Height/Body/Open.text = "Continue case" if current else "Case details"
	for meter in [$List/Height/Body/Progress, $Details/%Progress]:
		meter.get_node("Circle/Count").text = "%d / %d" % [count, total]
		meter.get_node("Meter/Caption").text = "Case milestones"
		meter.get_node("Meter/Bar").max_value = total
		meter.get_node("Meter/Bar").value = count


func _error() -> void:
	history = []
	$Details/%HistoryTab.disabled = true
	$Details/%HistoryTab.text = "Attempt history"
	_populate_history()
	current = {}
	_progress()
	$Details/%Status.text = "Practice storage unavailable. Reopen Modules to retry."
	$Details/%Play.disabled = true
	$Details/%Restart.hide()


func _refresh() -> void:
	history = store.history(Level.level_id)
	if history.has(null):
		_error()
		return
	current = {}
	if history and history[0].state in ["initial", "reassessment"]:
		current = history[0]
	$Details/%HistoryTab.disabled = false
	$Details/%Play.disabled = false
	$Details/%Restart.visible = guest and not current.is_empty()
	$Details/%Play.text = "Start practice" if current.is_empty() else "Continue case"
	$Details/%HistoryTab.text = "Attempt history (%d)" % history.size() if not history.is_empty() else "Attempt history"
	$Details/%Status.text = "Field practice"
	if current:
		$Details/%Status.text = Progress.next_task(current)
		if current.get("flow_version", 1) > 2 or current.get("variant", -1) not in [0, 1, 2]:
			$Details/%Status.text = "Unsupported save format. Your progress is preserved."
			$Details/%Play.disabled = true
			$Details/%Restart.hide()
		elif _archived_layout(current):
			$Details/%Status.text = "Earlier layout archived. Start a new practice."
			current = {}
			$Details/%Play.text = "Start practice"
			$Details/%Restart.hide()
	if $Details/%HistoryPanel.visible:
		_populate_history()
	_progress()


func _archived_layout(item: Dictionary) -> bool:
	return (item.state in ["initial", "reassessment"]
		and item.get("revision", Level.revision) != Level.revision
		and not Changes.can_upgrade_layout(item, Level))


func _populate_history() -> void:
	var list: VBoxContainer = $Details/%HistoryList
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	$Details/%EmptyState.visible = history.is_empty()
	var numbers := {}
	for i in history.size():
		numbers[history[i].id] = history.size() - i
	var bias := int(Time.get_time_zone_from_system().bias)
	for item in history:
		var card := HistoryEntryScene.instantiate()
		list.add_child(card)
		card.selected.connect(_show_attempt.bind(card))
		var archived := _archived_layout(item)
		card.bind(item, numbers[item.id], numbers.get(item.get("parent", ""), 0), archived, bias, Level)


func _show_attempt(open: bool, card: Control) -> void:
	selected_entry = card if open else null
	$Details/Body/ModuleTabs.visible = not open
	for entry in $Details/%HistoryList.get_children():
		entry.visible = not open or entry == card
	if host != null and host.has_method("set_module_detail_title"):
		if open:
			history_scroll = host.scroll.scroll_vertical
		host.set_module_detail_title(card.get_meta("attempt_title") if open else "Work at height")
		host.scroll.set_deferred("scroll_vertical", 0 if open else history_scroll)


func _restart() -> void:
	if not guest: return
	var count := Generator.scene_hazard_count(MAP, Level.hazard_count)
	var replacement := Generator.start(Level, history, {}, count)
	if not replacement.is_empty():
		replacement.replaces = current.id
	_launch(MAP, replacement)


func _play() -> void:
	var count := Generator.scene_hazard_count(MAP, Level.hazard_count)
	_launch(MAP, current if current else Generator.start(Level, history, {}, count))


func _launch(path: String, attempt: Dictionary) -> void:
	if scene or _launching or not host:
		return
	if path == MAP and attempt.is_empty():
		$Details/%Status.text = "No compatible set of hazards for this module."
		return
	if DisplayServer.get_name() == "headless":
		_finish_launch(load(path), attempt)
		return
	_launching = true
	var loader: CanvasLayer = LevelLoaderScene.instantiate()
	loader.get_node("Backdrop/SitePhoto").texture = HEIGHT_BG if path == MAP else HOTWORK_BG
	loader.get_node("Backdrop/TitleGraphic").visible = path == MAP
	var fallback_lbl: Label = loader.get_node("Backdrop/TitleFallback")
	fallback_lbl.visible = path != MAP
	fallback_lbl.text = "Work at Height and Pre-Work Checks" if path == MAP else "Hot Work Tutorial"
	var status_lbl: Label = loader.get_node("Backdrop/BottomDock/Row/Status")
	var bar_mat: ShaderMaterial = loader.get_node("Backdrop/BottomDock/BarFrame/HazardBar").material as ShaderMaterial
	status_lbl.text = "Switching to landscape"
	if bar_mat != null:
		bar_mat.set_shader_parameter("progress", 0.20)
	host.get_parent().add_child(loader)
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		for _i in range(3):
			await get_tree().process_frame
	status_lbl.text = "Loading inspection site"
	if bar_mat != null:
		bar_mat.set_shader_parameter("progress", 0.55)
	await get_tree().process_frame
	await get_tree().process_frame
	# Synchronous ResourceLoader.load avoids GLES3 Android background-thread texture deadlocks
	# while the already-painted loading screen covers the brief load cleanly.
	var packed := ResourceLoader.load(path) as PackedScene
	if bar_mat != null:
		bar_mat.set_shader_parameter("progress", 0.92)
	status_lbl.text = "Starting simulation"
	await get_tree().process_frame
	_finish_launch(packed, attempt, path == MAP)
	# Let the renderer upload meshes and compile materials under the loader.
	# Start the briefing clock and audio only after the first draws finish.
	if path == MAP and is_instance_valid(scene):
		for frame in 3:
			await RenderingServer.frame_post_draw
		if is_instance_valid(scene):
			scene.finish_warmup()
	_launching = false
	if is_instance_valid(loader):
		loader.queue_free()


func _finish_launch(packed: PackedScene, attempt: Dictionary, warm_up := false) -> void:
	if not packed:
		$Details/%Status.text = "Level unavailable. Your progress is preserved."
		return
	scene = packed.instantiate()
	if warm_up:
		scene.warming_up = true
		scene.process_mode = Node.PROCESS_MODE_DISABLED
	back_default = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	host.hide()
	host.process_mode = Node.PROCESS_MODE_DISABLED
	if attempt:
		if not guest and host.has_method("_sync_hot_work"):
			scene.field_completed.connect(host._sync_hot_work, CONNECT_DEFERRED)
		scene.repository = store
		scene.run = attempt
		scene.leave.connect(_return, CONNECT_DEFERRED)
	else:
		scene.preview_closed.connect(_return.bind("modules", {}), CONNECT_DEFERRED)
	host.get_parent().add_child(scene)


func _return(action: String, _previous: Dictionary) -> void:
	if not scene:
		return
	scene.free()
	scene = null
	get_tree().quit_on_go_back = back_default
	if OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	host.process_mode = Node.PROCESS_MODE_INHERIT
	host.show()
	host.configure_scale()
	if store and store.db:
		_refresh()
	if action == "main_menu":
		_list()
	if action in ["new", "retry"] and not $Details/%Play.disabled:
		var count := Generator.scene_hazard_count(MAP, Level.hazard_count)
		_launch(MAP, Generator.start(Level, history, {}, count))
