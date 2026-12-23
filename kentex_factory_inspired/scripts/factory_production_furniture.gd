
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

	var stools = root.get_node_or_null(
		"Furniture/SecondFloor/WorkerStools"
	)

	var shelves = root.get_node_or_null(
		"Furniture/SecondFloor/ProductionShelves"
	)

	if stools == null or shelves == null:
		push_error("Required furniture groups not found.")
		return

	if stools.get_child_count() > 0:
		push_error("WorkerStools already contains nodes.")
		return

	if shelves.get_child_count() > 0:
		push_error("ProductionShelves already contains nodes.")
		return

	# Create reusable models
	var stool = Node3D.new()
	stool.name = "WorkerStool"
	_build_stool(stool)

	var stool_scene = _save_model(
		stool, "worker_stool.tscn"
	)

	var shelf = Node3D.new()
	shelf.name = "ProductionShelf"
	_build_shelf(shelf)

	var shelf_scene = _save_model(
		shelf, "production_storage_shelf.tscn"
	)

	if stool_scene == null or shelf_scene == null:
		push_error("Could not save furniture models.")
		return

	# Worker stool positions
	var positions = [
		Vector3(-9, 0, -5.2),
		Vector3(-5, 0, -5.2),
		Vector3(-9, 0, -1.7),
		Vector3(-5, 0, -1.7),

		Vector3(-9, 0, 4.4),
		Vector3(-5, 0, 4.4),
		Vector3(-9, 0, 7.15),
		Vector3(-5, 0, 7.15),

		Vector3(5, 0, -5.15),
		Vector3(9, 0, -5.15),

		Vector3(1, 0, 4.35),
		Vector3(1, 0, 7.1)
	]

	for i in range(positions.size()):
		var instance = stool_scene.instantiate()
		instance.name = "WorkerStool%02d" % (i + 1)
		stools.add_child(instance)
		instance.owner = root
		instance.position = positions[i]

	# Production shelves
	var shelf_positions = [
		Vector3(-1.5, 0, -8.1),
		Vector3(1.5, 0, -8.1)
	]

	for i in range(shelf_positions.size()):
		var instance = shelf_scene.instantiate()
		instance.name = "ProductionShelf%02d" % (i + 1)
		shelves.add_child(instance)
		instance.owner = root
		instance.position = shelf_positions[i]

	print("12 worker stools generated.")
	print("2 production shelves generated.")
	print("Production furniture generation completed.")


func _build_stool(s: Node3D) -> void:
	var wood = "worktable_wood.tres"
	var dark = "machine_dark_metal.tres"

	# Round wooden seat
	var seat = MeshInstance3D.new()
	seat.name = "Seat"

	var mesh = CylinderMesh.new()
	mesh.top_radius = 0.2
	mesh.bottom_radius = 0.2
	mesh.height = 0.05
	mesh.radial_segments = 16
	mesh.rings = 1

	seat.mesh = mesh
	seat.position = Vector3(0, 0.48, 0)
	seat.material_override = load(MAT_PATH + wood)

	s.add_child(seat)
	seat.owner = s

	# Four steel legs
	var index = 0

	for x in [-0.13, 0.13]:
		for z in [-0.13, 0.13]:
			index += 1

			_box(s, "Leg%02d" % index,
				Vector3(0.04, 0.46, 0.04),
				Vector3(x, 0.23, z), dark)

	# Lower support braces
	for z in [-0.13, 0.13]:
		_box(s, "HorizontalBrace",
			Vector3(0.26, 0.03, 0.03),
			Vector3(0, 0.18, z), dark)

	for x in [-0.13, 0.13]:
		_box(s, "SideBrace",
			Vector3(0.03, 0.03, 0.26),
			Vector3(x, 0.18, 0), dark)

	_collision(s,
		Vector3(0.4, 0.51, 0.4),
		Vector3(0, 0.255, 0))


func _build_shelf(s: Node3D) -> void:
	var dark = "machine_dark_metal.tres"
	var wood = "worktable_shelf.tres"
	var box_mat = "worktable_wood.tres"
	var white = "pressure_gauge_face.tres"
	var rubber = "footwear_sole.tres"

	# Four vertical supports
	var index = 0

	for x in [-0.7, 0.7]:
		for z in [-0.23, 0.23]:
			index += 1

			_box(s, "Support%02d" % index,
				Vector3(0.05, 1.8, 0.05),
				Vector3(x, 0.9, z), dark)

	# Four shelf levels
	for i in range(4):
		var y = 0.15 + i * 0.5

		_box(s, "ShelfLevel%02d" % (i + 1),
			Vector3(1.45, 0.04, 0.5),
			Vector3(0, y, 0), wood)

		for z in [-0.23, 0.23]:
			_box(s, "ShelfBeam",
				Vector3(1.4, 0.05, 0.05),
				Vector3(0, y - 0.04, z), dark)

	# Storage boxes
	for level in range(3):
		var base_y = 0.17 + level * 0.5

		for x in [-0.43, 0, 0.43]:
			_box(s, "StorageBox",
				Vector3(0.36, 0.24, 0.4),
				Vector3(x, base_y + 0.12, 0),
				box_mat)

			_box(s, "BoxLid",
				Vector3(0.38, 0.03, 0.42),
				Vector3(x, base_y + 0.255, 0),
				box_mat)

			_box(s, "BoxLabel",
				Vector3(0.14, 0.07, 0.01),
				Vector3(x, base_y + 0.13, 0.205),
				white)

	# Footwear material stacks on top shelf
	for x in [-0.4, 0, 0.4]:
		for i in range(3):
			_box(s, "MaterialStack",
				Vector3(0.28, 0.03, 0.35),
				Vector3(x, 1.69 + i * 0.03, 0),
				rubber)

	# Shelf identification sign
	_box(s, "ShelfSign",
		Vector3(0.65, 0.14, 0.02),
		Vector3(0, 1.86, 0.23),
		"machine_blue.tres")

	var label = Label3D.new()
	label.name = "ShelfText"
	label.text = "PRODUCTION MATERIALS"
	label.font_size = 32
	label.pixel_size = 0.001
	label.outline_size = 0
	label.position = Vector3(0, 1.86, 0.25)

	s.add_child(label)
	label.owner = s

	_collision(s,
		Vector3(1.5, 1.8, 0.5),
		Vector3(0, 0.9, 0))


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


func _collision(
	parent: Node3D,
	dimensions: Vector3,
	pos: Vector3
) -> void:
	var body = StaticBody3D.new()
	body.name = "FurnitureCollision"

	parent.add_child(body)
	body.owner = parent

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = dimensions

	collision.shape = shape
	collision.position = pos

	body.add_child(collision)
	collision.owner = parent


func _save_model(
	model: Node3D,
	file_name: String
) -> PackedScene:
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		return null

	var result = ResourceSaver.save(
		packed, MODEL_PATH + file_name
	)

	model.free()

	if result != OK:
		return null

	return ResourceLoader.load(
	MODEL_PATH + file_name,
	"PackedScene",
	ResourceLoader.CACHE_MODE_IGNORE
) as PackedScene
