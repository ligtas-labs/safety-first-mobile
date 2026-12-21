extends PanelContainer

signal back

const Progress = preload("res://systems/levels/case_progress.gd")
var summary: String
@onready var prefs := get_node("/root/SettingsManager")


func _ready() -> void:
	%Back.pressed.connect(back.emit)
	for tab in [%General, %Audio, %Graphics]:
		tab.pressed.connect(_select.bind(tab))
	%Shadows.toggled.connect(_save)
	%AA.toggled.connect(_save)


func open(run: Dictionary) -> void:
	summary = "Case progress   %d / %d" % [Progress.completed(run), Progress.TASKS.size() - 1]
	%Task.text = Progress.next_task(run)
	%Controls.refresh()
	%Shadows.set_pressed_no_signal(prefs.shadows)
	%AA.set_pressed_no_signal(prefs.anti_aliasing)
	show()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select(%General)


func _select(selected: Button) -> void:
	for tab in [%General, %Audio, %Graphics]:
		tab.set_pressed_no_signal(tab == selected)
	%Scroll.scroll_vertical = 0
	%Heading.text = summary if selected == %General else ("Volume" if selected == %Audio else "Graphics")
	%Task.visible = selected == %General
	%Controls.visible = selected != %Graphics
	for field in ["SensitivityLabel", "SensitivityRow", "ResetControls", "Actions"]:
		%Controls.get_node(field).visible = selected == %General
	%Controls.get_node("Sound").visible = selected == %Audio
	%Shadows.visible = selected == %Graphics
	%AA.visible = selected == %Graphics


func _save(_enabled: bool) -> void:
	prefs.set_graphics(%Shadows.button_pressed, %AA.button_pressed)
