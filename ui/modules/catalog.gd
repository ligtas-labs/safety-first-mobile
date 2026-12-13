extends VBoxContainer

const Repository = preload("res://systems/attempts/attempt_repository.gd")
const Generator = preload("res://systems/simulation/hazard_generator.gd")
const Level = preload("res://content/cases/work_at_height/work_at_height.tres")
const MAP = "res://content/cases/work_at_height/work_at_height.tscn"
const DEMO = "res://content/cases/hot_work/hirac_tutorial.tscn"

var host
var store
var history: Array
var current := {}
var scene
var back_default: bool


func _ready() -> void:
	%Play.pressed.connect(_play)
	%History.pressed.connect(_history)
	%Restart.pressed.connect(func(): $Confirm.popup_centered())
	$Confirm.confirmed.connect(_restart)
	%Tutorial.pressed.connect(_launch.bind(DEMO, {}))


func prepare(account, owner: String) -> void:
	host = account
	store = Repository.new()
	if not store.open(owner):
		_error()
		return
	_refresh()


func _error() -> void:
	%Status.text = "Practice storage unavailable. Reopen Modules to retry."
	%Play.disabled = true
	%History.hide()
	%Restart.hide()


func _refresh() -> void:
	%Past.hide()
	%History.text = "History"
	history = store.history(Level.level_id)
	if history.has(null):
		_error()
		return
	current = {}
	if history and history[0].state in ["initial","reassessment"]:
		current = history[0]
	%Play.disabled = false
	%History.visible = not history.is_empty()
	%Restart.visible = not current.is_empty()
	%Play.text = "Start practice" if current.is_empty() else "Resume practice"
	%Status.text = "3 records   /   2 assessment stages"
	if current:
		%Status.text = "Saved   /   %s   /   %d of 3 records" % [current.state.capitalize(), current.records.size()]
		if current.revision != Level.revision:
			%Status.text = "Earlier layout archived. Start a new practice."
			current = {}
			%Play.text = "Start practice"
			%Restart.hide()


func _history() -> void:
	var rows := PackedStringArray()
	for item in history:
		var summary: String = item.state.capitalize()
		for event in item.events:
			if event.has("decision"): summary += " / " + event.decision
		rows.append(item.started.replace("T"," ") + " UTC / " + summary)
	%Past.text = "\n".join(rows)
	%Past.visible = not %Past.visible
	%History.text = "Hide history" if %Past.visible else "History"


func _restart() -> void:
	var replacement := Generator.start(Level, history, current)
	replacement.replaces = current.id
	_launch(MAP, replacement)


func _play() -> void:
	_launch(MAP, current if current else Generator.start(Level, history))


func _launch(path: String, attempt: Dictionary) -> void:
	if scene or not host: return
	if path == MAP and attempt.is_empty():
		%Status.text = "No compatible set of hazards for this module."
		return
	var packed = load(path)
	if not packed:
		%Status.text = "Level unavailable. Your progress is preserved."
		return
	scene = packed.instantiate()
	back_default = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	host.hide()
	host.process_mode = Node.PROCESS_MODE_DISABLED
	if attempt:
		scene.repository = store
		scene.run = attempt
		scene.leave.connect(_return, CONNECT_DEFERRED)
	else:
		scene.preview_closed.connect(_return.bind("modules", {}), CONNECT_DEFERRED)
	host.get_parent().add_child(scene)


func _return(action: String, previous: Dictionary) -> void:
	if not scene: return
	scene.free()
	scene = null
	get_tree().quit_on_go_back = back_default
	host.process_mode = Node.PROCESS_MODE_INHERIT
	host.show()
	host.configure_scale()
	if store and store.db: _refresh()
	if action in ["new","retry"] and not %Play.disabled:
		_launch(MAP, Generator.start(Level, history, previous if action == "retry" else {}))
