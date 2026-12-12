extends CharacterBody3D

signal inspected(target: Node)

@export var walk_speed := 3.0
@export var look_sensitivity := 0.003
@export_node_path("Control") var controls_path := NodePath("../HUD/MobileControls")
@export var inspection_enabled := true

var _input_enabled := true

@onready var camera: Camera3D = $Camera3D
@onready var inspect_ray: RayCast3D = $Camera3D/InspectRay
@onready var controls = get_node(controls_path)
@onready var hand_animation: AnimationPlayer = $Camera3D/Hands/arms_rig/AnimationPlayer


func _ready() -> void:
	hand_animation.play("relax")
	inspect_ray.add_exception(self)
	controls.look_dragged.connect(_look_around)
	controls.inspect_pressed.connect(_inspect)


func _physics_process(delta: float) -> void:
	if not _input_enabled:
		return
	var stick: Vector2 = controls.move_input
	var direction := transform.basis * Vector3(stick.x, 0, stick.y)

	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed

	if not is_on_floor():
		velocity += get_gravity() * delta

	move_and_slide()


func _look_around(amount: Vector2) -> void:
	if not _input_enabled:
		return
	rotate_y(-amount.x * look_sensitivity)
	camera.rotation.x = clampf(
		camera.rotation.x - amount.y * look_sensitivity,
		deg_to_rad(-80),
		deg_to_rad(80)
	)


func _inspect() -> void:
	if not _input_enabled or not inspection_enabled:
		return
	inspect_ray.force_raycast_update()
	var target := inspect_ray.get_collider() as Node
	if target != null and target.is_in_group("inspectable"):
		if hand_animation.current_animation != "push_R":
			hand_animation.play("push_R", 0.08)
			hand_animation.queue("relax")
		if inspected.has_connections():
			inspected.emit(target)
		else:
			controls.show_feedback(target.name.capitalize())
	else:
		controls.show_feedback("Aim at a nearby object to inspect it.")


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	velocity = Vector3.ZERO
	controls.set_input_enabled(enabled)
