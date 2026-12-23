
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
		"MaintenanceArea/MaintenanceScaffolding"
	)

	if group == null:
		push_error("MaintenanceScaffolding group not found.")
		return

	if group.get_child_count() > 0:
		push_error("MaintenanceScaffolding already contains nodes.")
		return

	var model = Node3D.new()
	model.name = "IndustrialMaintenanceScaffold"

	var steel = "industrial_steel.tres"
	var dark = "machine_dark_metal.tres"
	var rubber = "conveyor_rubber.tres"
	var wood = "worktable_wood.tres"
	var yellow = "safety_yellow.tres"

	# Four vertical supports.
	for x in [-0.85, 0.85]:
		for z in [-0.40, 0.40]:
			_box(model, "VerticalSupport",
				Vector3(0.05, 2.65, 0.05),
				Vector3(x, 1.48, z), steel)

	# Horizontal frame supports.
	for y in [0.35, 1.00, 1.75]:
		for z in [-0.40, 0.40]:
			_box(model, "LongFrame",
				Vector3(1.70, 0.05, 0.05),
				Vector3(0, y, z), steel)

		for x in [-0.85, 0.85]:
			_box(model, "SideFrame",
				Vector3(0.05, 0.05, 0.80),
				Vector3(x, y, 0), steel)

	# Diagonal braces.
	for z in [-0.40, 0.40]:
		_brace(model, "DiagonalBrace",
			Vector3(-0.85, 0.35, z),
			Vector3(0.85, 1.75, z), steel)

		_brace(model, "DiagonalBrace",
			Vector3(0.85, 0.35, z),
			Vector3(-0.85, 1.75, z), steel)

	# Wooden working platform.
	for i in range(4):
		_box(model, "PlatformPlank",
			Vector3(1.80, 0.05, 0.21),
			Vector3(0, 1.78, -0.33 + i * 0.22),
			wood)

	# Upper guardrails.
	for y in [2.30, 2.78]:
		for z in [-0.40, 0.40]:
			_box(model, "LongGuardrail",
				Vector3(1.70, 0.05, 0.05),
				Vector3(0, y, z), yellow)

		_box(model, "SideGuardrail",
			Vector3(0.05, 0.05, 0.80),
			Vector3(-0.85, y, 0), yellow)

	# Toe boards.
	for z in [-0.40, 0.40]:
		_box(model, "ToeBoard",
			Vector3(1.70, 0.15, 0.03),
			Vector3(0, 1.88, z), wood)

	_box(model, "SideToeBoard",
		Vector3(0.03, 0.15, 0.80),
		Vector3(-0.85, 1.88, 0), wood)

	# Ladder rungs.
	for i in range(6):
		_box(model, "LadderRung",
			Vector3(0.04, 0.04, 0.80),
			Vector3(0.85, 0.30 + i * 0.25, 0),
			steel)

	# Caster wheels and mounting brackets.
	for x in [-0.85, 0.85]:
		for z in [-0.40, 0.40]:
			_box(model, "CasterBracket",
				Vector3(0.08, 0.08, 0.08),
				Vector3(x, 0.16, z), dark)

			var wheel = MeshInstance3D.new()
			wheel.name = "CasterWheel"

			var mesh = CylinderMesh.new()
			mesh.top_radius = 0.07
			mesh.bottom_radius = 0.07
			mesh.height = 0.05
			mesh.radial_segments = 16

			wheel.mesh = mesh
			wheel.position = Vector3(x, 0.07, z)
			wheel.rotation_degrees.z = 90.0
			wheel.material_override = _material(rubber)

			model.add_child(wheel, true)
			wheel.owner = model

	# Simplified collision.
	var body = StaticBody3D.new()
	body.name = "ScaffoldCollision"
	model.add_child(body)
	body.owner = model

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(1.80, 2.81, 0.90)

	collision.shape = shape
	collision.position = Vector3(0, 1.41, 0)

	body.add_child(collision)
	collision.owner = model

	# Save reusable model.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack scaffolding.")
		return

	var path = MODEL_PATH + "industrial_maintenance_scaffold.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save scaffolding.")
		return

	var saved = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved == null:
		push_error("Could not reload scaffolding.")
		return

	var instance = saved.instantiate()
	instance.name = "MaintenanceScaffold01"

	group.add_child(instance)
	instance.owner = root
	instance.position = Vector3(4.50, 0.00, 6.00)

	EditorInterface.mark_scene_as_unsaved()

	print("Industrial maintenance scaffold generated.")
	print("Reusable scaffold scene saved.")
	print("Scaffolding generation completed.")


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


func _brace(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	mat: String
) -> void:
	var node = MeshInstance3D.new()
	node.name = node_name

	var direction = end - start

	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.04, direction.length(), 0.04)

	node.mesh = mesh
	node.position = (start + end) / 2.0
	node.quaternion = Quaternion(
		Vector3.UP,
		direction.normalized()
	)

	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent
