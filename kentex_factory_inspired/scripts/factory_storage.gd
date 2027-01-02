
@tool
extends EditorScript

const MAT_PATH = "res://kentex_factory_inspired/materials/"
const MODEL_PATH = "res://kentex_factory_inspired/models/"

var root: Node3D
var materials: Dictionary = {}


func _run() -> void:
	root = EditorInterface.get_edited_scene_root()

	if root == null or root.name != "KentexFactory":
		push_error("Open KentexFactory first.")
		return

	var groups = [
		"Storage/GroundFloor/IndustrialRacks",
		"Storage/GroundFloor/WoodenPallets",
		"Storage/GroundFloor/StorageBoxes",
		"Storage/GroundFloor/RawMaterials",
		"Storage/GroundFloor/ChemicalStorage",
		"Storage/GroundFloor/StorageSigns",
		"Storage/SecondFloor/MaterialStorage",
		"Storage/SecondFloor/FinishedProducts"
	]

	for path in groups:
		var group = root.get_node_or_null(path)

		if group == null:
			push_error("Missing group: " + path)
			return

		if group.get_child_count() > 0:
			push_error("Group already contains nodes: " + path)
			return

	_prepare_materials()

	# Create reusable scenes.
	var rack = Node3D.new()
	rack.name = "IndustrialRack"
	_build_rack(rack)

	var pallet = Node3D.new()
	pallet.name = "WoodenPallet"
	_build_pallet(pallet)

	var crate = Node3D.new()
	crate.name = "StorageBox"
	_build_box(crate)

	var rubber = Node3D.new()
	rubber.name = "RubberSheetStack"
	_build_rubber(rubber)

	var fabric = Node3D.new()
	fabric.name = "FabricRoll"
	_build_fabric(fabric)

	var drum = Node3D.new()
	drum.name = "ChemicalDrum"
	_build_drum(drum)

	var adhesive = Node3D.new()
	adhesive.name = "AdhesiveContainer"
	_build_adhesive(adhesive)

	var models = {
		"rack": _save_model(rack, "industrial_storage_rack"),
		"pallet": _save_model(pallet, "wooden_storage_pallet"),
		"box": _save_model(crate, "material_storage_box"),
		"rubber": _save_model(rubber, "rubber_sheet_stack"),
		"fabric": _save_model(fabric, "fabric_material_roll"),
		"drum": _save_model(drum, "chemical_storage_drum"),
		"adhesive": _save_model(adhesive, "adhesive_storage_container")
	}

	for key in models:
		if models[key] == null:
			push_error("Could not save model: " + key)
			return

	# Ground-floor racks along rear wall.
	var rack_positions = [
		Vector3(-10, 0, -8.3),
		Vector3(-7.5, 0, -8.3),
		Vector3(-5, 0, -8.3),
		Vector3(-2.5, 0, -8.3)
	]

	for i in range(4):
		_place(
			models["rack"], groups[0],
			"IndustrialRack%02d" % (i + 1),
			rack_positions[i]
		)

	# Ground-floor pallets.
	var pallet_positions = [
		Vector3(-11, 0, -3),
		Vector3(-11, 0, -1),
		Vector3(-11, 0, 1),
		Vector3(11, 0, -3),
		Vector3(11, 0, 0),
		Vector3(11, 0, 2)
	]

	for i in range(6):
		_place(
			models["pallet"], groups[1],
			"WoodenPallet%02d" % (i + 1),
			pallet_positions[i]
		)

	# Two boxes on each of four pallets.
	for i in range(4):
		for j in range(2):
			var pos = pallet_positions[i]
			pos.x += -0.23 if j == 0 else 0.23
			pos.y = 0.14

			_place(
				models["box"], groups[2],
				"StorageBox%02d" % (i * 2 + j + 1),
				pos
			)

	# Rubber sheet stacks.
	for i in range(4):
		var pos = pallet_positions[4 + i / 2]
		pos.z += -0.20 if i % 2 == 0 else 0.20
		pos.y = 0.14

		_place(
			models["rubber"], groups[3],
			"RubberStack%02d" % (i + 1), pos
		)

	# Chemical drums near right rear wall.
	for i in range(4):
		_place(
			models["drum"], groups[4],
			"ChemicalDrum%02d" % (i + 1),
			Vector3(10.8, 0, -8.1 + i * 0.75)
		)

	# Second-floor fabric rolls.
	for i in range(6):
		_place(
			models["fabric"], groups[6],
			"FabricRoll%02d" % (i + 1),
			Vector3(-11, 0, -7 + i * 0.55)
		)

	# Second-floor adhesive containers.
	for i in range(6):
		_place(
			models["adhesive"], groups[6],
			"AdhesiveContainer%02d" % (i + 1),
			Vector3(10.8, 0, -7 + i * 0.5)
		)

	# Finished product boxes.
	for i in range(4):
		_place(
			models["box"], groups[7],
			"FinishedProductBox%02d" % (i + 1),
			Vector3(-2.5 + i * 0.55, 0, 8.1)
		)

	# Storage identification signs.
	_sign(
		groups[5], "RawMaterialSign",
		"RAW MATERIAL STORAGE",
		Vector3(-6.25, 2.2, -8.7),
		"machine_blue.tres"
	)

	_sign(
		groups[5], "ChemicalStorageSign",
		"CHEMICAL STORAGE",
		Vector3(10.5, 2.2, -8.7),
		"safety_yellow.tres"
	)

	_sign(
		groups[5], "StorageWarningSign",
		"KEEP WALKWAYS CLEAR",
		Vector3(-11.5, 2.2, 1.5),
		"safety_yellow.tres",
		90.0
	)

	EditorInterface.mark_scene_as_unsaved()

	print("4 industrial storage racks generated.")
	print("6 wooden pallets generated.")
	print("12 storage and product boxes generated.")
	print("4 rubber sheet stacks generated.")
	print("6 fabric rolls generated.")
	print("4 chemical drums generated.")
	print("6 adhesive containers generated.")
	print("3 storage signs generated.")
	print("Storage generation completed.")


