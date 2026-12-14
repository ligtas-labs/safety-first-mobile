extends RefCounted
## Local offline persistence for player preferences, isolated from attempt saves.

const DEFAULT_PATH := "user://player_settings.cfg"

var path := DEFAULT_PATH


func _init(custom_path: String = DEFAULT_PATH) -> void:
	path = custom_path


func load_settings(defaults: Dictionary) -> Dictionary:
	var result := defaults.duplicate(true)
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return result
	for section in defaults:
		if not defaults[section] is Dictionary:
			continue
		for key in defaults[section]:
			if config.has_section_key(section, key):
				result[section][key] = config.get_value(section, key, defaults[section][key])
	return result


func save_settings(data: Dictionary) -> bool:
	var config := ConfigFile.new()
	for section in data:
		if not data[section] is Dictionary:
			continue
		for key in data[section]:
			config.set_value(section, key, data[section][key])
	return config.save(path) == OK
