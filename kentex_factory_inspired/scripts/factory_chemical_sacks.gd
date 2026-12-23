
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
		"MaintenanceArea/ChemicalStorage"
	)

	if group == null:
		push_error("ChemicalStorage group not found.")
		return

	if group.get_child_count() > 0:
		push_error("ChemicalStorage already contains nodes.")
		return

	var model = Node3D.new()
	model.name = "IndustrialChemicalSack"

	var paper = "chemical_sack_paper.tres"
	var seam = "chemical_sack_seam.tres"
	var yellow = "safety_yellow.tres"

	# Rounded sack body.
	var sack = MeshInstance3D.new()
	sack.name = "SackBody"

	var mesh = SphereMesh.new()
	mesh.radius = 0.30
	mesh.height = 0.60
	mesh.radial_segments = 16
	mesh.rings = 8

	sack.mesh = mesh
	sack.scale = Vector3(1.00, 0.33, 0.67)
	sack.position = Vector3(0, 0.10, 0)
	sack.material_override = _material(paper)

	model.add_child(sack)
	sack.owner = model

	# Sealed ends.
	for x in [-0.27, 0.27]:
		_box(model, "SealedEnd",
			Vector3(0.06, 0.04, 0.30),
			Vector3(x, 0.10, 0), seam)

	# Packaging seam.
	_box(model, "PackagingSeam",
		Vector3(0.45, 0.008, 0.025),
		Vector3(0, 0.19, -0.05), seam)

	# Chemical identification label.
	_box(model, "ChemicalLabelBoard",
		Vector3(0.24, 0.008, 0.12),
		Vector3(0, 0.20, 0.02), yellow)

	var label = Label3D.new()
	label.name = "ChemicalLabel"
	label.text = "INDUSTRIAL\nCHEMICAL"
	label.font_size = 32
	label.pixel_size = 0.0008
	label.modulate = Color("#292C30")
	label.outline_size = 0
	label.position = Vector3(0, 0.21, 0.02)
	label.rotation_degrees.x = -90.0

	model.add_child(label)
	label.owner = model

	# Simplified sack collision.
	var body = StaticBody3D.new()
	body.name = "SackCollision"

	model.add_child(body)
	body.owner = model

	var collision = CollisionShape3D.new()
	collision.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = Vector3(0.60, 0.20, 0.40)

	collision.shape = shape
	collision.position = Vector3(0, 0.10, 0)

	body.add_child(collision)
	collision.owner = model

	# Save reusable sack scene.
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Could not pack chemical sack.")
		return

	var path = MODEL_PATH + "industrial_chemical_sack.tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		push_error("Could not save chemical sack.")
		return

	var saved = ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene

	if saved == null:
		push_error("Could not reload chemical sack.")
		return

	# Create six sacks in a three-level stack.
	# Placement is provisional and must be checked
	# against existing equipment and escape routes.

	var positions = [
		Vector3(-10.50, 0.00, 5.00),
		Vector3(-10.50, 0.00, 5.45),
		Vector3(-10.50, 0.20, 5.00),
		Vector3(-10.50, 0.20, 5.45),
		Vector3(-10.50, 0.40, 5.00),
		Vector3(-10.50, 0.40, 5.45)
	]

	for i in range(positions.size()):
		var instance = saved.instantiate()
		instance.name = "ChemicalSack%02d" % (i + 1)

		group.add_child(instance)
		instance.owner = root
		instance.position = positions[i]

	EditorInterface.mark_scene_as_unsaved()

	print("Six industrial chemical sacks generated.")
	print("Reusable chemical sack scene saved.")
	print("Chemical storage generation completed.")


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