func _prepare_materials() -> void:
	_create_material(
		"storage_cardboard.tres",
		Color("#B89B70"), 0.0, 0.95
	)

	_create_material(
		"storage_pallet_wood.tres",
		Color("#98754F"), 0.0, 0.90
	)

	_create_material(
		"storage_fabric.tres",
		Color("#7C8994"), 0.0, 0.95
	)

	_create_material(
		"storage_chemical_drum.tres",
		Color("#557D8D"), 0.55, 0.50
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


func _build_rack(s: Node3D) -> void:
	var dark = "machine_dark_metal.tres"
	var wood = "worktable_shelf.tres"

	for x in [-0.9, 0.9]:
		for z in [-0.3, 0.3]:
			_box(
				s, "Support",
				Vector3(0.06, 2.1, 0.06),
				Vector3(x, 1.05, z), dark
			)

	for i in range(4):
		var y = 0.15 + i * 0.55

		_box(
			s, "Shelf",
			Vector3(1.86, 0.05, 0.66),
			Vector3(0, y, 0), wood
		)

		for z in [-0.3, 0.3]:
			_box(
				s, "ShelfBeam",
				Vector3(1.8, 0.06, 0.06),
				Vector3(0, y - 0.05, z), dark
			)

		if i < 3:
			for x in [-0.55, 0, 0.55]:
				_box(
					s, "MaterialBox",
					Vector3(0.45, 0.35, 0.48),
					Vector3(x, y + 0.20, 0),
					"storage_cardboard.tres"
				)

	_collision(
		s, Vector3(1.86, 2.1, 0.66),
		Vector3(0, 1.05, 0)
	)


func _build_pallet(s: Node3D) -> void:
	var wood = "storage_pallet_wood.tres"

	for x in [-0.38, 0, 0.38]:
		_box(
			s, "PalletSupport",
			Vector3(0.12, 0.10, 0.8),
			Vector3(x, 0.05, 0), wood
		)

	for i in range(5):
		_box(
			s, "PalletSlat",
			Vector3(1.0, 0.04, 0.14),
			Vector3(0, 0.12, -0.32 + i * 0.16),
			wood
		)

	_collision(
		s, Vector3(1.0, 0.14, 0.8),
		Vector3(0, 0.07, 0)
	)


func _build_box(s: Node3D) -> void:
	_box(
		s, "BoxBody",
		Vector3(0.42, 0.38, 0.55),
		Vector3(0, 0.19, 0),
		"storage_cardboard.tres"
	)

	_box(
		s, "PackingTape",
		Vector3(0.06, 0.01, 0.55),
		Vector3(0, 0.39, 0),
		"storage_pallet_wood.tres"
	)

	_box(
		s, "BoxLabel",
		Vector3(0.16, 0.09, 0.01),
		Vector3(0, 0.23, 0.28),
		"pressure_gauge_face.tres"
	)

	_collision(
		s, Vector3(0.42, 0.38, 0.55),
		Vector3(0, 0.19, 0)
	)


func _build_rubber(s: Node3D) -> void:
	for i in range(6):
		_box(
			s, "RubberSheet",
			Vector3(0.8, 0.04, 0.35),
			Vector3(0, 0.02 + i * 0.04, 0),
			"footwear_sole.tres"
		)

	_collision(
		s, Vector3(0.8, 0.24, 0.35),
		Vector3(0, 0.12, 0)
	)


func _build_fabric(s: Node3D) -> void:
	var roll = _cylinder(
		s, "FabricBody",
		0.18, 0.85,
		Vector3(0, 0.18, 0),
		"storage_fabric.tres"
	)

	roll.rotation_degrees.z = 90.0

	var core = _cylinder(
		s, "FabricCore",
		0.06, 0.87,
		Vector3(0, 0.18, 0),
		"storage_cardboard.tres"
	)

	core.rotation_degrees.z = 90.0

	_collision(
		s, Vector3(0.87, 0.36, 0.36),
		Vector3(0, 0.18, 0)
	)


func _build_drum(s: Node3D) -> void:
	_cylinder(
		s, "DrumBody",
		0.29, 0.85,
		Vector3(0, 0.43, 0),
		"storage_chemical_drum.tres"
	)

	for y in [0.08, 0.30, 0.60, 0.83]:
		_cylinder(
			s, "ReinforcementRing",
			0.30, 0.04,
			Vector3(0, y, 0),
			"machine_dark_metal.tres"
		)

	_cylinder(
		s, "DrumLid",
		0.30, 0.03,
		Vector3(0, 0.87, 0),
		"machine_polished_steel.tres"
	)

	_cylinder(
		s, "DrumCap",
		0.06, 0.03,
		Vector3(0.13, 0.90, 0),
		"machine_dark_metal.tres"
	)

	_box(
		s, "ChemicalLabel",
		Vector3(0.23, 0.18, 0.02),
		Vector3(0, 0.48, 0.29),
		"safety_yellow.tres"
	)

	_label(
		s, "ChemicalText",
		"ADHESIVE\nCAUTION",
		Vector3(0, 0.48, 0.31),
		0.0007, Color("#292C30")
	)

	_collision(
		s, Vector3(0.60, 0.92, 0.60),
		Vector3(0, 0.46, 0)
	)


func _build_adhesive(s: Node3D) -> void:
	_cylinder(
		s, "ContainerBody",
		0.16, 0.35,
		Vector3(0, 0.18, 0),
		"adhesive_container.tres"
	)

	_cylinder(
		s, "ContainerLid",
		0.17, 0.03,
		Vector3(0, 0.37, 0),
		"machine_dark_metal.tres"
	)

	_box(
		s, "ContainerLabel",
		Vector3(0.18, 0.13, 0.01),
		Vector3(0, 0.20, 0.16),
		"safety_yellow.tres"
	)

	_label(
		s, "ContainerText",
		"ADHESIVE",
		Vector3(0, 0.20, 0.17),
		0.0006, Color("#292C30")
	)

	_collision(
		s, Vector3(0.34, 0.39, 0.34),
		Vector3(0, 0.20, 0)
	)


func _box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: String
) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.name = node_name

	var mesh = BoxMesh.new()
	mesh.size = size

	node.mesh = mesh
	node.position = pos
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent

	return node


