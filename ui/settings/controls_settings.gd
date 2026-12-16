extends VBoxContainer
## Reusable Controls preferences panel shared by Account Settings and Pause Menu.

@export var dark_surface := false

@onready var sensitivity_label: Label = $SensitivityLabel
@onready var sensitivity_slider: HSlider = $SensitivityRow/Slider
@onready var sensitivity_value: Label = $SensitivityRow/ValueBox/Value
@onready var sensitivity_hint: Label = $SensitivityHint
@onready var reset_button: Button = $ResetControls

var _syncing := false


func _ready() -> void:
	sensitivity_slider.min_value = 25.0
	sensitivity_slider.max_value = 250.0
	sensitivity_slider.step = 5.0
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	$Sound/Channel.item_selected.connect(func(_index): refresh())
	$Sound/Slider.value_changed.connect(_volume_changed)
	$Actions/Captions.item_selected.connect(func(index):
		_settings().set_caption_language("fil" if index == 1 else "en")
	)
	reset_button.pressed.connect(_on_reset_pressed)
	if dark_surface:
		_apply_dark_surface()
	var manager := _settings()
	if manager != null:
		manager.settings_changed.connect(refresh)
	refresh()


func _apply_dark_surface() -> void:
	sensitivity_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	sensitivity_hint.add_theme_color_override("font_color", Color(0.7, 0.78, 0.88, 1.0))
	reset_button.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 1.0))
	for control in [reset_button, $Actions/Captions, $Sound/Channel]:
		control.add_theme_color_override("font_color", Color("eef5ff"))
		for state in ["normal", "hover", "pressed", "focus"]:
			control.add_theme_stylebox_override(state, $Sound/ValueBox.get_theme_stylebox("panel"))


func refresh() -> void:
	var manager := _settings()
	if manager == null:
		return
	_syncing = true
	var percent: int = manager.look_sensitivity_percent()
	sensitivity_slider.value = float(percent)
	sensitivity_value.text = "%d%%" % percent
	$Actions/Captions.select(1 if manager.caption_language == "fil" else 0)
	var volume: int = manager.volumes[_bus()]
	$Sound/Slider.value = volume
	$Sound/ValueBox/Value.text = "%d%%" % volume
	_syncing = false


func _bus() -> String:
	return ["Master", "Interface", "Effects", "Ambience", "Dialogue", "Music"][$Sound/Channel.selected]


func _volume_changed(value: float) -> void:
	if not _syncing:
		_settings().set_volume(_bus(), roundi(value))


func _on_sensitivity_changed(value: float) -> void:
	sensitivity_value.text = "%d%%" % roundi(value)
	if _syncing:
		return
	var manager := _settings()
	if manager != null:
		manager.set_look_sensitivity_percent(value)


func _on_reset_pressed() -> void:
	var manager := _settings()
	if manager != null:
		manager.reset_controls()


func _settings() -> Node:
	if get_tree() == null:
		return null
	return get_tree().root.get_node_or_null("SettingsManager")
