extends Node

@export var student_account_scene: PackedScene
@onready var splash: Control = get_node_or_null("LaunchSplash")

var started := false

func _ready() -> void:
	var player := splash.get_node_or_null("AnimationPlayer") as AnimationPlayer if splash else null
	if player == null or not player.has_animation(&"mascot_reveal"):
		finish_splash()
		return
	player.animation_finished.connect(func(_clip: StringName): finish_splash(), CONNECT_ONE_SHOT)
	get_tree().create_timer(1.7).timeout.connect(finish_splash, CONNECT_ONE_SHOT)

func finish_splash() -> void:
	if started:
		return
	started = true
	if is_instance_valid(splash):
		splash.hide()
		splash.queue_free()
	add_child(student_account_scene.instantiate())
