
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

	var vegetation = exterior.get_node("Vegetation")
	var lighting = exterior.get_node("ExteriorLighting")
	var signs = exterior.get_node("SafetySigns")

	for group in [vegetation, lighting, signs]:
		if group.get_child_count() > 0:
			push_warning("Exterior details already exist.")
			return

	if exterior.has_node("EnvironmentalDetails"):
		push_warning("Environmental details already exist.")
		return

	var details = create_group(
		exterior, "EnvironmentalDetails"
	)

	# Existing materials.
	var steel = load(MATERIAL_PATH + "industrial_steel.tres")
	var dark = load(MATERIAL_PATH + "machine_dark_metal.tres")
	var concrete = load(MATERIAL_PATH + "exterior_concrete.tres")
	var green = load(MATERIAL_PATH + "assembly_area_green.tres")
	var yellow = load(MATERIAL_PATH + "safety_yellow.tres")
	var red = load(MATERIAL_PATH + "button_red.tres")

	# New materials.
	var bark = create_material(
		"tree_bark", Color("#75604A"), 0.95
	)

	var leaves = create_material(
		"tree_leaves", Color("#527747"), 0.95
	)

	var light_leaves = create_material(
		"tree_leaves_light", Color("#73945B"), 0.95
	)

	var lamp = create_material(
		"exterior_lamp_face", Color("#E8E5D5"), 0.40
	)

	var trees = create_group(vegetation, "Trees")
	var shrubs = create_group(vegetation, "Shrubs")

	# Trees outside the perimeter walls.
	var tree_index = 1

	for x in [-26.00, 26.00]:
		for z in [-16.00, -8.00, 0.00, 8.00, 16.00, 23.00]:

			var tree = create_group(
				trees, "Tree%02d" % tree_index
			)

			tree.position = Vector3(x, -0.20, z)

			var height = 2.80 + float(tree_index % 3) * 0.30

			build_tree(
				tree, height, bark, leaves, light_leaves
			)

			tree_index += 1

	# Shrubs along the rear perimeter.
	for i in range(8):
		var shrub = create_group(
			shrubs, "Shrub%02d" % (i + 1)
		)

		shrub.position = Vector3(
			-17.50 + float(i) * 5.00,
			-0.20,
			-23.00
		)

		create_sphere(
			shrub, "Foliage",
			0.55,
			Vector3(0.00, 0.40, 0.00),
			Vector3(1.20, 0.75, 1.00),
			light_leaves
		)

	# Six exterior lamp posts.
	var lamp_positions = [
		Vector3(-20.50, 0.00, -12.00),
		Vector3(20.50, 0.00, -12.00),
		Vector3(-20.50, 0.00, 8.00),
		Vector3(20.50, 0.00, 8.00),
		Vector3(-6.00, 0.00, 23.00),
		Vector3(6.00, 0.00, 23.00)
	]

	for i in range(lamp_positions.size()):
		var post = create_group(
			lighting, "LampPost%02d" % (i + 1)
		)

		post.position = lamp_positions[i]

		if i % 2 == 1:
			post.rotation_degrees.y = 180.0

		build_lamp_post(
			post, steel, dark, concrete, lamp
		)

	# Four exterior waste bins.
	var bin_positions = [
		Vector3(-5.00, 0.00, 11.00),
		Vector3(5.00, 0.00, 11.00),
		Vector3(-19.00, 0.00, 11.00),
		Vector3(19.00, 0.00, 11.00)
	]

	for i in range(bin_positions.size()):
		var bin = create_group(
			details, "WasteBin%02d" % (i + 1)
		)

		bin.position = bin_positions[i]

		build_waste_bin(bin, green, dark)

	# Outdoor workplace safety signs.
	build_sign(
		signs, "AssemblyPointSign",
		"EMERGENCY\nASSEMBLY POINT",
		Vector3(-15.00, 0.00, 12.50),
		green, steel, Color.WHITE, 0.0
	)

	build_sign(
		signs, "LoadingAreaSign",
		"CAUTION\nLOADING AREA",
		Vector3(17.00, 0.00, 8.00),
		yellow, steel, Color.BLACK, 0.0
	)

	build_sign(
		signs, "StorageAreaSign",
		"MATERIAL\nSTORAGE AREA",
		Vector3(-17.00, 0.00, 7.00),
		green, steel, Color.WHITE, 0.0
	)

	build_sign(
		signs, "NoSmokingSign",
		"NO\nSMOKING",
		Vector3(5.00, 0.00, 24.00),
		red, steel, Color.WHITE, 0.0
	)

	build_sign(
		signs, "SpeedLimitSign",
		"SPEED LIMIT\n10 km/h",
		Vector3(-5.00, 0.00, 24.00),
		yellow, steel, Color.BLACK, 0.0
	)

	build_sign(
		signs, "KeepClearSign",
		"EMERGENCY EXIT\nKEEP CLEAR",
		Vector3(9.50, 0.00, -10.00),
		green, steel, Color.WHITE, 180.0
	)

	print("Exterior vegetation, lighting and safety signs generated successfully.")


