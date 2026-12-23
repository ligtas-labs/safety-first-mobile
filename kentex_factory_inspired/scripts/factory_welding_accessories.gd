
@tool
extends EditorScript

const MAT_PATH = "res://kentex_factory_inspired/materials/"
const MODEL_PATH = "res://kentex_factory_inspired/models/"

var materials: Dictionary = {}


func _run() -> void:
	var root = EditorInterface.get_edited_scene_root()

	if root == null or root.name != "KentexFactory":
		push_error("Open KentexFactory first.")
		return

	var group = root.get_node_or_null(
		"MaintenanceArea/WeldingAccessories"
	)

	var machine = root.get_node_or_null(
		"MaintenanceArea/WeldingEquipment/WeldingMachine01"
	) as Node3D

	if group == null or machine == null:
		push_error("Welding machine or accessories group missing.")
		return

	if group.get_child_count() > 0:
		push_error("WeldingAccessories already contains nodes.")
		return

	var model = Node3D.new()
	model.name = "IndustrialWeldingAccessories"

	var rubber = "conveyor_rubber.tres"
	var dark = "machine_dark_metal.tres"
	var steel = "machine_polished_steel.tres"
	var yellow = "safety_yellow.tres"

	# Electrode cable.
	var electrode_points = PackedVector3Array([
		Vector3(-0.09, 0.12, 0.34),
		Vector3(-0.09, 0.05, 0.43),
		Vector3(-0.20, 0.02, 0.50),
		Vector3(-0.40, 0.02, 0.48),
		Vector3(-0.55, 0.02, 0.30),
		Vector3(-0.48, 0.02, 0.10),
		Vector3(-0.25, 0.02, 0.05),
		Vector3(-0.10, 0.02, 0.20),
		Vector3(-0.20, 0.02, 0.38),
		Vector3(-0.48, 0.02, 0.40),
		Vector3(-0.72, 0.02, 0.20),
		Vector3(-0.80, 0.04, 0.05)
	])

	_cable(model, "ElectrodeCable",
		electrode_points, rubber)

	# Ground cable.
	var ground_points = PackedVector3Array([
		Vector3(0.09, 0.12, 0.34),
		Vector3(0.12, 0.05, 0.43),
		Vector3(0.28, 0.02, 0.48),
		Vector3(0.48, 0.02, 0.40),
		Vector3(0.55, 0.02, 0.20),
		Vector3(0.45, 0.02, 0.05),
		Vector3(0.25, 0.02, 0.08),
		Vector3(0.20, 0.02, 0.25),
		Vector3(0.40, 0.02, 0.32),
		Vector3(0.65, 0.02, 0.18),
		Vector3(0.75, 0.04, 0.05)
	])

	_cable(model, "GroundCable",
		ground_points, rubber)

	# Electrode holder handle.
	_box(model, "ElectrodeHolderHandle",
		Vector3(0.05, 0.06, 0.18),
		Vector3(-0.80, 0.04, -0.04),
		rubber)

	_box(model, "HandleAccent",
		Vector3(0.05, 0.01, 0.10),
		Vector3(-0.80, 0.08, -0.04),
		yellow)

	_box(model, "HolderHead",
		Vector3(0.07, 0.07, 0.08),
		Vector3(-0.80, 0.05, -0.16),
		dark)

	_box(model, "HolderLever",
		Vector3(0.04, 0.02, 0.14),
		Vector3(-0.80, 0.10, -0.09),
		dark)

	# Welding electrode.
	_rod(model, "WeldingElectrode",
		Vector3(-0.80, 0.05, -0.16),
		Vector3(-1.10, 0.03, -0.16),
		0.004, steel)

	# Ground clamp.
	_box(model, "ClampHandle01",
		Vector3(0.04, 0.04, 0.15),
		Vector3(0.72, 0.04, -0.03),
		dark)

	_box(model, "ClampHandle02",
		Vector3(0.04, 0.04, 0.15),
		Vector3(0.78, 0.04, -0.03),
		dark)

	_box(model, "ClampJaw01",
		Vector3(0.03, 0.05, 0.07),
		Vector3(0.72, 0.04, -0.13),
		steel)

	_box(model, "ClampJaw02",
		Vector3(0.03, 0.05, 0.07),
		Vector3(0.78, 0.04, -0.13),
		steel)

	_box(model, "ClampPivot",
		Vector3(0.10, 0.04, 0.04),
		Vector3(0.75, 0.04, -0.08),
		steel)

	# Save reusable scene.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack welding accessories.")
		return

	var path = MODEL_PATH + "industrial_welding_accessories.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save welding accessories.")
		return

	var saved = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved == null:
		push_error("Could not reload welding accessories.")
		return

	var instance = saved.instantiate()
	instance.name = "WeldingAccessories01"

	group.add_child(instance)
	instance.owner = root

	# Align accessories with the welding machine.
	instance.global_transform = machine.global_transform

	EditorInterface.mark_scene_as_unsaved()

	print("Welding cables generated.")
	print("Electrode holder and ground clamp generated.")
	print("Welding accessories generation completed.")


func _material(file: String) -> Material:
	if materials.has(file):
		return materials[file]

	var path = MAT_PATH + file

	if ResourceLoader.exists(path):
		materials[file] = load(path)
		return materials[file]

	push_warning("Missing material: " + file)
	return null


func _box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: String
) -> void:
	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = BoxMesh.new()
	mesh.size = size

	node.mesh = mesh
	node.position = pos
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent


func _rod(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	radius: float,
	mat: String
) -> void:
	var direction = end - start

	if direction.length() < 0.001:
		return

	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	mesh.radial_segments = 8
	mesh.rings = 1

	node.mesh = mesh
	node.position = (start + end) / 2.0
	node.quaternion = Quaternion(
		Vector3.UP,
		direction.normalized()
	)

	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent


func _cable(
	parent: Node3D,
	node_name: String,
	points: PackedVector3Array,
	mat: String
) -> void:
	var cable = Node3D.new()
	cable.name = node_name

	parent.add_child(cable)
	cable.owner = parent

	for i in range(points.size() - 1):
		_rod(cable, "CableSegment",
			points[i], points[i + 1],
			0.012, mat)

	# Rounded joints between cable segments.
	for i in range(1, points.size() - 1):
		var joint = MeshInstance3D.new()
		joint.name = "CableJoint"

		var mesh = SphereMesh.new()
		mesh.radius = 0.012
		mesh.height = 0.024
		mesh.radial_segments = 8
		mesh.rings = 4

		joint.mesh = mesh
		joint.position = points[i]
		joint.material_override = _material(mat)

		cable.add_child(joint, true)
		joint.owner = parent

	# Ensure nested segments are saved in the model.
	for child in cable.get_children():
		child.owner = parent
