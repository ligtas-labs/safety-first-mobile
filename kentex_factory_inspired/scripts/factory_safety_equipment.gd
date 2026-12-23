
@tool
extends EditorScript

const MODEL_PATH = "res://kentex_factory_inspired/models/"

var materials: Dictionary = {}


func _run() -> void:
	var root = EditorInterface.get_edited_scene_root()

	if root == null or root.name != "KentexFactory":
		push_error("Open KentexFactory first.")
		return

	var hazards = root.get_node_or_null("Hazards")

	if hazards == null:
		push_error("Hazards container not found.")
		return

	var ground: Node3D = null

	for child in hazards.get_children():
		if child is Node3D:
			if "ground" in str(child.name).to_lower():
				ground = child
				break

	if ground == null:
		push_error("Ground-floor hazard container not found.")
		return

	var safety = _group(ground, "SafetyEquipment", root)
	var electrical = _group(ground, "ElectricalHazards", root)

	# Materials are generated automatically.
	_make_mat("red", "#BD2929", 0.35, 0.45)
	_make_mat("dark", "#292D30", 0.20, 0.65)
	_make_mat("steel", "#A7ADB3", 0.80, 0.35)
	_make_mat("grey", "#858B90", 0.40, 0.55)
	_make_mat("white", "#EEEEEE", 0.00, 0.60)
	_make_mat("yellow", "#E8BC28", 0.00, 0.55)
	_make_mat("green", "#168343", 0.00, 0.50)

	var extinguisher = _save_model(
		_extinguisher(),
		"fire_extinguisher.tscn"
	)

	var alarm = _save_model(
		_fire_alarm(),
		"fire_alarm_button.tscn"
	)

	var panel = _save_model(
		_electrical_panel(),
		"electrical_distribution_panel.tscn"
	)

	var sign = _save_model(
		_exit_sign(),
		"emergency_exit_sign.tscn"
	)

	# Front wall equipment.
	_place(safety, extinguisher, root,
		"FireExtinguisher01",
		Vector3(2.65, 0.90, 8.82), 180.0)

	_place(safety, alarm, root,
		"FireAlarm01",
		Vector3(3.15, 1.40, 8.82), 180.0)

	_place(safety, sign, root,
		"EntranceExitSign",
		Vector3(0, 3.85, 8.82), 180.0)

	# Rear wall equipment.
	_place(safety, extinguisher, root,
		"FireExtinguisher02",
		Vector3(6.65, 0.90, -8.82), 0.0)

	_place(safety, alarm, root,
		"FireAlarm02",
		Vector3(7.05, 1.40, -8.82), 0.0)

	_place(safety, sign, root,
		"RearExitSign",
		Vector3(8.00, 3.15, -8.82), 0.0)

	# Closed electrical panel.
	_place(electrical, panel, root,
		"ElectricalPanel01",
		Vector3(10.50, 1.30, 8.82), 180.0)

	EditorInterface.mark_scene_as_unsaved()

	print("Safety equipment generation finished.")


# FIRE EXTINGUISHER MODEL

func _extinguisher() -> Node3D:
	var model = Node3D.new()
	model.name = "FireExtinguisher"

	_cylinder(model, "MainCylinder",
		0.09, 0.36,
		Vector3(0, 0.18, 0.13), "red")

	_cylinder(model, "CylinderNeck",
		0.035, 0.06,
		Vector3(0, 0.39, 0.13), "steel")

	_box(model, "Valve",
		Vector3(0.08, 0.04, 0.06),
		Vector3(0, 0.43, 0.13), "steel")

	_box(model, "Handle",
		Vector3(0.12, 0.025, 0.04),
		Vector3(0, 0.47, 0.13), "dark")

	_box(model, "TriggerLever",
		Vector3(0.10, 0.015, 0.04),
		Vector3(0, 0.50, 0.13), "red")

	_box(model, "Hose",
		Vector3(0.025, 0.25, 0.025),
		Vector3(0.12, 0.28, 0.14), "dark")

	_box(model, "HoseNozzle",
		Vector3(0.045, 0.07, 0.045),
		Vector3(0.12, 0.12, 0.14), "dark")

	_box(model, "MountingPlate",
		Vector3(0.12, 0.32, 0.025),
		Vector3(0, 0.20, 0.015), "steel")

	_box(model, "InstructionLabel",
		Vector3(0.11, 0.13, 0.01),
		Vector3(0, 0.18, 0.221), "white")

	_label(model, "ExtinguisherText",
		"FIRE\nEXTINGUISHER",
		Vector3(0, 0.18, 0.23),
		0.00035, Color.BLACK)

	_collision(model,
		Vector3(0.30, 0.52, 0.24),
		Vector3(0, 0.26, 0.12))

	return model


# FIRE ALARM MODEL

func _fire_alarm() -> Node3D:
	var model = Node3D.new()
	model.name = "FireAlarmButton"

	_box(model, "AlarmHousing",
		Vector3(0.16, 0.16, 0.07),
		Vector3(0, 0, 0.035), "red")

	_box(model, "ButtonFrame",
		Vector3(0.12, 0.085, 0.01),
		Vector3(0, -0.015, 0.075), "white")

	_box(model, "AlarmButton",
		Vector3(0.065, 0.04, 0.012),
		Vector3(0, -0.015, 0.085), "dark")

	_label(model, "AlarmText",
		"FIRE ALARM",
		Vector3(0, 0.055, 0.073),
		0.0005, Color.WHITE)

	_collision(model,
		Vector3(0.16, 0.16, 0.10),
		Vector3(0, 0, 0.05))

	return model


