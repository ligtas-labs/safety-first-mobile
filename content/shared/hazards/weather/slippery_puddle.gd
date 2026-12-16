extends StaticBody3D
## Walkable rainwater puddle hazard.
## Lives on collision_layer = 2 so the HIRAC CaptureRay (mask 3) can photograph it,
## while the Player (mask 1) walks right across it and experiences slower, slippery physics.

@onready var slip_zone: Area3D = $SlipZone
var _tracked_bodies: Array[Node] = []


func _ready() -> void:
	slip_zone.body_entered.connect(_on_body_entered)
	slip_zone.body_exited.connect(_on_body_exited)
	visibility_changed.connect(_on_visibility_changed)


func _on_body_entered(body: Node) -> void:
	if not visible:
		return
	if body != null and body.has_method("enter_slippery_surface"):
		if not _tracked_bodies.has(body):
			_tracked_bodies.append(body)
			body.enter_slippery_surface()


func _on_body_exited(body: Node) -> void:
	if body != null and _tracked_bodies.has(body):
		_tracked_bodies.erase(body)
		if body.has_method("exit_slippery_surface"):
			body.exit_slippery_surface()


func _on_visibility_changed() -> void:
	if not visible:
		for body in _tracked_bodies:
			if is_instance_valid(body) and body.has_method("exit_slippery_surface"):
				body.exit_slippery_surface()
		_tracked_bodies.clear()
	if slip_zone != null:
		slip_zone.set_deferred("monitoring", visible)
