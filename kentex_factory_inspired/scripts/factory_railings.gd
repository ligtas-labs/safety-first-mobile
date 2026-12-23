
@tool
extends EditorScript

const RAIL_MATERIAL = preload(
	"res://kentex_factory_inspired/materials/industrial_handrail.tres"
)

var scene_root: Node


func _run() -> void:
	scene_root = EditorInterface.get_edited_scene_root()

	if scene_root == null:
		push_error("Open the KentexFactory scene first.")
		return

	var stairs = scene_root.get_node_or_null(
		"Structure/Staircase"
	)

	if stairs == null:
		push_error("Staircase node not found.")
		return

	var paths = [
		"Handrails/LowerFlightRails",
		"Handrails/UpperFlightRails",
		"Handrails/LandingRails",
		"Guardrails/LeftEdge",
		"Guardrails/RightEdge",
		"Guardrails/FrontEdge"
	]

	for path in paths:
		var container = stairs.get_node_or_null(path)

		if container == null:
			push_error("Missing node: " + path)
			return

		if container.get_child_count() > 0:
			push_error("Container is not empty: " + path)
			return

	var lower = stairs.get_node(paths[0])
	var upper = stairs.get_node(paths[1])
	var landing = stairs.get_node(paths[2])
	var left = stairs.get_node(paths[3])
	var right = stairs.get_node(paths[4])
	var front = stairs.get_node(paths[5])

	# Lower flight handrails
	for x in [6.10, 7.40]:
		create_railing(
			lower,
			Vector3(x, 0.00, 3.33),
			Vector3(x, 2.625, 7.25),
			4
		)

	# Upper flight handrails
	for x in [7.60, 8.90]:
		create_railing(
			upper,
			Vector3(x, 2.625, 7.25),
			Vector3(x, 5.25, 3.00),
			4
		)

	# Intermediate landing railings
	create_railing(
		landing,
		Vector3(6.10, 2.625, 7.25),
		Vector3(6.10, 2.625, 8.75),
		2
	)

	create_railing(
		landing,
		Vector3(8.90, 2.625, 7.25),
		Vector3(8.90, 2.625, 8.75),
		2
	)

	create_railing(
		landing,
		Vector3(6.10, 2.625, 8.75),
		Vector3(8.90, 2.625, 8.75),
		4
	)

	# Second-floor guardrails
	create_railing(
		left,
		Vector3(5.95, 5.25, 3.00),
		Vector3(5.95, 5.25, 9.00),
		7
	)

	create_railing(
		right,
		Vector3(9.05, 5.25, 3.00),
		Vector3(9.05, 5.25, 9.00),
		7
	)

	# Protect the lower-flight opening.
	# Leave the upper-flight exit open.
	create_railing(
		front,
		Vector3(5.95, 5.25, 2.95),
		Vector3(7.50, 5.25, 2.95),
		3
	)

	print("Staircase railings generated successfully!")


func create_railing(
	parent: Node3D,
	start: Vector3,
	end: Vector3,
	post_count: int
) -> void:

	var section = Node3D.new()
	section.name = "RailSection"

	parent.add_child(section, true)
	section.owner = scene_root

	# Vertical posts
	for i in range(post_count):
		var t = float(i) / float(post_count - 1)
		var pos = start.lerp(end, t)

		create_box(
			section,
			"Post%02d" % (i + 1),
			Vector3(0.06, 1.00, 0.06),
			pos + Vector3(0, 0.50, 0)
		)

	# Top handrail
	create_rail(
		section,
		"TopRail",
		start + Vector3(0, 1.00, 0),
		end + Vector3(0, 1.00, 0),
		0.06
	)

	# Intermediate rail
	create_rail(
		section,
		"MiddleRail",
		start + Vector3(0, 0.50, 0),
		end + Vector3(0, 0.50, 0),
		0.04
	)


func create_rail(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	thickness: float
) -> void:

	var length = start.distance_to(end)

	var rail = create_box(
		parent,
		node_name,
		Vector3(thickness, thickness, length),
		(start + end) / 2.0
	)

	rail.look_at(end, Vector3.UP)


func create_box(
	parent: Node3D,
	node_name: String,
	box_size: Vector3,
	pos: Vector3
) -> MeshInstance3D:

	var instance = MeshInstance3D.new()
	var mesh = BoxMesh.new()

	mesh.size = box_size

	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = RAIL_MATERIAL
	instance.position = pos

	parent.add_child(instance)
	instance.owner = scene_root

	# Matching collision
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1

	instance.add_child(body)
	body.owner = scene_root

	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()

	shape.size = box_size
	collision.shape = shape

	body.add_child(collision)
	collision.owner = scene_root

	return instance
