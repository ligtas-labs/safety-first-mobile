
@tool
extends EditorScript

var scene_root: Node3D

const MATERIAL_PATH := "res://kentex_factory_inspired/materials/"


func _run() -> void:
	scene_root = EditorInterface.get_edited_scene_root() as Node3D

	if scene_root == null or scene_root.name != "KentexFactory":
		push_error("Open kentex_factory.tscn first.")
		return

	var walls = scene_root.get_node_or_null("Exterior/PerimeterWalls")
	var gates = scene_root.get_node_or_null("Exterior/Gates")

	if walls == null or gates == null:
		push_error("Generate the exterior foundation first.")
		return

	if walls.get_child_count() > 0 or gates.get_child_count() > 0:
		push_warning("Perimeter or gates already exist.")
		return

	var wall_mat = load(MATERIAL_PATH + "exterior_concrete.tres")
	var column_mat = load(MATERIAL_PATH + "concrete_column.tres")
	var cap_mat = load(MATERIAL_PATH + "machine_dark_metal.tres")
	var steel_mat = load(MATERIAL_PATH + "industrial_steel.tres")

	# Organize perimeter components.
	var panels = create_group(walls, "WallPanels")
	var columns = create_group(walls, "SupportColumns")
	var caps = create_group(walls, "WallCaps")

	# Rear perimeter wall.
	create_wall(
		panels, caps, "RearWall",
		Vector3(44.00, 2.50, 0.20),
		Vector3(0.00, 1.24, -20.00),
		wall_mat, cap_mat
	)

	# Left perimeter wall.
	create_wall(
		panels, caps, "LeftWall",
		Vector3(0.20, 2.50, 46.00),
		Vector3(-22.00, 1.24, 3.00),
		wall_mat, cap_mat
	)

	# Right perimeter wall.
	create_wall(
		panels, caps, "RightWall",
		Vector3(0.20, 2.50, 46.00),
		Vector3(22.00, 1.24, 3.00),
		wall_mat, cap_mat
	)

	# Front walls with central gate opening.
	create_wall(
		panels, caps, "FrontLeftWall",
		Vector3(18.65, 2.50, 0.20),
		Vector3(-12.68, 1.24, 26.00),
		wall_mat, cap_mat
	)

	create_wall(
		panels, caps, "FrontRightWall",
		Vector3(18.65, 2.50, 0.20),
		Vector3(12.68, 1.24, 26.00),
		wall_mat, cap_mat
	)

	# Left and right support columns.
	var column_index = 1

	for x in [-22.00, 22.00]:
		for z in [-20.00, -12.00, -4.00, 4.00, 12.00, 20.00, 26.00]:
			create_column(
				columns,
				"Column%02d" % column_index,
				Vector3(x, 1.32, z),
				column_mat, cap_mat
			)
			column_index += 1

	# Rear support columns.
	for x in [-16.00, -8.00, 0.00, 8.00, 16.00]:
		create_column(
			columns,
			"Column%02d" % column_index,
			Vector3(x, 1.32, -20.00),
			column_mat, cap_mat
		)
		column_index += 1

	# Front support columns.
	for x in [-16.00, -10.00, 10.00, 16.00]:
		create_column(
			columns,
			"Column%02d" % column_index,
			Vector3(x, 1.32, 26.00),
			column_mat, cap_mat
		)
		column_index += 1

	# Gate support pillars.
	for x in [-3.25, 3.25]:
		var pillar_name = "LeftGatePillar" if x < 0 else "RightGatePillar"

		create_box(
			gates, pillar_name,
			Vector3(0.50, 2.70, 0.50),
			Vector3(x, 1.34, 26.00),
			column_mat, true
		)

		create_box(
			gates, pillar_name + "Cap",
			Vector3(0.60, 0.08, 0.60),
			Vector3(x, 2.73, 26.00),
			cap_mat, false
		)

	# Open gate leaves.
	var left_gate = create_group(gates, "LeftGate")
	left_gate.position = Vector3(-3.10, 0.00, 25.72)
	left_gate.rotation_degrees.y = 90.0

	var right_gate = create_group(gates, "RightGate")
	right_gate.position = Vector3(3.10, 0.00, 25.72)
	right_gate.rotation_degrees.y = 90.0

	create_gate_leaf(left_gate, steel_mat)
	create_gate_leaf(right_gate, steel_mat)

	print("Perimeter walls and open entrance gate generated successfully.")


