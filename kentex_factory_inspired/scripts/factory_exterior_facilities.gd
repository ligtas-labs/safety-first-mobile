
@tool
extends EditorScript

var scene_root: Node3D

const MATERIAL_PATH := "res://kentex_factory_inspired/materials/"


func _run() -> void:
	scene_root = EditorInterface.get_edited_scene_root() as Node3D

	if scene_root == null or scene_root.name != "KentexFactory":
		push_error("Open kentex_factory.tscn first.")
		return

	var exterior = scene_root.get_node_or_null("Exterior")

	if exterior == null:
		push_error("Generate exterior foundation first.")
		return

	var guardhouse = exterior.get_node("Guardhouse")
	var loading = exterior.get_node("LoadingArea")
	var storage = exterior.get_node("OutdoorStorage")
	var assembly = exterior.get_node("AssemblyArea")

	for group in [guardhouse, loading, storage, assembly]:
		if group.get_child_count() > 0:
			push_warning("Exterior facilities already exist.")
			return

	# Existing materials.
	var concrete = load(MATERIAL_PATH + "exterior_concrete.tres")
	var steel = load(MATERIAL_PATH + "industrial_steel.tres")
	var roof = load(MATERIAL_PATH + "metal_roofing.tres")
	var dark = load(MATERIAL_PATH + "machine_dark_metal.tres")
	var wood = load(MATERIAL_PATH + "worktable_wood.tres")
	var shelf = load(MATERIAL_PATH + "worktable_shelf.tres")
	var yellow = load(MATERIAL_PATH + "safety_yellow.tres")

	# New reusable materials.
	var glass = create_material(
		"guardhouse_glass",
		Color("#7795A6"),
		0.20
	)

	var assembly_green = create_material(
		"assembly_area_green",
		Color("#54865F"),
		0.90
	)

	var white = create_material(
		"exterior_white_marking",
		Color("#E8E8E0"),
		0.85
	)

	# Facility positions.
	guardhouse.position = Vector3(9.00, 0.00, 22.00)
	loading.position = Vector3(17.00, 0.00, 0.00)
	storage.position = Vector3(-17.00, 0.00, 0.00)
	assembly.position = Vector3(-15.00, 0.00, 17.00)

	build_guardhouse(
		guardhouse, concrete, steel, roof, dark, glass
	)

	build_loading_area(
		loading, concrete, yellow
	)

	build_storage_area(
		storage, concrete, wood, shelf, yellow
	)

	build_assembly_area(
		assembly, assembly_green, white
	)

	print("All four exterior facilities generated successfully.")


