extends VBoxContainer
## Reusable Controls & Appearance preferences panel shared by Account Settings and Pause Menu.
## Supports showing all sections ("all") or a single folder tab ("controls" / "appearance").

@onready var controls_section: VBoxContainer = $ControlsSection
@onready var appearance_section: VBoxContainer = $AppearanceSection
@onready var sensitivity_slider: HSlider = $ControlsSection/SensitivityRow/Slider
@onready var sensitivity_value: Label = $ControlsSection/SensitivityRow/Value
@onready var invert_toggle: CheckButton = $ControlsSection/InvertY
@onready var tone_row: HBoxContainer = $AppearanceSection/SkinToneRow/Swatches
@onready var selected_tone_label: Label = $AppearanceSection/SkinToneHeader/SelectedTone
@onready var reset_button: Button = $ControlsSection/ResetControls

var active_section := "all"
var _syncing := false


func _ready() -> void:
	sensitivity_slider.min_value = 25.0
	sensitivity_slider.max_value = 250.0
	sensitivity_slider.step = 5.0
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	invert_toggle.toggled.connect(_on_invert_toggled)
	reset_button.pressed.connect(_on_reset_pressed)
	_build_skin_tone_buttons()
	var manager := _settings()
	if manager != null:
		manager.settings_changed.connect(refresh)
	set_section(active_section)
	refresh()


func set_section(section: String) -> void:
	active_section = section
	if not is_node_ready():
		return
	controls_section.visible = section in ["all", "controls"]
	appearance_section.visible = section in ["all", "appearance"]


func refresh() -> void:
	var manager := _settings()
	if manager == null:
		return
	_syncing = true
	var percent: int = manager.look_sensitivity_percent()
	sensitivity_slider.value = float(percent)
	sensitivity_value.text = "%d%%" % percent
	invert_toggle.button_pressed = manager.invert_y
	for button in tone_row.get_children():
		if button is Button:
			button.set_pressed_no_signal(button.get_index() == manager.skin_tone)
	var tones: Array = manager.SKIN_TONES
	if manager.skin_tone >= 0 and manager.skin_tone < tones.size():
		selected_tone_label.text = str(tones[manager.skin_tone].label)
	_syncing = false


func _build_skin_tone_buttons() -> void:
	var manager := _settings()
	var tones: Array = manager.SKIN_TONES if manager != null else []
	for index in tone_row.get_child_count():
		var button := tone_row.get_child(index) as Button
		if button == null:
			continue
		if index < tones.size():
			var tone: Dictionary = tones[index]
			button.tooltip_text = str(tone.label)
			button.accessibility_name = "Hand skin tone: " + str(tone.label)
			var normal := StyleBoxFlat.new()
			normal.bg_color = tone.color
			normal.set_corner_radius_all(8)
			normal.set_border_width_all(2)
			normal.border_color = Color(0.18, 0.24, 0.32, 0.55)
			var selected := normal.duplicate() as StyleBoxFlat
			selected.set_border_width_all(3)
			selected.border_color = Color(0.02, 0.39, 0.39, 1.0)
			button.add_theme_stylebox_override("normal", normal)
			button.add_theme_stylebox_override("hover", selected)
			button.add_theme_stylebox_override("pressed", selected)
			button.add_theme_stylebox_override("hover_pressed", selected)
		button.toggled.connect(_on_tone_toggled.bind(index))


func _on_sensitivity_changed(value: float) -> void:
	sensitivity_value.text = "%d%%" % roundi(value)
	if _syncing:
		return
	var manager := _settings()
	if manager != null:
		manager.set_look_sensitivity_percent(value)


func _on_invert_toggled(enabled: bool) -> void:
	if _syncing:
		return
	var manager := _settings()
	if manager != null:
		manager.set_invert_y(enabled)


func _on_tone_toggled(pressed: bool, index: int) -> void:
	if _syncing or not pressed:
		return
	var manager := _settings()
	if manager != null:
		manager.set_skin_tone(index)


func _on_reset_pressed() -> void:
	var manager := _settings()
	if manager != null:
		manager.reset_controls()


func _settings() -> Node:
	if get_tree() == null:
		return null
	return get_tree().root.get_node_or_null("SettingsManager")
