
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
		"MaintenanceArea/ProtectiveEquipment"
	)

	if group == null:
		push_error("ProtectiveEquipment group not found.")
		return

	if group.get_child_count() > 0:
		push_error("ProtectiveEquipment already contains nodes.")
		return

	var model = Node3D.new()
	model.name = "IndustrialProtectiveEquipment"

	var black = "welding_helmet_black.tres"
	var visor = "welding_visor.tres"
	var leather = "welding_glove_leather.tres"
	var dark = "machine_dark_metal.tres"
	var wood = "worktable_wood.tres"
	var rubber = "conveyor_rubber.tres"
	var glass = "guardhouse_glass.tres"

	# ==============================
	# PPE STORAGE TABLE
	# ==============================

	_box(model, "Tabletop",
		Vector3(1.20, 0.06, 0.65),
		Vector3(0, 0.87, 0), wood)

	for x in [-0.53, 0.53]:
		for z in [-0.25, 0.25]:
			_box(model, "TableLeg",
				Vector3(0.05, 0.84, 0.05),
				Vector3(x, 0.42, z), dark)

	for z in [-0.25, 0.25]:
		_box(model, "LongSupport",
			Vector3(1.06, 0.05, 0.05),
			Vector3(0, 0.20, z), dark)

	for x in [-0.53, 0.53]:
		_box(model, "SideSupport",
			Vector3(0.05, 0.05, 0.50),
			Vector3(x, 0.20, 0), dark)

	# ==============================
	# WELDING HELMET
	# ==============================

	var shell = MeshInstance3D.new()
	shell.name = "HelmetShell"

	var sphere = SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	sphere.radial_segments = 16
	sphere.rings = 8

	shell.mesh = sphere
	shell.scale = Vector3(0.85, 1.00, 1.00)
	shell.position = Vector3(-0.36, 1.04, -0.08)
	shell.material_override = _material(black)

	model.add_child(shell)
	shell.owner = model

	_box(model, "HelmetFaceShield",
		Vector3(0.23, 0.23, 0.05),
		Vector3(-0.36, 1.03, 0.04), black)

	_box(model, "VisorFrame",
		Vector3(0.18, 0.10, 0.025),
		Vector3(-0.36, 1.08, 0.08), dark)

	_box(model, "WeldingVisor",
		Vector3(0.15, 0.07, 0.015),
		Vector3(-0.36, 1.08, 0.10), visor)

	for x in [-0.48, -0.24]:
		_cylinder(model, "HelmetAdjustmentKnob",
			0.025, 0.02,
			Vector3(x, 1.05, -0.08),
			Vector3(0, 0, 90), dark)

	# ==============================
	# WELDING GLOVES
	# ==============================

	for x in [-0.10, 0.08]:

		_box(model, "GloveCuff",
			Vector3(0.10, 0.04, 0.10),
			Vector3(x, 0.92, -0.16), leather)

		_box(model, "GlovePalm",
			Vector3(0.09, 0.035, 0.10),
			Vector3(x, 0.92, -0.06), leather)

		for i in range(4):
			var finger_length = 0.07

			if i == 0 or i == 3:
				finger_length = 0.05

			_box(model, "GloveFinger",
				Vector3(0.018, 0.025, finger_length),
				Vector3(
					x - 0.03 + i * 0.02,
					0.92,
					-0.01 + finger_length / 2.0
				), leather)

		_box(model, "GloveThumb",
			Vector3(0.025, 0.03, 0.06),
			Vector3(x - 0.055, 0.92, -0.05),
			leather)

	# ==============================
	# FOLDED PROTECTIVE APRON
	# ==============================

	for i in range(3):
		_box(model, "FoldedApronLayer",
			Vector3(0.28, 0.015, 0.32),
			Vector3(0.39, 0.91 + i * 0.015, -0.08),
			leather)

	for x in [0.29, 0.49]:
		_box(model, "ApronStrap",
			Vector3(0.025, 0.01, 0.20),
			Vector3(x, 0.96, -0.08), leather)

	# ==============================
	# SAFETY GOGGLES
	# ==============================

	for x in [-0.05, 0.05]:
		_box(model, "GoggleFrame",
			Vector3(0.09, 0.05, 0.025),
			Vector3(x, 0.93, 0.21), rubber)

		_box(model, "GoggleLens",
			Vector3(0.07, 0.035, 0.01),
			Vector3(x, 0.93, 0.23), glass)

	_box(model, "GoggleBridge",
		Vector3(0.03, 0.025, 0.02),
		Vector3(0, 0.93, 0.21), rubber)

	for x in [-0.09, 0.09]:
		_box(model, "GoggleSideStrap",
			Vector3(0.015, 0.02, 0.08),
			Vector3(x, 0.92, 0.16), rubber)

	_box(model, "GoggleRearStrap",
		Vector3(0.18, 0.02, 0.015),
		Vector3(0, 0.92, 0.12), rubber)

	# ==============================
	# PPE IDENTIFICATION SIGN
	# ==============================

	_box(model, "PPESignBoard",
		Vector3(0.45, 0.10, 0.015),
		Vector3(0, 0.78, 0.33),
		"machine_blue.tres")

	var label = Label3D.new()
	label.name = "PPESign"
	label.text = "PERSONAL PROTECTIVE EQUIPMENT"
	label.font_size = 32
	label.pixel_size = 0.0006
	label.modulate = Color.WHITE
	label.outline_size = 0
	label.position = Vector3(0, 0.78, 0.34)

	model.add_child(label)
	label.owner = model

	# ==============================
	# TABLE COLLISION
	# ==============================

	var body = StaticBody3D.new()
	body.name = "PPETableCollision"

	model.add_child(body)
	body.owner = model

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(1.20, 1.18, 0.68)

	collision.shape = shape
	collision.position = Vector3(0, 0.59, 0)

	body.add_child(collision)
	collision.owner = model

	# Save reusable scene.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack protective equipment.")
		return

	var path = MODEL_PATH + "industrial_protective_equipment.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save protective equipment.")
		return

	var saved = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved == null:
		push_error("Could not reload protective equipment.")
		return

	var instance = saved.instantiate()
	instance.name = "ProtectiveEquipment01"

	group.add_child(instance)
	instance.owner = root

	instance.position = Vector3(4.50, 0.00, 8.50)

	EditorInterface.mark_scene_as_unsaved()

	print("PPE storage table generated.")
	print("Welding helmet and gloves generated.")
	print("Protective apron and goggles generated.")
	print("Protective equipment generation completed.")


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
