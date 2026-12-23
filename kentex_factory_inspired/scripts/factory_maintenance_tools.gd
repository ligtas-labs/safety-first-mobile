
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
		"MaintenanceArea/MaintenanceTools"
	)

	if group == null:
		push_error("MaintenanceTools group not found.")
		return

	if group.get_child_count() > 0:
		push_error("MaintenanceTools already contains nodes.")
		return

	var model = Node3D.new()
	model.name = "IndustrialMaintenanceTools"

	var red = "welding_machine_red.tres"
	var dark = "machine_dark_metal.tres"
	var steel = "machine_polished_steel.tres"
	var blue = "machine_blue.tres"
	var rubber = "conveyor_rubber.tres"
	var wood = "worktable_wood.tres"
	var yellow = "safety_yellow.tres"

	# ==============================
	# TOOLBOX
	# ==============================

	_box(model, "ToolboxBody",
		Vector3(0.50, 0.20, 0.28),
		Vector3(0, 0.10, 0), red)

	_box(model, "ToolboxLid",
		Vector3(0.52, 0.05, 0.30),
		Vector3(0, 0.23, 0), red)

	for x in [-0.08, 0.08]:
		_box(model, "ToolboxHandleSupport",
			Vector3(0.03, 0.05, 0.04),
			Vector3(x, 0.28, 0), dark)

	_box(model, "ToolboxHandle",
		Vector3(0.19, 0.03, 0.04),
		Vector3(0, 0.31, 0), rubber)

	for x in [-0.16, 0.16]:
		_box(model, "ToolboxLatch",
			Vector3(0.04, 0.07, 0.02),
			Vector3(x, 0.21, 0.16), steel)

		_box(model, "ToolboxHinge",
			Vector3(0.05, 0.04, 0.02),
			Vector3(x, 0.21, -0.16), steel)

	# ==============================
	# ANGLE GRINDER
	# ==============================

	_cylinder(model, "GrinderMotorHousing",
		0.05, 0.20,
		Vector3(0.48, 0.06, 0),
		Vector3(90, 0, 0), blue)

	_cylinder(model, "GrinderRearGrip",
		0.04, 0.10,
		Vector3(0.48, 0.05, -0.14),
		Vector3(90, 0, 0), rubber)

	_box(model, "GrinderGearHousing",
		Vector3(0.10, 0.09, 0.09),
		Vector3(0.48, 0.06, 0.12), steel)

	_cylinder(model, "GrindingDisc",
		0.06, 0.01,
		Vector3(0.48, 0.02, 0.16),
		Vector3.ZERO, dark)

	_cylinder(model, "DiscCenter",
		0.02, 0.02,
		Vector3(0.48, 0.03, 0.16),
		Vector3.ZERO, steel)

	_cylinder(model, "GrinderSideHandle",
		0.02, 0.12,
		Vector3(0.59, 0.06, 0.10),
		Vector3(0, 0, 90), rubber)

	# ==============================
	# TWO WRENCHES
	# ==============================

	for i in range(2):
		var x = -0.18 + i * 0.13

		_box(model, "WrenchHandle",
			Vector3(0.025, 0.012, 0.18),
			Vector3(x, 0.01, 0.34), steel)

		_box(model, "WrenchHead",
			Vector3(0.05, 0.015, 0.03),
			Vector3(x, 0.01, 0.24), steel)

		for offset in [-0.02, 0.02]:
			_box(model, "WrenchJaw",
				Vector3(0.015, 0.015, 0.04),
				Vector3(x + offset, 0.01, 0.21),
				steel)

		var ring = MeshInstance3D.new()
		ring.name = "WrenchRing"

		var torus = TorusMesh.new()
		torus.inner_radius = 0.012
		torus.outer_radius = 0.025
		torus.rings = 12
		torus.ring_segments = 8

		ring.mesh = torus
		ring.position = Vector3(x, 0.02, 0.44)
		ring.material_override = _material(steel)

		model.add_child(ring, true)
		ring.owner = model

	# ==============================
	# HAMMER
	# ==============================

	_box(model, "HammerHandle",
		Vector3(0.03, 0.03, 0.28),
		Vector3(-0.43, 0.025, 0.10), wood)

	_box(model, "HammerHead",
		Vector3(0.15, 0.05, 0.05),
		Vector3(-0.43, 0.03, 0.24), steel)

	_box(model, "HammerGrip",
		Vector3(0.04, 0.04, 0.10),
		Vector3(-0.43, 0.025, 0), rubber)

	# ==============================
	# SCREWDRIVER
	# ==============================

	_cylinder(model, "ScrewdriverHandle",
		0.022, 0.10,
		Vector3(0.12, 0.025, 0.34),
		Vector3(90, 0, 0), yellow)

	_cylinder(model, "ScrewdriverShaft",
		0.005, 0.12,
		Vector3(0.12, 0.025, 0.45),
		Vector3(90, 0, 0), steel)

	_box(model, "ScrewdriverTip",
		Vector3(0.012, 0.005, 0.02),
		Vector3(0.12, 0.025, 0.52), steel)

	# ==============================
	# WIRE BRUSH
	# ==============================

	_box(model, "BrushHandle",
		Vector3(0.04, 0.025, 0.24),
		Vector3(0.28, 0.02, 0.34), wood)

	_box(model, "BrushHead",
		Vector3(0.05, 0.025, 0.12),
		Vector3(0.28, 0.02, 0.43), wood)

	for x in [-0.015, 0, 0.015]:
		for i in range(6):
			_box(model, "WireBristles",
				Vector3(0.006, 0.03, 0.006),
				Vector3(
					0.28 + x,
					0.045,
					0.38 + i * 0.02
				), steel)

	# ==============================
	# TOOLBOX COLLISION
	# ==============================

	var body = StaticBody3D.new()
	body.name = "ToolboxCollision"

	model.add_child(body)
	body.owner = model

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(0.52, 0.33, 0.32)

	collision.shape = shape
	collision.position = Vector3(0, 0.17, 0)

	body.add_child(collision)
	collision.owner = model

	# Save reusable scene.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack maintenance tools.")
		return

	var path = MODEL_PATH + "industrial_maintenance_tools.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save maintenance tools.")
		return

	var saved = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved == null:
		push_error("Could not reload maintenance tools.")
		return

	var instance = saved.instantiate()
	instance.name = "MaintenanceTools01"

	group.add_child(instance)
	instance.owner = root

	instance.position = Vector3(5.00, 0.00, 7.50)

	EditorInterface.mark_scene_as_unsaved()

	print("Industrial toolbox generated.")
	print("Six maintenance hand and power tools generated.")
	print("Reusable maintenance tools scene saved.")
	print("Maintenance tools generation completed.")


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
	rot: Vector3,
	mat: String
) -> void:
	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1

	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent
