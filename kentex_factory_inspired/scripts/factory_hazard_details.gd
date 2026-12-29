
@tool
extends EditorScript

var scene_root: Node3D
var materials: Dictionary = {}


func _run() -> void:
	scene_root = EditorInterface.get_edited_scene_root() as Node3D

	if scene_root == null or scene_root.name != "KentexFactory":
		push_error("Open KentexFactory first.")
		return

	var hazards = scene_root.get_node_or_null("Hazards")

	if hazards == null:
		push_error("Hazards container not found.")
		return

	var ground: Node3D = null

	for child in hazards.get_children():
		if child is Node3D:
			if "ground" in str(child.name).to_lower():
				ground = child
				break

	if ground == null:
		push_error("Ground-floor hazard container not found.")
		return

	# Embedded materials.
	_mat("rubber", "#353535", 0.00, 0.90)
	_mat("worn", "#777777", 0.00, 0.90)
	_mat("wood", "#8C704D", 0.00, 0.85)
	_mat("paper", "#E8E5DB", 0.00, 0.95)
	_mat("steel", "#9A9EA1", 0.65, 0.45)
	_mat("blue", "#315E86", 0.20, 0.55)

	_electrical_detail(_group(ground, "ElectricalHazards"))
	_housekeeping_detail(_group(ground, "HousekeepingHazards"))

	# Safety documentation.
	_record(
		_group(ground, "MachineryHazards"),
		"MachineInspectionRecord",
		Vector3(-7.50, 1.65, 8.82),
		180.0,
		"MACHINE INSPECTION",
		"Equipment: Rubber mixer\nGuard check: ____\nReviewed by: ____"
	)

	_record(
		_group(ground, "ChemicalHazards"),
		"MaterialSafetyRecord",
		Vector3(-9.80, 1.65, 8.82),
		180.0,
		"MATERIAL SAFETY",
		"Material identification: ____\nSafety data sheet: ____\nStorage review: ____"
	)

	_record(
		_group(ground, "HotWorkHazards"),
		"HotWorkPermit",
		Vector3(-5.35, 1.65, 8.82),
		180.0,
		"HOT WORK PERMIT",
		"Work authorization: ____\nArea inspection: ____\nApproved by: ____"
	)

	EditorInterface.mark_scene_as_unsaved()

	print("Workplace hazard details generated.")
	print("Safety inspection records generated.")
	print("Phase B generation finished.")


# ELECTRICAL PROPS

func _electrical_detail(parent: Node3D) -> void:
	if parent.has_node("WornCableProp"):
		return

	var detail = _detail(
		parent,
		"WornCableProp",
		Vector3(10.40, 0.02, 8.45),
		0.0
	)

	var points = PackedVector3Array([
		Vector3(-0.40, 0, 0),
		Vector3(-0.20, 0, 0.06),
		Vector3(0, 0, 0.03),
		Vector3(0.20, 0, -0.04),
		Vector3(0.40, 0, 0)
	])

	for i in range(points.size() - 1):
		_rod(
			detail,
			"CableSegment",
			points[i],
			points[i + 1],
			0.018,
			"rubber"
		)

	# Surface wear only.
	_box(detail, "WornSurface",
		Vector3(0.10, 0.008, 0.025),
		Vector3(0.05, 0.018, 0.02), "worn")

	detail.set_meta(
		"inspection_topic",
		"Electrical cable condition"
	)


# HOUSEKEEPING DETAILS

func _housekeeping_detail(parent: Node3D) -> void:
	if parent.has_node("RubberOffcuts"):
		return

	var detail = _detail(
		parent,
		"RubberOffcuts",
		Vector3(-6.20, 0.00, 4.85),
		0.0
	)

	var offsets = [
		Vector3(-0.24, 0.012, -0.12),
		Vector3(0, 0.012, 0.10),
		Vector3(0.20, 0.012, -0.08),
		Vector3(-0.10, 0.012, 0.28),
		Vector3(0.25, 0.012, 0.20),
		Vector3(-0.30, 0.012, 0.16)
	]

	for i in range(offsets.size()):
		var scrap = _box(
			detail,
			"RubberOffcut%02d" % (i + 1),
			Vector3(0.15, 0.02, 0.08),
			offsets[i],
			"rubber"
		)

		scrap.rotation_degrees.y = i * 27.0

	detail.set_meta(
		"inspection_topic",
		"Workplace housekeeping"
	)


# SAFETY RECORD BOARDS

func _record(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	angle: float,
	heading: String,
	content: String
) -> void:
	if parent.has_node(node_name):
		return

	var detail = _detail(
		parent, node_name, pos, angle
	)

	_box(detail, "MountingBoard",
		Vector3(0.45, 0.56, 0.025),
		Vector3(0, 0, 0.015), "wood")

	_box(detail, "DocumentPaper",
		Vector3(0.39, 0.49, 0.008),
		Vector3(0, -0.01, 0.033), "paper")

	_box(detail, "DocumentHeader",
		Vector3(0.39, 0.07, 0.009),
		Vector3(0, 0.17, 0.039), "blue")

	_box(detail, "DocumentClip",
		Vector3(0.10, 0.035, 0.025),
		Vector3(0, 0.25, 0.04), "steel")

	_label(
		detail,
		"DocumentTitle",
		heading,
		Vector3(0, 0.17, 0.047),
		0.0008,
		Color.WHITE
	)

	_label(
		detail,
		"DocumentContent",
		content,
		Vector3(0, -0.02, 0.045),
		0.00065,
		Color.BLACK
	)

	detail.set_meta("inspection_topic", heading)


# HELPER FUNCTIONS

func _mat(
	key: String,
	color: String,
	metallic: float,
	roughness: float
) -> void:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.metallic = metallic
	mat.roughness = roughness
	materials[key] = mat


func _group(
	parent: Node3D,
	node_name: String
) -> Node3D:
	var existing = parent.get_node_or_null(node_name)

	if existing is Node3D:
		return existing

	var group = Node3D.new()
	group.name = node_name

	parent.add_child(group)
	group.owner = scene_root

	return group


func _detail(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	angle: float
) -> Node3D:
	var node = Node3D.new()
	node.name = node_name

	parent.add_child(node)
	node.owner = scene_root

	node.global_position = pos
	node.global_rotation_degrees = Vector3(0, angle, 0)

	return node


func _box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: String
) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var mesh = BoxMesh.new()

	node.name = node_name
	mesh.size = size

	node.mesh = mesh
	node.position = pos
	node.material_override = materials[mat]

	parent.add_child(node, true)
	node.owner = scene_root

	return node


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
	var mesh = CylinderMesh.new()

	node.name = node_name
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

	node.material_override = materials[mat]

	parent.add_child(node, true)
	node.owner = scene_root


func _label(
	parent: Node3D,
	node_name: String,
	value: String,
	pos: Vector3,
	pixel: float,
	color: Color
) -> void:
	var node = Label3D.new()

	node.name = node_name
	node.text = value
	node.font_size = 32
	node.pixel_size = pixel
	node.modulate = color
	node.outline_size = 0
	node.position = pos

	parent.add_child(node)
	node.owner = scene_root
