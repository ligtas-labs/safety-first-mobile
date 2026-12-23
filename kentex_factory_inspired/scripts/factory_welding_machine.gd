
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
		"MaintenanceArea/WeldingEquipment"
	)

	if group == null:
		push_error("WeldingEquipment group not found.")
		return

	if group.get_child_count() > 0:
		push_error("WeldingEquipment already contains nodes.")
		return

	var model = Node3D.new()
	model.name = "IndustrialWeldingMachine"

	var red = "welding_machine_red.tres"
	var dark = "machine_dark_metal.tres"
	var steel = "machine_polished_steel.tres"
	var rubber = "conveyor_rubber.tres"

	# Main housing.
	_box(model, "MainHousing",
		Vector3(0.35, 0.36, 0.55),
		Vector3(0, 0.22, 0), red)

	# Front and rear panels.
	_box(model, "FrontPanel",
		Vector3(0.33, 0.34, 0.02),
		Vector3(0, 0.22, 0.28), dark)

	_box(model, "RearPanel",
		Vector3(0.33, 0.34, 0.02),
		Vector3(0, 0.22, -0.28), dark)

	# Carrying handle.
	for x in [-0.10, 0.10]:
		_box(model, "HandleSupport",
			Vector3(0.04, 0.05, 0.05),
			Vector3(x, 0.42, 0), dark)

	_box(model, "CarryingHandle",
		Vector3(0.24, 0.04, 0.05),
		Vector3(0, 0.45, 0), rubber)

	# Rubber feet.
	for x in [-0.13, 0.13]:
		for z in [-0.20, 0.20]:
			_box(model, "RubberFoot",
				Vector3(0.06, 0.04, 0.06),
				Vector3(x, 0.02, z), rubber)

	# Side ventilation details.
	for x in [-0.18, 0.18]:
		for i in range(8):
			_box(model, "VentilationSlot",
				Vector3(0.01, 0.12, 0.02),
				Vector3(x, 0.23, -0.18 + i * 0.05),
				dark)

	# Front display.
	_box(model, "DisplayFrame",
		Vector3(0.15, 0.08, 0.02),
		Vector3(-0.05, 0.33, 0.30), steel)

	_box(model, "DisplayScreen",
		Vector3(0.13, 0.06, 0.01),
		Vector3(-0.05, 0.33, 0.32),
		"machine_display.tres")

	# Adjustment knob.
	_cylinder(model, "AdjustmentKnob",
		0.035, 0.03,
		Vector3(0.10, 0.32, 0.32), rubber)

	# Indicator lights.
	_cylinder(model, "PowerIndicator",
		0.012, 0.01,
		Vector3(-0.10, 0.25, 0.31),
		"button_green.tres")

	_cylinder(model, "WarningIndicator",
		0.012, 0.01,
		Vector3(-0.05, 0.25, 0.31),
		"button_red.tres")

	# Cable connection sockets.
	for x in [-0.09, 0.09]:
		_cylinder(model, "CableSocket",
			0.035, 0.03,
			Vector3(x, 0.12, 0.31), steel)

		_cylinder(model, "SocketCenter",
			0.020, 0.02,
			Vector3(x, 0.12, 0.33), dark)

	# Identification plate.
	_box(model, "IdentificationPlate",
		Vector3(0.20, 0.04, 0.01),
		Vector3(0, 0.20, 0.30),
		"pressure_gauge_face.tres")

	var label = Label3D.new()
	label.name = "MachineLabel"
	label.text = "ARC WELDER"
	label.font_size = 32
	label.pixel_size = 0.0006
	label.modulate = Color("#292C30")
	label.outline_size = 0
	label.position = Vector3(0, 0.20, 0.31)

	model.add_child(label)
	label.owner = model

	# Collision.
	var body = StaticBody3D.new()
	body.name = "MachineCollision"
	model.add_child(body)
	body.owner = model

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(0.37, 0.47, 0.68)

	collision.shape = shape
	collision.position = Vector3(0, 0.24, 0.02)

	body.add_child(collision)
	collision.owner = model

	# Save reusable scene.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack welding machine.")
		return

	var path = MODEL_PATH + "industrial_welding_machine.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save welding machine.")
		return

	var saved = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved == null:
		push_error("Could not reload welding machine.")
		return

	var instance = saved.instantiate()
	instance.name = "WeldingMachine01"

	group.add_child(instance)
	instance.owner = root

	instance.position = Vector3(3.50, 0.00, 7.50)

	EditorInterface.mark_scene_as_unsaved()

	print("Industrial welding machine generated.")
	print("Reusable welding machine scene saved.")
	print("Welding machine generation completed.")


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


func _cylinder(
	parent: Node3D,
	node_name: String,
	radius: float,
	height: float,
	pos: Vector3,
	mat: String
) -> void:
	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1

	node.mesh = mesh
	node.position = pos
	node.rotation_degrees.x = 90.0
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent
