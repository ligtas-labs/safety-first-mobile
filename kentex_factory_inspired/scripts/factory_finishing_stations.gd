
@tool
extends EditorScript

const MAT_PATH = "res://kentex_factory_inspired/materials/"
const MODEL_PATH = "res://kentex_factory_inspired/models/"

var root: Node3D


func _run() -> void:
	root = EditorInterface.get_edited_scene_root()

	if root == null or root.name != "KentexFactory":
		push_error("Open KentexFactory first.")
		return

	var group = root.get_node_or_null(
		"Furniture/SecondFloor/FinishingStations"
	)

	if group == null:
		push_error("FinishingStations parent not found.")
		return

	var existing = group.get_node_or_null("FinishingStation01")

	if existing != null:
		if existing.get_child_count() > 0:
			push_error("FinishingStation01 already contains models.")
			return

	if group.has_node("FinishingStation02"):
		push_error("FinishingStation02 already exists.")
		return

	var station = Node3D.new()
	station.name = "FinishingStation"

	_build_station(station)

	var packed = PackedScene.new()

	if packed.pack(station) != OK:
		station.free()
		push_error("Could not pack station.")
		return

	var path = MODEL_PATH + "footwear_finishing_station.tscn"

	if ResourceSaver.save(packed, path) != OK:
		station.free()
		push_error("Could not save station.")
		return

	station.free()

	if existing != null:
		group.remove_child(existing)
		existing.free()

	for i in range(2):
		var instance = packed.instantiate()
		instance.name = "FinishingStation%02d" % (i + 1)
		group.add_child(instance)
		instance.owner = root
		instance.position = Vector3(
			1.0, 0.0, 3.5 if i == 0 else 6.25
		)

	print("Two finishing stations generated successfully.")


func _build_station(s: Node3D) -> void:
	var wood = "worktable_wood.tres"
	var dark = "machine_dark_metal.tres"
	var steel = "machine_polished_steel.tres"
	var shelf = "worktable_shelf.tres"
	var rubber = "footwear_sole.tres"

	# Tabletop
	_box(s, "Tabletop",
		Vector3(1.8, 0.08, 0.8),
		Vector3(0, 0.86, 0), wood)

	# Support legs
	var index = 0
	for x in [-0.8, 0.8]:
		for z in [-0.3, 0.3]:
			index += 1
			_box(s, "SupportLeg%02d" % index,
				Vector3(0.08, 0.82, 0.08),
				Vector3(x, 0.41, z), dark)

	# Upper and lower support frame
	for z in [-0.3, 0.3]:
		_box(s, "UpperBeam",
			Vector3(1.52, 0.08, 0.08),
			Vector3(0, 0.78, z), dark)

		_box(s, "LowerBrace",
			Vector3(1.52, 0.06, 0.06),
			Vector3(0, 0.2, z), dark)

	for x in [-0.8, 0.8]:
		_box(s, "UpperSideBeam",
			Vector3(0.08, 0.08, 0.52),
			Vector3(x, 0.78, 0), dark)

		_box(s, "LowerSideBrace",
			Vector3(0.06, 0.06, 0.52),
			Vector3(x, 0.2, 0), dark)

	_box(s, "LowerStorageShelf",
		Vector3(1.52, 0.04, 0.66),
		Vector3(0, 0.25, 0), shelf)

	# Finished footwear
	for i in range(2):
		var x = -0.35 + i * 0.24

		_box(s, "ShoeSole",
			Vector3(0.13, 0.03, 0.28),
			Vector3(x, 0.92, 0.04), rubber)

		_box(s, "ShoeUpper",
			Vector3(0.12, 0.08, 0.25),
			Vector3(x, 0.97, 0.04), dark)

		_box(s, "ShoeHeel",
			Vector3(0.12, 0.06, 0.1),
			Vector3(x, 1.04, 0.12), dark)

	# Finishing brush
	_box(s, "BrushHandle",
		Vector3(0.04, 0.02, 0.14),
		Vector3(-0.65, 0.91, 0.18), wood)

	_box(s, "BrushHead",
		Vector3(0.07, 0.04, 0.08),
		Vector3(-0.65, 0.92, 0.07),
		"brush_bristles.tres")

	# Inspection ruler
	_box(s, "InspectionRuler",
		Vector3(0.3, 0.01, 0.04),
		Vector3(0.3, 0.91, 0.24), steel)

	for i in range(15):
		_box(s, "RulerMark",
			Vector3(0.005, 0.005, 0.02),
			Vector3(0.16 + i * 0.02, 0.92, 0.24),
			dark)

	# Inspection clipboard
	_box(s, "Clipboard",
		Vector3(0.22, 0.02, 0.3),
		Vector3(0.3, 0.91, -0.08), wood)

	_box(s, "InspectionPaper",
		Vector3(0.19, 0.01, 0.26),
		Vector3(0.3, 0.93, -0.08),
		"pressure_gauge_face.tres")

	_box(s, "ClipboardClip",
		Vector3(0.1, 0.02, 0.04),
		Vector3(0.3, 0.94, -0.21), steel)

	# Inspection lamp
	_box(s, "LampBase",
		Vector3(0.18, 0.04, 0.18),
		Vector3(0.68, 0.92, -0.25), dark)

	_box(s, "LampStand",
		Vector3(0.04, 0.5, 0.04),
		Vector3(0.68, 1.19, -0.25), steel)

	_box(s, "LampArm",
		Vector3(0.32, 0.04, 0.04),
		Vector3(0.54, 1.44, -0.25), steel)

	_box(s, "LampHousing",
		Vector3(0.22, 0.08, 0.18),
		Vector3(0.38, 1.4, -0.25), dark)

	_box(s, "LampFace",
		Vector3(0.18, 0.01, 0.14),
		Vector3(0.38, 1.35, -0.25),
		"pressure_gauge_face.tres")

	# Identification sign
	_box(s, "StationSign",
		Vector3(0.7, 0.16, 0.02),
		Vector3(0, 1.02, -0.38),
		"machine_blue.tres")

	var label = Label3D.new()
	label.name = "StationText"
	label.text = "FINISHING / QC"
	label.font_size = 48
	label.pixel_size = 0.0015
	label.outline_size = 0
	label.position = Vector3(0, 1.02, -0.36)
	s.add_child(label)
	label.owner = s

	# Simplified collision
	var body = StaticBody3D.new()
	body.name = "StationCollision"
	s.add_child(body)
	body.owner = s

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(1.8, 1.1, 0.8)

	collision.shape = shape
	collision.position = Vector3(0, 0.55, 0)

	body.add_child(collision)
	collision.owner = s


func _box(
	parent: Node3D,
	node_name: String,
	dimensions: Vector3,
	pos: Vector3,
	material_file: String
) -> void:
	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = BoxMesh.new()
	mesh.size = dimensions

	node.mesh = mesh
	node.position = pos

	var path = MAT_PATH + material_file

	if ResourceLoader.exists(path):
		node.material_override = load(path)
	else:
		push_warning("Missing material: " + path)

	parent.add_child(node, true)
	node.owner = parent