func build_tree(
	parent: Node3D,
	height: float,
	bark: Material,
	leaves: Material,
	light_leaves: Material
) -> void:

	create_cylinder(
		parent, "Trunk",
		0.10, 0.18, height,
		Vector3(0.00, height / 2.00, 0.00),
		bark, true
	)

	create_sphere(
		parent, "MainCanopy",
		1.30,
		Vector3(0.00, height, 0.00),
		Vector3(1.00, 0.85, 1.00),
		leaves
	)

	create_sphere(
		parent, "LeftCanopy",
		0.85,
		Vector3(-0.75, height - 0.25, 0.00),
		Vector3(1.00, 0.85, 1.00),
		light_leaves
	)

	create_sphere(
		parent, "RightCanopy",
		0.85,
		Vector3(0.75, height - 0.20, 0.00),
		Vector3(1.00, 0.85, 1.00),
		leaves
	)


func build_lamp_post(
	parent: Node3D,
	steel: Material,
	dark: Material,
	concrete: Material,
	lamp: Material
) -> void:

	create_box(
		parent, "ConcreteBase",
		Vector3(0.45, 0.20, 0.45),
		Vector3(0.00, 0.10, 0.00),
		concrete, true
	)

	create_cylinder(
		parent, "SteelPole",
		0.05, 0.08, 4.50,
		Vector3(0.00, 2.45, 0.00),
		steel, true
	)

	create_box(
		parent, "LampArm",
		Vector3(0.90, 0.08, 0.08),
		Vector3(0.45, 4.66, 0.00),
		steel, false
	)

	create_box(
		parent, "LampHousing",
		Vector3(0.40, 0.12, 0.22),
		Vector3(0.85, 4.62, 0.00),
		dark, false
	)

	create_box(
		parent, "LampFace",
		Vector3(0.34, 0.02, 0.16),
		Vector3(0.85, 4.55, 0.00),
		lamp, false
	)

	# Daytime scene: lights disabled by default.
	var light = OmniLight3D.new()
	light.name = "ExteriorLight"
	light.position = Vector3(0.85, 4.45, 0.00)
	light.light_color = Color("#FFF4DD")
	light.light_energy = 1.20
	light.omni_range = 8.00
	light.shadow_enabled = false
	light.visible = false

	parent.add_child(light)
	light.owner = scene_root


func build_waste_bin(
	parent: Node3D,
	green: Material,
	dark: Material
) -> void:

	create_box(
		parent, "BinBody",
		Vector3(0.50, 0.75, 0.45),
		Vector3(0.00, 0.38, 0.00),
		green, true
	)

	create_box(
		parent, "BinLid",
		Vector3(0.55, 0.06, 0.50),
		Vector3(0.00, 0.79, 0.00),
		dark, false
	)

	create_box(
		parent, "LidHandle",
		Vector3(0.18, 0.04, 0.06),
		Vector3(0.00, 0.84, 0.00),
		dark, false
	)


func build_sign(
	parent: Node3D,
	node_name: String,
	sign_text: String,
	pos: Vector3,
	board_material: Material,
	steel: Material,
	text_color: Color,
	rotation_y: float
) -> void:

	var sign_node = create_group(parent, node_name)
	sign_node.position = pos
	sign_node.rotation_degrees.y = rotation_y

	create_box(
		sign_node, "SignPost",
		Vector3(0.08, 2.00, 0.08),
		Vector3(0.00, 1.00, 0.00),
		steel, true
	)

	create_box(
		sign_node, "SignBoard",
		Vector3(1.20, 0.65, 0.06),
		Vector3(0.00, 1.85, 0.00),
		board_material, false
	)

	var label = Label3D.new()
	label.name = "SignText"
	label.text = sign_text
	label.font_size = 48
	label.pixel_size = 0.0025
	label.modulate = text_color
	label.outline_size = 0
	label.position = Vector3(0.00, 1.85, 0.04)

	sign_node.add_child(label)
	label.owner = scene_root


func create_group(
	parent: Node,
	node_name: String
) -> Node3D:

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


func create_mesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	pos: Vector3,
	material: Material
) -> MeshInstance3D:

	var instance = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos

	parent.add_child(instance)
	instance.owner = scene_root

	return instance


func add_collision(
	parent: Node3D,
	shape: Shape3D
) -> void:

	var body = StaticBody3D.new()
	body.name = "StaticBody3D"

	parent.add_child(body)
	body.owner = scene_root

	var collision = CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = shape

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

	var mesh = BoxMesh.new()
	mesh.size = size

	var instance = create_mesh(
		parent, node_name, mesh, pos, material
	)

	if with_collision:
		var shape = BoxShape3D.new()
		shape.size = size
		add_collision(instance, shape)

	return instance


func create_cylinder(
	parent: Node3D,
	node_name: String,
	top_radius: float,
	bottom_radius: float,
	height: float,
	pos: Vector3,
	material: Material,
	with_collision: bool
) -> MeshInstance3D:

	var mesh = CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1

	var instance = create_mesh(
		parent, node_name, mesh, pos, material
	)

	if with_collision:
		var shape = CylinderShape3D.new()
		shape.radius = bottom_radius
		shape.height = height
		add_collision(instance, shape)

	return instance


func create_sphere(
	parent: Node3D,
	node_name: String,
	radius: float,
	pos: Vector3,
	mesh_scale: Vector3,
	material: Material
) -> MeshInstance3D:

	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.00
	mesh.radial_segments = 8
	mesh.rings = 4

	var instance = create_mesh(
		parent, node_name, mesh, pos, material
	)

	instance.scale = mesh_scale

	return instance