func build_guardhouse(
	parent: Node3D,
	concrete: Material,
	steel: Material,
	roof: Material,
	dark: Material,
	glass: Material
) -> void:

	# Foundation.
	create_box(
		parent, "Foundation",
		Vector3(3.20, 0.15, 3.20),
		Vector3(0.00, 0.07, 0.00),
		concrete, true
	)

	# Rear wall.
	create_box(
		parent, "RearWall",
		Vector3(3.00, 2.50, 0.15),
		Vector3(0.00, 1.40, -1.43),
		concrete, true
	)

	# Side walls and windows.
	for x in [-1.43, 1.43]:
		var side = "Left" if x < 0 else "Right"

		create_box(
			parent, side + "LowerWall",
			Vector3(0.15, 1.00, 3.00),
			Vector3(x, 0.65, 0.00),
			concrete, true
		)

		create_box(
			parent, side + "UpperWall",
			Vector3(0.15, 0.60, 3.00),
			Vector3(x, 2.35, 0.00),
			concrete, true
		)

		for z in [-1.05, 1.05]:
			var suffix = "Rear" if z < 0 else "Front"

			create_box(
				parent, side + suffix + "Pier",
				Vector3(0.15, 0.90, 0.90),
				Vector3(x, 1.60, z),
				concrete, true
			)

		create_box(
			parent, side + "Window",
			Vector3(0.06, 0.90, 1.20),
			Vector3(x, 1.60, 0.00),
			glass, true
		)

		create_box(
			parent, side + "WindowDivider",
			Vector3(0.10, 0.90, 0.06),
			Vector3(x, 1.60, 0.00),
			steel, false
		)

	# Front wall and door.
	create_box(
		parent, "FrontLeftWall",
		Vector3(1.20, 2.50, 0.15),
		Vector3(-0.90, 1.40, 1.43),
		concrete, true
	)

	create_box(
		parent, "FrontRightWall",
		Vector3(0.90, 2.50, 0.15),
		Vector3(1.05, 1.40, 1.43),
		concrete, true
	)

	create_box(
		parent, "DoorHeader",
		Vector3(0.90, 0.40, 0.15),
		Vector3(0.15, 2.45, 1.43),
		concrete, true
	)

	create_box(
		parent, "SecurityDoor",
		Vector3(0.86, 2.10, 0.08),
		Vector3(0.15, 1.20, 1.43),
		steel, true
	)

	create_box(
		parent, "DoorHandle",
		Vector3(0.04, 0.15, 0.06),
		Vector3(0.48, 1.15, 1.50),
		dark, false
	)

	# Roof and fascia.
	create_box(
		parent, "Roof",
		Vector3(3.60, 0.15, 3.60),
		Vector3(0.00, 2.73, 0.00),
		roof, true
	)

	create_box(
		parent, "FrontFascia",
		Vector3(3.60, 0.20, 0.08),
		Vector3(0.00, 2.68, 1.78),
		dark, false
	)

	# Guardhouse identification.
	create_label(
		parent, "GuardhouseLabel",
		"SECURITY",
		Vector3(0.00, 2.68, 1.83),
		48, 0.005, Color.WHITE
	)


func build_loading_area(
	parent: Node3D,
	concrete: Material,
	yellow: Material
) -> void:

	create_box(
		parent, "LoadingSurface",
		Vector3(6.00, 0.04, 14.00),
		Vector3(0.00, 0.01, 0.00),
		concrete, true
	)

	create_boundary(
		parent, 6.00, 14.00, 0.10, 0.04, yellow
	)

	# Divide loading area into two bays.
	create_box(
		parent, "BayDivider",
		Vector3(5.80, 0.01, 0.10),
		Vector3(0.00, 0.04, 0.00),
		yellow, false
	)

	for z in [-6.00, 6.00]:
		var suffix = "01" if z < 0 else "02"

		create_box(
			parent, "WheelStop" + suffix,
			Vector3(2.40, 0.12, 0.20),
			Vector3(0.00, 0.09, z),
			yellow, true
		)


func build_storage_area(
	parent: Node3D,
	concrete: Material,
	wood: Material,
	shelf: Material,
	yellow: Material
) -> void:

	create_box(
		parent, "StorageSurface",
		Vector3(6.00, 0.04, 12.00),
		Vector3(0.00, 0.01, 0.00),
		concrete, true
	)

	create_boundary(
		parent, 6.00, 12.00, 0.10, 0.04, yellow
	)

	# Six palletized wooden shipping crates.
	var index = 1

	for x in [-1.50, 1.50]:
		for z in [-3.50, 0.00, 3.50]:

			var crate = create_group(
				parent,
				"StorageCrate%02d" % index
			)

			crate.position = Vector3(x, 0.03, z)

			create_pallet(crate, wood, shelf)

			var crate_height = 0.80 if index % 2 == 0 else 0.60

			create_box(
				crate, "CrateBody",
				Vector3(1.00, crate_height, 0.80),
				Vector3(
					0.00,
					0.14 + crate_height / 2.00,
					0.00
				),
				wood, true
			)

			for strip_x in [-0.40, 0.40]:
				var suffix = "Left" if strip_x < 0 else "Right"

				create_box(
					crate, suffix + "FrontStrip",
					Vector3(0.08, crate_height, 0.03),
					Vector3(
						strip_x,
						0.14 + crate_height / 2.00,
						0.41
					),
					shelf, false
				)

				create_box(
					crate, suffix + "RearStrip",
					Vector3(0.08, crate_height, 0.03),
					Vector3(
						strip_x,
						0.14 + crate_height / 2.00,
						-0.41
					),
					shelf, false
				)

			index += 1


