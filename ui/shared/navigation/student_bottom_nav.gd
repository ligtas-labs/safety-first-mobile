extends PanelContainer

signal destination_requested(destination: String)

@onready var tabs: HBoxContainer = $Tabs

func _ready() -> void:
	for tab: Button in tabs.get_children():
		tab.pressed.connect(destination_requested.emit.bind(str(tab.name)))

func select_destination(destination: String) -> void:
	for tab: Button in tabs.get_children():
		tab.set_pressed_no_signal(str(tab.name) == destination)
