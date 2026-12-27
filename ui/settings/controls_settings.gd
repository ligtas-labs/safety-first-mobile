extends VBoxContainer
## Reusable Controls preferences panel shared by Account Settings and Pause Menu.

@export var dark_surface := false

@onready var sensitivity_label: Label = $SensitivityLabel
@onready var sensitivity_slider: HSlider = $SensitivityRow/Slider
@onready var sensitivity_value: Label = $SensitivityRow/ValueBox/Value
@onready var sensitivity_hint: Label = $SensitivityHint
@onready var reset_button: Button = $ResetControls

const SPEAKER = preload("res://ui/settings/speaker.svg")
const MUTED = preload("res://ui/settings/muted.svg")
var _audible := {}
var _syncing := false


func _ready() -> void:
	sensitivity_slider.min_value = 25.0
	sensitivity_slider.max_value = 250.0
	sensitivity_slider.step = 5.0
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	for row in $Sound.get_children():
		var bus := str(row.name)
		var title: String = {"Master": "Master volume", "Effects": "Sound effects"}.get(bus, bus)
		row.get_node("Level/Heading/Channel").text = title
		row.get_node("Level/Slider").accessibility_name = title
		row.get_node("Level/Slider").value_changed.connect(_volume_changed.bind(bus))
		row.get_node("Mute").pressed.connect(_toggle_mute.bind(bus))
		if dark_surface:
			row.get_node("Level/Heading/Channel").add_theme_color_override("font_color", Color("eef5ff"))
			row.get_node("Level/Heading/Value").add_theme_color_override("font_color", Color("ffc438"))
	if dark_surface:
		resized.connect(_fit_channels)
		_fit_channels()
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


func _fit_channels() -> void:
	$Sound.columns = 2 if size.x >= 520 else 1


func _apply_dark_surface() -> void:
	sensitivity_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	sensitivity_hint.add_theme_color_override("font_color", Color(0.7, 0.78, 0.88, 1.0))
	reset_button.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 1.0))
	for control in [reset_button, $Actions/Captions]:
		control.add_theme_color_override("font_color", Color("eef5ff"))
		for state in ["normal", "hover", "pressed", "focus"]:
			control.add_theme_stylebox_override(state, $SensitivityRow/ValueBox.get_theme_stylebox("panel"))


func refresh() -> void:
	var manager := _settings()
	if manager == null:
		return
	_syncing = true
	var percent: int = manager.look_sensitivity_percent()
	sensitivity_slider.value = float(percent)
	sensitivity_value.text = "%d%%" % percent
	$Actions/Captions.select(1 if manager.caption_language == "fil" else 0)
	for row in $Sound.get_children():
		var volume: int = manager.volumes[str(row.name)]
		row.get_node("Level/Slider").set_value_no_signal(volume)
		if volume > 0:
			_audible[str(row.name)] = volume
		var mute: Button = row.get_node("Mute")
		mute.icon = SPEAKER if volume > 0 else MUTED
		mute.tooltip_text = ("Mute " if volume > 0 else "Unmute ") + row.get_node("Level/Heading/Channel").text
		mute.accessibility_name = mute.tooltip_text
		row.get_node("Level/Heading/Value").text = "%d%%" % volume
	_syncing = false


func _toggle_mute(bus: String) -> void:
	var manager := _settings()
	manager.set_volume(bus, 0 if manager.volumes[bus] > 0 else _audible.get(bus, manager.MIX[bus]))


func _volume_changed(value: float, bus: String) -> void:
	_settings().set_volume(bus, roundi(value))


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