func create_pallet(
	parent: Node3D,
	wood: Material,
	shelf: Material
) -> void:

	for i in range(3):
		create_box(
			parent, "PalletSupport%02d" % (i + 1),
			Vector3(0.12, 0.10, 0.90),
			Vector3(-0.45 + float(i) * 0.45, 0.05, 0.00),
			shelf, true
		)

	for i in range(5):
		create_box(
			parent, "PalletSlat%02d" % (i + 1),
			Vector3(1.20, 0.04, 0.14),
			Vector3(0.00, 0.12, -0.36 + float(i) * 0.18),
			wood, false
		)


func build_assembly_area(
	parent: Node3D,
	green: Material,
	white: Material
) -> void:

	create_box(
		parent, "AssemblySurface",
		Vector3(8.00, 0.04, 8.00),
		Vector3(0.00, 0.01, 0.00),
		green, true
	)

	create_boundary(
		parent, 8.00, 8.00, 0.12, 0.04, white
	)

	# Four directional arrows pointing inward.
	for i in range(4):
		var arrow = create_group(
			parent, "AssemblyArrow%02d" % (i + 1)
		)

		arrow.rotation_degrees.y = float(i) * 90.0

		create_box(
			arrow, "ArrowStem",
			Vector3(0.18, 0.01, 0.70),
			Vector3(0.00, 0.04, 2.70),
			white, false
		)

		var left = create_box(
			arrow, "ArrowHeadLeft",
			Vector3(0.15, 0.01, 0.50),
			Vector3(-0.14, 0.04, 2.25),
			white, false
		)

		left.rotation_degrees.y = -45.0

		var right = create_box(
			arrow, "ArrowHeadRight",
			Vector3(0.15, 0.01, 0.50),
			Vector3(0.14, 0.04, 2.25),
			white, false
		)

		right.rotation_degrees.y = 45.0

	var label = create_label(
		parent,
		"AssemblyGroundLabel",
		"EMERGENCY\nASSEMBLY AREA",
		Vector3(0.00, 0.05, 0.00),
		64, 0.015, Color.WHITE
	)

	label.rotation_degrees.x = -90.0


func create_boundary(
	parent: Node3D,
	width: float,
	depth: float,
	line_width: float,
	height: float,
	material: Material
) -> void:

	for z in [-depth / 2.00 + line_width / 2.00,
		depth / 2.00 - line_width / 2.00]:

		var side = "Rear" if z < 0 else "Front"

		create_box(
			parent, side + "Boundary",
			Vector3(width, 0.01, line_width),
			Vector3(0.00, height, z),
			material, false
		)

	for x in [-width / 2.00 + line_width / 2.00,
		width / 2.00 - line_width / 2.00]:

		var side = "Left" if x < 0 else "Right"

		create_box(
			parent, side + "Boundary",
			Vector3(line_width, 0.01, depth - line_width * 2.00),
			Vector3(x, height, 0.00),
			material, false
		)


func create_label(
	parent: Node3D,
	node_name: String,
	label_text: String,
	pos: Vector3,
	font_size: int,
	pixel_size: float,
	color: Color
) -> Label3D:

	var label = Label3D.new()
	label.name = node_name
	label.text = label_text
	label.position = pos
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_size = 0

	parent.add_child(label)
	label.owner = scene_root

	return label


func create_group(parent: Node, node_name: String) -> Node3D:
	var group = Node3D.new()
	group.name = node_name
	parent.add_child(group)
	group.owner = scene_root
	return group


func create_material(
	material_name: String,
	color: Color,
	roughness: float
) -> Material:

	var path = MATERIAL_PATH + material_name + ".tres"

	if ResourceLoader.exists(path):
		return load(path)

	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.00
	material.roughness = roughness
	material.metallic_specular = 0.25

	var result = ResourceSaver.save(material, path)

	if result != OK:
		push_warning("Could not save material: " + path)

	return material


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
