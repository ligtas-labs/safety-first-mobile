class_name ObjectPool
extends Node
## Reusable 3D Object Pool manager to avoid runtime instantiation stutter on mobile.

var _scenes: Dictionary = {}
var _parents: Dictionary = {}
var _available: Dictionary = {}
var _active: Dictionary = {}


func register_pool(key: StringName, scene: PackedScene, parent: Node, prewarm: int = 0) -> void:
	_scenes[key] = scene
	_parents[key] = parent
	if not _available.has(key):
		_available[key] = []
	if not _active.has(key):
		_active[key] = []
	for _i in range(prewarm):
		var inst := _create_instance(key)
		if inst != null:
			_deactivate(inst)
			_available[key].append(inst)


func acquire(key: StringName, xform: Transform3D = Transform3D.IDENTITY) -> Node3D:
	if not _scenes.has(key):
		return null
	var pool: Array = _available[key]
	var inst: Node3D = null
	while not pool.is_empty():
		var candidate = pool.pop_back()
		if is_instance_valid(candidate):
			inst = candidate
			break
	if inst == null:
		inst = _create_instance(key)
	if inst == null:
		return null
	inst.transform = xform
	_activate(inst)
	_active[key].append(inst)
	return inst


func release(key: StringName, inst: Node3D) -> void:
	if not is_instance_valid(inst):
		return
	if _active.has(key):
		_active[key].erase(inst)
	_deactivate(inst)
	if _available.has(key) and not _available[key].has(inst):
		_available[key].append(inst)


func release_all(key: StringName) -> void:
	if not _active.has(key):
		return
	var active_copy: Array = _active[key].duplicate()
	for inst in active_copy:
		release(key, inst)


func active_nodes(key: StringName) -> Array:
	return _active.get(key, []).duplicate()


func active_count(key: StringName) -> int:
	return _active.get(key, []).size()


func available_count(key: StringName) -> int:
	return _available.get(key, []).size()


func _create_instance(key: StringName) -> Node3D:
	var scene: PackedScene = _scenes.get(key)
	var parent: Node = _parents.get(key)
	if scene == null or not is_instance_valid(parent):
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	parent.add_child(inst)
	return inst


func _activate(node: Node3D) -> void:
	node.visible = true
	node.process_mode = Node.PROCESS_MODE_INHERIT
	for shape in node.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = false


func _deactivate(node: Node3D) -> void:
	node.visible = false
	node.process_mode = Node.PROCESS_MODE_DISABLED
	for shape in node.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = true
