
@tool
extends EditorScript

const MODEL_PATH = "res://kentex_factory_inspired/models/"


func _run() -> void:
	var root = EditorInterface.get_edited_scene_root()

	if root == null or root.name != "KentexFactory":
		push_error("Open KentexFactory first.")
		return

	var group = root.get_node_or_null(
		"Hazards/SecondFloor/SafetyEquipment"
	)

	if group == null:
		push_error("Second-floor SafetyEquipment not found.")
		return

	var extinguisher = load(
		MODEL_PATH + "fire_extinguisher.tscn"
	) as PackedScene

	var alarm = load(
		MODEL_PATH + "fire_alarm_button.tscn"
	) as PackedScene

	var sign = load(
		MODEL_PATH + "emergency_exit_sign.tscn"
	) as PackedScene

	if extinguisher == null or alarm == null or sign == null:
		push_error("Required safety models are missing.")
		return

	_place(
		group, root, extinguisher,
		"FireExtinguisher03",
		Vector3(11.875, 6.155, -2.35),
		-90.0
	)

	_place(
		group, root, extinguisher,
		"FireExtinguisher04",
		Vector3(11.875, 6.155, 2.20),
		-90.0
	)

	_place(
		group, root, alarm,
		"FireAlarm03",
		Vector3(11.875, 6.655, 2.55),
		-90.0
	)

	_place(
		group, root, sign,
		"StaircaseExitSign",
		Vector3(8.25, 7.655, 8.875),
		180.0
	)

	EditorInterface.mark_scene_as_unsaved()

	print("Second-floor safety equipment generation completed.")


func _place(
	parent: Node3D,
	root: Node,
	scene: PackedScene,
	node_name: String,
	pos: Vector3,
	angle: float
) -> void:
	if parent.has_node(node_name):
		print("Already installed: " + node_name)
		return

	var instance = scene.instantiate() as Node3D
	instance.name = node_name

	parent.add_child(instance)
	instance.owner = root

	instance.global_position = pos
	instance.global_rotation_degrees = Vector3(0, angle, 0)

	print("Installed: " + node_name)
