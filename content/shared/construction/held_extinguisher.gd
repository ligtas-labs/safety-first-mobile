extends Node3D
## First-person 3D fire extinguisher held in front of the player camera during Fire T-PASS.
## Animates the yellow pull pin twisting & sliding out, top squeeze lever depressing,
## nozzle aiming & sweeping left/right, and a live 3D white foam/CO2 spray stream.

@onready var rig: Node3D = $Rig
@onready var pin_ring: Node3D = $Rig/PinPivot
@onready var top_lever: Node3D = $Rig/LeverPivot
@onready var nozzle: Node3D = $Nozzle
@onready var hose: Node3D = $Hose
@onready var foam_particles: CPUParticles3D = $Nozzle/FoamSpray
@onready var camera: Camera3D = get_parent() as Camera3D
@onready var rig_home := rig.position
@onready var nozzle_home := nozzle.position

var _aim_point: Vector3


func _ready() -> void:
	reset_pose()


func reset_pose() -> void:
	rig.position = rig_home
	nozzle.position = nozzle_home
	nozzle.hide()
	hose.hide()
	set_squeezing(false)
	set_pull_progress(0.0)
	set_twist_progress(0.0)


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


func aim_at(point: Vector3) -> void:
	_aim_point = point
	nozzle.show()
	hose.show()
	refresh_aim()


func nozzle_pose(origin: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, origin).looking_at(_aim_point)


func refresh_aim() -> void:
	nozzle.look_at(_aim_point)
	var speed := foam_particles.global_position.distance_to(_aim_point) / foam_particles.lifetime
	foam_particles.initial_velocity_min = speed
	foam_particles.initial_velocity_max = speed
	# Curve from the valve down to the back of the rotating nozzle.
	var start := to_local($Rig/Coupling.global_position)
	var end := nozzle.position
	var a := start
	for link in hose.get_children():
		var t := float(link.get_index() + 1) / hose.get_child_count()
		var b := start.bezier_interpolate(start + Vector3(-0.085, -0.04, 0),
			end + nozzle.basis.z * 0.13 + Vector3(0.26, -0.60, 0), end, t)
		link.position = (a + b) * 0.5
		link.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b))).scaled_local(
			Vector3(1.0, a.distance_to(b) + 0.006, 1.0))
		a = b


func set_squeezing(active: bool) -> void:
	top_lever.rotation_degrees.z = -18.0 if active else 0.0
	foam_particles.emitting = active
