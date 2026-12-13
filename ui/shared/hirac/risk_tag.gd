extends Label

@export var include_score := false
@onready var _default_style := theme_type_variation
@onready var _placeholder := text


func show_result(result: Dictionary) -> void:
	match result.get("label", ""):
		"Low":
			theme_type_variation = &"LowRiskTag"
		"Medium":
			theme_type_variation = &"MediumRiskTag"
		"High", "Very High", "Extreme":
			theme_type_variation = &"HighRiskTag"
		_:
			theme_type_variation = _default_style
	if result.is_empty():
		text = _placeholder
	elif include_score:
		text = "%d · %s risk" % [result.score, result.label]
	else:
		text = "%s risk" % result.label