func create_group(parent: Node, node_name: String) -> Node3D:
	var group = Node3D.new()
	group.name = node_name
	parent.add_child(group)
	group.owner = scene_root
	return group


func create_wall(
	panels: Node3D,
	caps: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	wall_mat: Material,
	cap_mat: Material
) -> void:

	create_box(
		panels, node_name,
		size, pos, wall_mat, true
	)

	var cap_size = Vector3(
		size.x + 0.06,
		0.08,
		size.z + 0.06
	)

	var cap_pos = pos + Vector3(
		0.00, size.y / 2.00 + 0.04, 0.00
	)

	create_box(
		caps, node_name + "Cap",
		cap_size, cap_pos, cap_mat, false
	)


func create_column(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	column_mat: Material,
	cap_mat: Material
) -> void:

	create_box(
		parent, node_name,
		Vector3(0.35, 2.65, 0.35),
		pos, column_mat, true
	)

	create_box(
		parent, node_name + "Cap",
		Vector3(0.43, 0.08, 0.43),
		pos + Vector3(0.00, 1.37, 0.00),
		cap_mat, false
	)


func create_gate_leaf(
	parent: Node3D,
	steel_mat: Material
) -> void:

	# Upper and lower horizontal frame.
	create_box(
		parent, "TopFrame",
		Vector3(2.90, 0.08, 0.08),
		Vector3(1.45, 2.16, 0.00),
		steel_mat, false
	)

	create_box(
		parent, "BottomFrame",
		Vector3(2.90, 0.08, 0.08),
		Vector3(1.45, 0.14, 0.00),
		steel_mat, false
	)

	# Vertical frame ends.
	for x in [0.04, 2.86]:
		var frame_name = "HingeFrame" if x < 1.00 else "EndFrame"

		create_box(
			parent, frame_name,
			Vector3(0.08, 1.94, 0.08),
			Vector3(x, 1.15, 0.00),
			steel_mat, false
		)

	# Vertical steel bars.
	for i in range(14):
		create_box(
			parent,
			"VerticalBar%02d" % (i + 1),
			Vector3(0.04, 1.94, 0.04),
			Vector3(0.15 + float(i) * 0.20, 1.15, 0.00),
			steel_mat, false
		)

	# Middle reinforcement beam.
	create_box(
		parent, "MiddleBeam",
		Vector3(2.74, 0.06, 0.06),
		Vector3(1.45, 1.15, 0.00),
		steel_mat, false
	)

	# Simplified collision for entire gate leaf.
	var body = StaticBody3D.new()
	body.name = "GateCollision"
	parent.add_child(body)
	body.owner = scene_root

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(2.90, 2.20, 0.08)

	collision.shape = shape
	collision.position = Vector3(1.45, 1.10, 0.00)

	body.add_child(collision)
	collision.owner = scene_root


func create_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	material: Material,
	with_collision: bool
) -> MeshInstance3D:

	var mesh_instance = MeshInstance3D.new()
	mesh_instance.name = node_name

	var box_mesh = BoxMesh.new()
	box_mesh.size = size

	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos

	parent.add_child(mesh_instance)
	mesh_instance.owner = scene_root

	if with_collision:
		var body = StaticBody3D.new()
		body.name = "StaticBody3D"

		mesh_instance.add_child(body)
		body.owner = scene_root

		var collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"

		var shape = BoxShape3D.new()
		shape.size = size
		collision.shape = shape

		body.add_child(collision)
		collision.owner = scene_root

	return mesh_instance
