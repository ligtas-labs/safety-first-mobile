extends CanvasLayer
## Select Models in the sandbox area menu. Only the inspected GLB is instantiated.
signal closed

@export var model_folder := "res://content/"
@onready var picker: OptionButton = %Picker
@onready var stage: SubViewport = %Stage
@onready var pivot: Node3D = %Pivot
@onready var camera: Camera3D = %Camera
var paths: Array[String] = []
var current: Node3D
var frame_size := 1.0
var zoom := 1.0


func discover() -> Array[String]:
	var result: Array[String] = []
	_scan(model_folder, result)
	result.sort_custom(func(a: String, b: String): return a.get_file().naturalnocasecmp_to(b.get_file()) < 0)
	return result


func _scan(folder: String, result: Array[String]) -> void:
	for entry in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			_scan(folder.path_join(entry), result)
		elif entry.get_extension().to_lower() in ["glb", "gltf", "obj"]:
			result.append(folder.path_join(entry))


func _ready() -> void:
	%Back.pressed.connect(close)
	%Prev.pressed.connect(_step.bind(-1))
	%Next.pressed.connect(_step.bind(1))
	%ZoomIn.pressed.connect(_zoom.bind(1.24))
	%ZoomOut.pressed.connect(_zoom.bind(0.81))
	%Viewer.gui_input.connect(_drag)
	picker.item_selected.connect(inspect)
	stage.size_changed.connect(_frame)


func open() -> void:
	paths = discover()
	picker.clear()
	for path in paths:
		picker.add_item(path.get_file().get_basename().capitalize())
	show()
	if not paths.is_empty():
		inspect(maxi(0, paths.find("res://content/shared/construction/models/CementPallet.glb")))


func close() -> void:
	hide()
	if is_instance_valid(current):
		current.free()
	closed.emit()


func _step(delta: int) -> void:
	if paths: inspect(posmod(picker.selected + delta, paths.size()))


func inspect(index: int) -> void:
	if is_instance_valid(current): current.free()
	picker.select(index)
	var resource := load(paths[index])
	if resource is PackedScene:
		current = resource.instantiate()
	elif resource is Mesh:
		var part := MeshInstance3D.new()
		part.mesh = resource
		current = part
	else:
		return
	pivot.rotation = Vector3.ZERO
	pivot.add_child(current)
	var bounds := AABB()
	var parts := current.find_children("*", "MeshInstance3D", true, false)
	if current is MeshInstance3D: parts.append(current)
	for part: MeshInstance3D in parts:
		if not part.mesh: continue
		var box: AABB = part.global_transform * part.get_aabb()
		bounds = bounds.merge(box) if bounds.has_surface() else box
	current.position -= bounds.get_center()
	frame_size = maxf(bounds.size.length(), 0.1)
	pivot.rotation_degrees = Vector3(16, -28, 0)
	zoom = 1.0
	_frame()
	%Source.text = "%d / %d    %s" % [index + 1, paths.size(), paths[index].trim_prefix("res://")]


func _frame() -> void:
	camera.position.z = frame_size * 1.25
	camera.far = maxf(100.0, frame_size * 3.0)
	camera.size = frame_size * maxf(1.0, float(stage.size.y) / maxi(stage.size.x, 1)) / zoom


func _zoom(factor: float) -> void:
	zoom = clampf(zoom * factor, 0.4, 5.0)
	_frame()


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.12)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(0.89)
	var delta := Vector2.ZERO
	if event is InputEventScreenDrag:
		delta = event.relative
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		delta = event.relative
	pivot.rotation.x = clampf(pivot.rotation.x + delta.y * 0.009, -1.55, 1.55)
	pivot.rotation.y += delta.x * 0.009
