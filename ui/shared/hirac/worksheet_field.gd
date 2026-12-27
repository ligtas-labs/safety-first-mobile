extends PanelContainer

@onready var _caption_width: float = $Row/Caption.custom_minimum_size.x


func set_stacked(stacked: bool) -> void:
	$Row.vertical = stacked
	$Row/Caption.custom_minimum_size.x = 0.0 if stacked else _caption_width
