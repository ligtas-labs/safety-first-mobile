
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

	var exit = root.get_node_or_null(
		"Structure/GroundFloor/Doors/EmergencyExit"
	)

	if exit == null:
		push_error("EmergencyExit node not found.")
		return

	if exit.get_child_count() > 0:
		push_error("EmergencyExit already contains nodes.")
		return

	_prepare_materials()

	var model = Node3D.new()
	model.name = "EmergencyExitDoor"

	var frame = _group(model, model, "DoorFrame")
	var pivot = _group(model, model, "DoorPivot")
	var signage = _group(model, model, "ExitSign")

	pivot.position = Vector3(-0.54, 0, 0)

	# Left and right steel frame.
	for x in [-0.57, 0.57]:
		_box(
			frame, model, "VerticalFrame",
			Vector3(0.06, 2.80, 0.25),
			Vector3(x, 1.40, 0),
			"machine_dark_metal.tres", true
		)

	# Upper frame.
	_box(
		frame, model, "TopFrame",
		Vector3(1.08, 0.06, 0.25),
		Vector3(0, 2.77, 0),
		"machine_dark_metal.tres", true
	)

	# Steel door panel.
	_box(
		pivot, model, "DoorPanel",
		Vector3(1.08, 2.70, 0.06),
		Vector3(0.54, 1.37, 0),
		"emergency_door_steel.tres", true
	)

	# Three hinges.
	for y in [0.30, 1.37, 2.44]:
		_cylinder(
			pivot, model, "Hinge",
			0.025, 0.15,
			Vector3(0, y, -0.05),
			"machine_polished_steel.tres"
		)

	# Interior panic push bar.
	for x in [0.14, 0.94]:
		_box(
			pivot, model, "PushBarMount",
			Vector3(0.12, 0.12, 0.06),
			Vector3(x, 1.10, 0.06),
			"machine_dark_metal.tres"
		)

	_box(
		pivot, model, "PanicPushBar",
		Vector3(0.88, 0.06, 0.05),
		Vector3(0.54, 1.10, 0.11),
		"machine_polished_steel.tres"
	)

	# Exterior door handle.
	_box(
		pivot, model, "HandleMount",
		Vector3(0.10, 0.18, 0.03),
		Vector3(0.94, 1.10, -0.05),
		"machine_dark_metal.tres"
	)

	_box(
		pivot, model, "ExteriorHandle",
		Vector3(0.18, 0.04, 0.05),
		Vector3(0.86, 1.10, -0.09),
		"machine_polished_steel.tres"
	)

	# Interior emergency exit sign.
	_box(
		signage, model, "SignBoard",
		Vector3(1.00, 0.28, 0.04),
		Vector3(0, 3.05, 0.15),
		"emergency_exit_green.tres"
	)

	_label(
		signage, model, "ExitText",
		"EMERGENCY EXIT",
		Vector3(0, 3.05, 0.18),
		0.0025, Color.WHITE
	)

	# Instruction plate on door.
	_box(
		pivot, model, "InstructionPlate",
		Vector3(0.50, 0.16, 0.01),
		Vector3(0.54, 1.35, 0.04),
		"emergency_exit_green.tres"
	)

	_label(
		pivot, model, "InstructionText",
		"PUSH TO OPEN",
		Vector3(0.54, 1.35, 0.05),
		0.0015, Color.WHITE
	)

	# Save reusable model.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack emergency exit.")
		return

	var path = MODEL_PATH + "emergency_exit_door.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save emergency exit.")
		return

	var saved_scene = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved_scene == null:
		push_error("Could not reload emergency exit.")
		return

	var instance = saved_scene.instantiate()
	instance.name = "EmergencyExitDoor"

	exit.add_child(instance)
	instance.owner = root

	EditorInterface.mark_scene_as_unsaved()

	print("Emergency exit frame generated.")
	print("Steel door panel generated.")
	print("Hinges and panic push bar generated.")
	print("Exterior handle generated.")
	print("Emergency exit signs generated.")
	print("Door collisions generated.")
	print("Emergency exit door generation completed.")


func _prepare_materials() -> void:
	_create_material(
		"emergency_door_steel.tres",
		Color("#69777D"), 0.45, 0.60
	)

	_create_material(
		"emergency_exit_green.tres",
		Color("#277747"), 0.0, 0.65
	)


func _create_material(
	file: String,
	color: Color,
	metallic: float,
	roughness: float
) -> void:
	var path = MAT_PATH + file

	if ResourceLoader.exists(path):
		materials[file] = load(path)
		return

	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness

	if ResourceSaver.save(mat, path) != OK:
		push_error("Could not save material: " + file)

	materials[file] = mat


func _material(file: String) -> Material:
	if materials.has(file):
		return materials[file]

	var path = MAT_PATH + file

	if ResourceLoader.exists(path):
		materials[file] = load(path)
		return materials[file]

	push_warning("Missing material: " + file)
	return null


func _group(
	parent: Node3D,
	scene_owner: Node3D,
	node_name: String
) -> Node3D:
	var node = Node3D.new()
	node.name = node_name

	parent.add_child(node)
	node.owner = scene_owner

	return node


func _box(
	parent: Node3D,
	scene_owner: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: String,
	collision: bool = false
) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = BoxMesh.new()
	mesh.size = size

	node.mesh = mesh
	node.position = pos
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = scene_owner

	if collision:
		var body = StaticBody3D.new()
		body.name = "StaticBody3D"

		node.add_child(body)
		body.owner = scene_owner

		var shape_node = CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"

		var shape = BoxShape3D.new()
		shape.size = size

		shape_node.shape = shape

		body.add_child(shape_node)
		shape_node.owner = scene_owner

	return node


func _cylinder(
	parent: Node3D,
	scene_owner: Node3D,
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
	mesh.radial_segments = 12
	mesh.rings = 1

	node.mesh = mesh
	node.position = pos
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = scene_owner


func _label(
	parent: Node3D,
	scene_owner: Node3D,
	node_name: String,
	value: String,
	pos: Vector3,
	pixel: float,
	color: Color
) -> void:
	var label = Label3D.new()
	label.name = node_name
	label.text = value
	label.font_size = 32
	label.pixel_size = pixel
	label.modulate = color
	label.outline_size = 0
	label.position = pos

	parent.add_child(label)
	label.owner = scene_owner
