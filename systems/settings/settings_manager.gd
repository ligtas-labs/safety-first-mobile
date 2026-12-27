extends Node
## Shared player preferences (controls & appearance).
## Persists locally via ConfigFile and applies immediately without touching attempt saves.

const SettingsRepository := preload("res://systems/settings/settings_repository.gd")

signal graphics_changed
signal settings_changed
signal look_sensitivity_changed(value: float)
signal invert_y_changed(enabled: bool)
signal skin_tone_changed(index: int)

const DEFAULT_LOOK_SENSITIVITY := 0.003
const MIN_LOOK_SENSITIVITY := 0.00075
const MAX_LOOK_SENSITIVITY := 0.0075

const SKIN_TONES: Array[Dictionary] = [
	{"id": "light_warm", "label": "Light warm", "color": Color("d8a382")},
	{"id": "medium_warm", "label": "Medium warm", "color": Color("bf8059")},
	{"id": "tan", "label": "Tan", "color": Color("a86547")},
	{"id": "brown", "label": "Brown", "color": Color("884930")},
	{"id": "deep_brown", "label": "Deep brown", "color": Color("6e3b28")},
]

const MIX := {"Master": 90, "Interface": 72, "Effects": 83, "Ambience": 62, "Dialogue": 100, "Music": 68}
var volumes := MIX.duplicate()
var caption_language := "en"

var clouds := true
var shadows := true
var anti_aliasing := false

const DEFAULTS := {
	"graphics": {"clouds": true, "shadows": true, "anti_aliasing": false},
	"sound": MIX,
	"captions": {"language": "en"},
	"controls": {
		"look_sensitivity": DEFAULT_LOOK_SENSITIVITY,
		"invert_y": false,
	},
	"appearance": {
		"skin_tone": 1,
	},
}

var repository := SettingsRepository.new()
var look_sensitivity: float = DEFAULT_LOOK_SENSITIVITY
var invert_y: bool = false
var skin_tone: int = 1


func _ready() -> void:
	reload()


func reload(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		repository = SettingsRepository.new(custom_path)
	var loaded := repository.load_settings(DEFAULTS)
	clouds = loaded.graphics.clouds
	shadows = loaded.graphics.shadows
	anti_aliasing = loaded.graphics.anti_aliasing
	graphics_changed.emit()
	volumes = loaded.sound
	for bus in MIX:
		volumes[bus] = clampi(int(volumes[bus]), 0, 100)
	caption_language = "fil" if loaded.captions.language == "fil" else "en"
	var controls: Dictionary = loaded.get("controls", {})
	var appearance: Dictionary = loaded.get("appearance", {})
	look_sensitivity = clampf(
		float(controls.get("look_sensitivity", DEFAULT_LOOK_SENSITIVITY)),
		MIN_LOOK_SENSITIVITY,
		MAX_LOOK_SENSITIVITY
	)
	invert_y = bool(controls.get("invert_y", false))
	skin_tone = clampi(int(appearance.get("skin_tone", 1)), 0, SKIN_TONES.size() - 1)
	settings_changed.emit()


func set_look_sensitivity(value: float) -> void:
	var clamped := clampf(value, MIN_LOOK_SENSITIVITY, MAX_LOOK_SENSITIVITY)
	if is_equal_approx(clamped, look_sensitivity):
		return
	look_sensitivity = clamped
	_persist()
	look_sensitivity_changed.emit(look_sensitivity)
	settings_changed.emit()


func look_sensitivity_percent() -> int:
	return roundi((look_sensitivity / DEFAULT_LOOK_SENSITIVITY) * 100.0)


func set_look_sensitivity_percent(percent: float) -> void:
	set_look_sensitivity((percent / 100.0) * DEFAULT_LOOK_SENSITIVITY)


func set_invert_y(enabled: bool) -> void:
	if enabled == invert_y:
		return
	invert_y = enabled
	_persist()
	invert_y_changed.emit(invert_y)
	settings_changed.emit()


func set_skin_tone(index: int) -> void:
	var clamped := clampi(index, 0, SKIN_TONES.size() - 1)
	if clamped == skin_tone:
		return
	skin_tone = clamped
	_persist()
	skin_tone_changed.emit(skin_tone)
	settings_changed.emit()


func skin_tone_color() -> Color:
	return SKIN_TONES[clampi(skin_tone, 0, SKIN_TONES.size() - 1)].color


func reset_controls() -> void:
	look_sensitivity = DEFAULT_LOOK_SENSITIVITY
	invert_y = false
	_persist()
	look_sensitivity_changed.emit(look_sensitivity)
	invert_y_changed.emit(invert_y)
	settings_changed.emit()


func set_volume(bus: String, value: int) -> void:
	if MIX.has(bus):
		volumes[bus] = clampi(value, 0, 100)
		_persist()
		settings_changed.emit()


func set_caption_language(language: String) -> void:
	caption_language = "fil" if language == "fil" else "en"
	_persist()
	settings_changed.emit()


func set_graphics(show_shadows: bool, smooth_edges: bool, show_clouds: bool = clouds) -> void:
	clouds = show_clouds
	shadows = show_shadows
	anti_aliasing = smooth_edges
	_persist()
	graphics_changed.emit()
	settings_changed.emit()


func _persist() -> bool:
	return repository.save_settings({
		"sound": volumes,
		"graphics": {"clouds": clouds, "shadows": shadows, "anti_aliasing": anti_aliasing},
		"captions": {"language": caption_language},
		"controls": {
			"look_sensitivity": look_sensitivity,
			"invert_y": invert_y,
		},
		"appearance": {
			"skin_tone": skin_tone,
		},
	})
