extends RefCounted
## Level-only batching. Opt in fixed modules, never moving or interactive hazards.
## The original bodies and collision shapes remain in the scene.

const Batch = preload("res://content/shared/construction/static_batch.tscn")


static func group_site(site: Node3D) -> void:
	var sets := {}
	for module in site.get_children():
		if not module.is_in_group(&"static_site_module"):
			continue
		for part: MeshInstance3D in module.find_children("*", "MeshInstance3D", true, false):
			if not part.mesh or not part.is_visible_in_tree():
				continue
			var key := [part.mesh, part.material_override, part.cast_shadow, part.layers]
			if not sets.has(key):
				sets[key] = []
			sets[key].append(part)
	for parts in sets.values():
		if parts.size() < 3:
			continue
		var batch: MultiMeshInstance3D = Batch.instantiate()
		var sample: MeshInstance3D = parts.front()
		batch.material_override = sample.material_override
		batch.layers = sample.layers
		batch.cast_shadow = sample.cast_shadow
		batch.multimesh.mesh = sample.mesh
		batch.multimesh.instance_count = parts.size()
		var inverse := site.global_transform.affine_inverse()
		for i in parts.size():
			var part: MeshInstance3D = parts[i]
			batch.multimesh.set_instance_transform(i, inverse * part.global_transform)
			part.hide()
		site.add_child(batch)