func _cylinder(
	parent: Node3D,
	node_name: String,
	radius: float,
	height: float,
	pos: Vector3,
	mat: String
) -> MeshInstance3D:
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
	node.material_override = _material(mat)

	parent.add_child(node, true)
	node.owner = parent

	return node


func _collision(
	parent: Node3D,
	size: Vector3,
	pos: Vector3
) -> void:
	var body = StaticBody3D.new()
	body.name = "StorageCollision"

	parent.add_child(body)
	body.owner = parent

	var node = CollisionShape3D.new()
	node.name = "MainBodyCollision"

	var shape = BoxShape3D.new()
	shape.size = size

	node.shape = shape
	node.position = pos

	body.add_child(node)
	node.owner = parent


func _label(
	parent: Node3D,
	node_name: String,
	value: String,
	pos: Vector3,
	pixel: float,
	color: Color
) -> Label3D:
	var label = Label3D.new()
	label.name = node_name
	label.text = value
	label.font_size = 32
	label.pixel_size = pixel
	label.modulate = color
	label.outline_size = 0
	label.position = pos

	parent.add_child(label)
	label.owner = parent

	return label


func _sign(
	group_path: String,
	node_name: String,
	value: String,
	pos: Vector3,
	mat: String,
	rotation_y: float = 0.0
) -> void:
	var group = root.get_node(group_path)
	var sign = Node3D.new()
	sign.name = node_name

	group.add_child(sign)
	sign.owner = root
	sign.position = pos
	sign.rotation_degrees.y = rotation_y

	var board = _box(
		sign, "SignBoard",
		Vector3(1.5, 0.30, 0.04),
		Vector3.ZERO, mat
	)

	board.owner = root

	var color = Color.WHITE

	if mat == "safety_yellow.tres":
		color = Color("#292C30")

	var label = _label(
		sign, "SignText", value,
		Vector3(0, 0, 0.03),
		0.002, color
	)

	label.owner = root


func _save_model(
	model: Node3D,
	file_name: String
) -> PackedScene:
	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		return null

	var path = MODEL_PATH + file_name + ".tscn"
	var result = ResourceSaver.save(packed, path)

	model.free()

	if result != OK:
		return null

	return ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene


func _place(
	model: PackedScene,
	group_path: String,
	node_name: String,
	pos: Vector3
) -> void:
	var group = root.get_node(group_path)
	var instance = model.instantiate()

	instance.name = node_name
	group.add_child(instance)
	instance.owner = root
	instance.position = pos
