extends Node3D
## First-person 3D fire extinguisher held in front of the player camera during Fire T-PASS.
## Animates the yellow pull pin twisting & sliding out, top squeeze lever depressing,
## nozzle aiming & sweeping left/right, and a live 3D white foam/CO2 spray stream.

@onready var rig: Node3D = $Rig
@onready var pin_ring: Node3D = $Rig/PinPivot
@onready var top_lever: Node3D = $Rig/LeverPivot
@onready var foam_particles: CPUParticles3D = $Rig/Nozzle/FoamSpray

var _base_pos := Vector3(0.26, -0.34, -0.58)
var _base_rot := Vector3(4.0, -14.0, 0.0)
var _aim_offset := Vector2.ZERO
var _squeezing := false


func _ready() -> void:
	reset_pose()


func reset_pose() -> void:
	_aim_offset = Vector2.ZERO
	_squeezing = false
	if rig != null:
		rig.position = _base_pos
		rig.rotation_degrees = _base_rot
	if pin_ring != null:
		pin_ring.visible = true
		pin_ring.position = Vector3(-0.025, 0.398, 0.022)
		pin_ring.rotation_degrees = Vector3.ZERO
	if top_lever != null:
		top_lever.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	if foam_particles != null:
		foam_particles.emitting = false


func set_twist_progress(p: float) -> void:
	if pin_ring != null:
		pin_ring.visible = true
		# Visually twist the yellow safety pin ring 360 degrees in real time!
		pin_ring.rotation_degrees.z = p * 360.0
		pin_ring.rotation_degrees.x = sin(p * PI) * 28.0


func set_pull_progress(p: float) -> void:
	if pin_ring != null:
		pin_ring.position = Vector3(-0.025 - p * 0.14, 0.398 + p * 0.02, 0.022)
		pin_ring.visible = p < 0.98


func set_aim_offset(norm_xy: Vector2) -> void:
	_aim_offset = Vector2(clampf(norm_xy.x, -1.0, 1.0), clampf(norm_xy.y, -1.0, 1.0))
	if rig != null:
		rig.position = _base_pos + Vector3(_aim_offset.x * 0.14, -_aim_offset.y * 0.06, 0.0)
		rig.rotation_degrees = _base_rot + Vector3(-_aim_offset.y * 14.0, -_aim_offset.x * 26.0, -_aim_offset.x * 8.0)


func set_squeezing(active: bool) -> void:
	_squeezing = active
	if top_lever != null:
		top_lever.rotation_degrees.z = -18.0 if active else 0.0
	if foam_particles != null:
		foam_particles.emitting = active
