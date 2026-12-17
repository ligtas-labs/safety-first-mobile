extends StaticBody3D
## Walkable rainwater puddle hazard.
## Lives on collision_layer = 2 so the HIRAC CaptureRay (mask 3) can photograph it,
## while the Player (mask 1) walks right across it and experiences slower, slippery physics.

@onready var slip_zone: Area3D = $SlipZone
var _tracked_bodies: Array[Node] = []
var _age := 2.0
var _step := Vector3.INF
@onready var half_size: Vector2 = $Puddle.mesh.size * 0.5
@onready var water: ShaderMaterial = $Puddle.get_active_material(0)


func _ready() -> void:
	slip_zone.body_entered.connect(_on_body_entered)
	slip_zone.body_exited.connect(_on_body_exited)
	visibility_changed.connect(_on_visibility_changed)


func set_rainfall(enabled: bool) -> void:
	water.set_shader_parameter("rainfall", enabled)


func _process(delta: float) -> void:
	if _age < 1.1:
		_age += delta
		water.set_shader_parameter("age", _age)
	if _tracked_bodies.is_empty():
		return
	var point: Vector3 = $Puddle.to_local(_tracked_bodies[0].global_position)
	if point.distance_squared_to(_step) > 0.45:
		_step = point
		_age = 0
		water.set_shader_parameter("step_point", Vector2(point.x, point.z) / half_size)


func _on_body_entered(body: Node) -> void:
	if not visible:
		return
	if body != null and body.has_method("enter_slippery_surface"):
		if not _tracked_bodies.has(body):
			_step = Vector3.INF
			_tracked_bodies.append(body)
			get_node("/root/AudioManager").at("splash", body.global_position)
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
