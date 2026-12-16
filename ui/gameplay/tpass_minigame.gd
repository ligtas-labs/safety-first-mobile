extends ColorRect
## 5-step T-PASS Fire Extinguisher touch & haptic minigame controller.

signal completed
signal cancelled

const STEPS := [
	{"badge": "T", "title": "TWIST THE PIN", "hint": "Trace around the curved arrow to twist and break the tamper seal."},
	{"badge": "P", "title": "PULL THE PIN", "hint": "Drag across the arrow to pull the safety pin free."},
	{"badge": "A", "title": "AIM AT THE BASE", "hint": "Drag and hold the nozzle reticle on the base of the fire."},
	{"badge": "S", "title": "SQUEEZE THE HANDLE", "hint": "Press and hold the center pad to discharge the extinguisher."},
	{"badge": "S", "title": "SWEEP SIDE TO SIDE", "hint": "Drag side to side across the base until the fire is out!"},
]

@onready var badges_row: HBoxContainer = $Center/Card/Stack/StepsRow
@onready var step_title: Label = $Center/Card/Stack/StepTitle
@onready var step_hint: Label = $Center/Card/Stack/StepHint
@onready var gesture_pad: Control = $Center/Card/Stack/PadFrame/GesturePad
@onready var progress_bar: ProgressBar = $Center/Card/Stack/ProgressBar
@onready var close_btn: Button = $Center/Card/Stack/Header/CloseBtn

var current_step := 0


func _ready() -> void:
	gesture_pad.step_progressed.connect(_on_step_progressed)
	gesture_pad.step_completed.connect(_on_step_completed)
	close_btn.pressed.connect(func():
		hide()
		cancelled.emit()
	)


func open_minigame() -> void:
	current_step = 0
	show()
	_apply_step()


func _apply_step() -> void:
	var info: Dictionary = STEPS[current_step]
	step_title.text = "%s — %s" % [info.badge, info.title]
	step_hint.text = info.hint
	progress_bar.value = 0.0
	gesture_pad.reset_step(current_step)
	for i in range(badges_row.get_child_count()):
		var pill := badges_row.get_child(i) as PanelContainer
		if pill != null:
			if i < current_step:
				pill.modulate = Color(0.28, 0.92, 0.56, 1.0)
			elif i == current_step:
				pill.modulate = Color(1.0, 0.80, 0.16, 1.0)
			else:
				pill.modulate = Color(0.55, 0.60, 0.68, 0.72)


func _on_step_progressed(_idx: int, ratio: float) -> void:
	progress_bar.value = ratio * 100.0


func _on_step_completed(_idx: int) -> void:
	current_step += 1
	if current_step >= STEPS.size():
		hide()
		completed.emit()
		return
	_apply_step()
