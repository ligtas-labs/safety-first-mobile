
@tool
extends EditorScript

const TREAD_MATERIAL = preload(
	"res://kentex_factory_inspired/materials/steel_stair_tread.tres"
)

const STEEL_MATERIAL = preload(
	"res://kentex_factory_inspired/materials/industrial_steel.tres"
)

const RISE: float = 0.175
const TREAD_DEPTH: float = 0.28
const TREAD_WIDTH: float = 1.30
const TREAD_THICKNESS: float = 0.08
const TREAD_COUNT: int = 14


func _run() -> void:
	var root = EditorInterface.get_edited_scene_root()

	if root == null:
		push_error("Open the KentexFactory scene first.")
		return

	var staircase = root.get_node_or_null(
		"Structure/Staircase"
	)

	if staircase == null:
		push_error("Staircase node not found.")
		return

	var lower = staircase.get_node_or_null("LowerFlight")
	var upper = staircase.get_node_or_null("UpperFlight")

	if lower == null or upper == null:
		push_error("LowerFlight or UpperFlight is missing.")
		return

	if lower.get_child_count() > 0 or upper.get_child_count() > 0:
		push_error("Flight containers must be empty.")
		return

	for i in range(TREAD_COUNT):
		var lower_y = (i + 1) * RISE
		var lower_z = 3.47 + (i * TREAD_DEPTH)

		create_box(
			lower,
			root,
			"Tread%02d" % (i + 1),
			Vector3(TREAD_WIDTH, TREAD_THICKNESS, TREAD_DEPTH),
			Vector3(6.75, lower_y - 0.04, lower_z),
			Vector3.ZERO,
			TREAD_MATERIAL
		)

		var upper_y = 2.625 + ((i + 1) * RISE)
		var upper_z = 7.11 - (i * TREAD_DEPTH)

		create_box(
			upper,
			root,
			"Tread%02d" % (i + 1),
			Vector3(TREAD_WIDTH, TREAD_THICKNESS, TREAD_DEPTH),
			Vector3(8.25, upper_y - 0.04, upper_z),
			Vector3.ZERO,
			TREAD_MATERIAL
		)

	create_stringers(lower, root, 6.75, 1.3125, 5.29, -32.0)
	create_stringers(upper, root, 8.25, 3.9375, 5.29, 32.0)

	print("Staircase generated successfully!")


func create_stringers(
	parent: Node3D,
	root: Node,
	center_x: float,
	center_y: float,
	center_z: float,
	angle: float
) -> void:

	for i in range(2):
		var offset = -0.55 if i == 0 else 0.55

		create_box(
			parent,
			root,
			"Stringer%02d" % (i + 1),
			Vector3(0.12, 0.25, 4.72),
			Vector3(
				center_x + offset,
				center_y - 0.20,
				center_z
			),
			Vector3(angle, 0, 0),
			STEEL_MATERIAL
		)


func create_box(
	parent: Node3D,
	root: Node,
	node_name: String,
	box_size: Vector3,
	pos: Vector3,
	rot: Vector3,
	mat: Material
) -> void:

	var instance = MeshInstance3D.new()
	var box = BoxMesh.new()

	box.size = box_size

	instance.name = node_name
	instance.mesh = box
	instance.material_override = mat
	instance.position = pos
	instance.rotation_degrees = rot

	parent.add_child(instance)
	instance.owner = root
