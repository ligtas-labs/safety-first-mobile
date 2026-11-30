extends Node

@export var student_account_scene: PackedScene

func _ready() -> void:
	add_child(student_account_scene.instantiate())