# ELECTRICAL PANEL MODEL

func _electrical_panel() -> Node3D:
	var model = Node3D.new()
	model.name = "ElectricalDistributionPanel"

	_box(model, "PanelHousing",
		Vector3(0.55, 0.70, 0.17),
		Vector3(0, 0, 0.085), "grey")

	_box(model, "PanelDoor",
		Vector3(0.52, 0.67, 0.025),
		Vector3(0, 0, 0.18), "grey")

	_box(model, "DoorHandle",
		Vector3(0.035, 0.12, 0.045),
		Vector3(0.20, 0, 0.21), "dark")

	for y in [-0.22, 0.22]:
		_box(model, "DoorHinge",
			Vector3(0.04, 0.065, 0.035),
			Vector3(-0.26, y, 0.19), "steel")

	_box(model, "WarningLabel",
		Vector3(0.29, 0.16, 0.008),
		Vector3(0, 0.12, 0.20), "yellow")

	_label(model, "WarningText",
		"CAUTION\nELECTRICAL PANEL",
		Vector3(0, 0.12, 0.21),
		0.0006, Color.BLACK)

	_collision(model,
		Vector3(0.55, 0.70, 0.24),
		Vector3(0, 0, 0.12))

	return model


# EMERGENCY EXIT SIGN MODEL

func _exit_sign() -> Node3D:
	var model = Node3D.new()
	model.name = "EmergencyExitSign"

	_box(model, "SignHousing",
		Vector3(0.65, 0.19, 0.04),
		Vector3(0, 0, 0.02), "green")

	_label(model, "ExitText",
		"EXIT",
		Vector3(0, 0, 0.045),
		0.0035, Color.WHITE)

	return model


# HELPER FUNCTIONS

func _make_mat(
	key: String,
	color: String,
	metallic: float,
	roughness: float
) -> void:
	var mat = StandardMaterial3D.new()

	mat.albedo_color = Color(color)
	mat.metallic = metallic
	mat.roughness = roughness

	materials[key] = mat


func _group(
	parent: Node3D,
	node_name: String,
	root: Node
) -> Node3D:
	var existing = parent.get_node_or_null(node_name)

	if existing is Node3D:
		return existing

	var group = Node3D.new()
	group.name = node_name

	parent.add_child(group)
	group.owner = root

	return group


func _box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: String
) -> void:
	var node = MeshInstance3D.new()
	var mesh = BoxMesh.new()

	node.name = node_name
	mesh.size = size

	node.mesh = mesh
	node.position = pos
	node.material_override = materials[mat]

	parent.add_child(node, true)
	node.owner = parent


func _cylinder(
	parent: Node3D,
	node_name: String,
	radius: float,
	height: float,
	pos: Vector3,
	mat: String
) -> void:
	var node = MeshInstance3D.new()
	var mesh = CylinderMesh.new()

	node.name = node_name
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1

	node.mesh = mesh
	node.position = pos
	node.material_override = materials[mat]

	parent.add_child(node, true)
	node.owner = parent


func _label(
	parent: Node3D,
	node_name: String,
	value: String,
	pos: Vector3,
	pixel: float,
	color: Color
) -> void:
	var node = Label3D.new()

	node.name = node_name
	node.text = value
	node.font_size = 32
	node.pixel_size = pixel
	node.modulate = color
	node.outline_size = 0
	node.position = pos

	parent.add_child(node)
	node.owner = parent


func _collision(
	model: Node3D,
	size: Vector3,
	pos: Vector3
) -> void:
	var body = StaticBody3D.new()
	body.name = "EquipmentCollision"

	model.add_child(body)
	body.owner = model

	var shape = BoxShape3D.new()
	shape.size = size

	var collision = CollisionShape3D.new()
	collision.name = "MainCollision"
	collision.shape = shape
	collision.position = pos

	body.add_child(collision)
	collision.owner = model


func _save_model(
	model: Node3D,
	file_name: String
) -> PackedScene:
	var path = MODEL_PATH + file_name

	# Preserve any existing reusable model.
	if ResourceLoader.exists(path):
		model.free()
		return load(path) as PackedScene

	var packed = PackedScene.new()

	if packed.pack(model) != OK:
		model.free()
		push_error("Failed to pack " + file_name)
		return null

	var result = ResourceSaver.save(packed, path)
	model.free()

	if result != OK:
		push_error("Failed to save " + file_name)
		return null

	return ResourceLoader.load(
		path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE
	) as PackedScene


func _place(
	parent: Node3D,
	scene: PackedScene,
	root: Node,
	node_name: String,
	pos: Vector3,
	angle: float
) -> void:
	if scene == null:
		return

	if parent.has_node(node_name):
		return

	var instance = scene.instantiate() as Node3D
	instance.name = node_name

	parent.add_child(instance)
	instance.owner = root
	instance.global_position = pos
	instance.global_rotation_degrees = Vector3(0, angle, 0)

	print("Installed: " + node_name)
