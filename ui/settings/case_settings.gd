extends PanelContainer

signal back

const Progress = preload("res://systems/levels/case_progress.gd")
var summary: String
@onready var prefs := get_node("/root/SettingsManager")


func _ready() -> void:
	%Back.pressed.connect(back.emit)
	for tab in [%Audio, %Graphics, %ControlsTab, %Gameplay]:
		tab.pressed.connect(_select.bind(tab))
	%Shadows.toggled.connect(_save)
	%AA.toggled.connect(_save)
	%Clouds.toggled.connect(_save)


func open(run: Dictionary) -> void:
	%Clouds.set_pressed_no_signal(prefs.clouds)
	summary = "Case progress   %d / %d" % [Progress.completed(run), Progress.TASKS.size() - 1]
	%Task.text = Progress.next_task(run)
	%Controls.refresh()
	%Shadows.set_pressed_no_signal(prefs.shadows)
	%AA.set_pressed_no_signal(prefs.anti_aliasing)
	show()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select(%Audio)


func _select(selected: Button) -> void:
	for tab in [%Audio, %Graphics, %ControlsTab, %Gameplay]:
		tab.set_pressed_no_signal(tab == selected)
	%Scroll.scroll_vertical = 0
	%Heading.text = summary if selected == %Gameplay else selected.text
	%Task.visible = selected == %Gameplay
	%Controls.visible = selected != %Graphics
	for field in ["SensitivityLabel", "SensitivityRow", "ResetControls"]:
		%Controls.get_node(field).visible = selected == %ControlsTab
	%Controls.get_node("Actions").visible = selected == %Gameplay
	%Controls.get_node("Sound").visible = selected == %Audio
	for option in [%Shadows, %AA, %Clouds]:
		option.visible = selected == %Graphics


func _save(_enabled: bool) -> void:
	prefs.set_graphics(%Shadows.button_pressed, %AA.button_pressed, %Clouds.button_pressed)
