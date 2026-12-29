
@tool
extends EditorScript

var scene_root: Node3D
var exterior: Node3D

const MATERIAL_PATH := "res://kentex_factory_inspired/materials/"


func _run() -> void:
	scene_root = EditorInterface.get_edited_scene_root() as Node3D

	if scene_root == null or scene_root.name != "KentexFactory":
		push_error("Open kentex_factory.tscn first.")
		return

	if scene_root.has_node("Exterior"):
		push_warning("Exterior already exists. Generation cancelled.")
		return

	# Create exterior hierarchy.
	exterior = create_group(scene_root, "Exterior")

	var terrain = create_group(exterior, "Terrain")
	var pavements = create_group(exterior, "Pavements")
	var roads = create_group(exterior, "Roads")

	var remaining_groups = [
		"PerimeterWalls",
		"Gates",
		"Guardhouse",
		"LoadingArea",
		"OutdoorStorage",
		"AssemblyArea",
		"Vegetation",
		"ExteriorLighting",
		"SafetySigns"
	]

	for group_name in remaining_groups:
		create_group(exterior, group_name)

	# Create reusable exterior materials.
	var ground_mat = create_material(
		"exterior_ground",
		Color("#929C83"),
		0.95
	)

	var concrete_mat = create_material(
		"exterior_concrete",
		Color("#B7B7AF"),
		0.90
	)

	var asphalt_mat = create_material(
		"exterior_asphalt",
		Color("#505357"),
		0.95
	)

	var marking_mat = create_material(
		"road_marking",
		Color("#E5D69B"),
		0.85
	)

	# Ground terrain.
	create_box(
		terrain,
		"GroundTerrain",
		Vector3(80.00, 0.20, 80.00),
		Vector3(0.00, -0.30, 0.00),
		ground_mat,
		true
	)

	# Concrete compound pavement.
	create_box(
		pavements,
		"CompoundPavement",
		Vector3(44.00, 0.20, 46.00),
		Vector3(0.00, -0.11, 3.00),
		concrete_mat,
		true
	)

	# Public asphalt road.
	create_box(
		roads,
		"PublicRoad",
		Vector3(80.00, 0.20, 8.00),
		Vector3(0.00, -0.10, 30.00),
		asphalt_mat,
		true
	)

	# Factory driveway.
	create_box(
		roads,
		"FactoryDriveway",
		Vector3(6.00, 0.02, 17.00),
		Vector3(0.00, 0.00, 17.50),
		asphalt_mat,
		false
	)

	# Public road center markings.
	for i in range(16):
		var x = -37.50 + float(i) * 5.00

		create_box(
			roads,
			"RoadMarking%02d" % (i + 1),
			Vector3(3.00, 0.02, 0.15),
			Vector3(x, 0.01, 30.00),
			marking_mat,
			false
		)

	print("Exterior foundation generated successfully.")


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
