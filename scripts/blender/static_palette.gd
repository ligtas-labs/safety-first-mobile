@tool
extends EditorScenePostImport
## Bake opaque, solid-colour props into one surface per finish at import.
## The source models stay editable. UV-mapped materials, rigs and effects opt out.

func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if part.skin == null and part.mesh is ArrayMesh:
			part.mesh = _batch(part.mesh)
	return scene


func _batch(source: ArrayMesh) -> ArrayMesh:
	var groups := {}
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as StandardMaterial3D
		if not mat or mat.albedo_texture or mat.normal_enabled or mat.emission_enabled or mat.transparency:
			return source
		if mat.vertex_color_use_as_albedo or source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return source
		var finish := [mat.roughness, mat.metallic, mat.metallic_specular, mat.cull_mode]
		if not groups.has(finish):
			groups[finish] = []
		groups[finish].append(i)
	if groups.size() == source.get_surface_count():
		return source

	var result := ImporterMesh.new()
	for surfaces in groups.values():
		var mat := source.surface_get_material(surfaces[0]).duplicate() as StandardMaterial3D
		mat.albedo_color = Color.WHITE
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		result.add_surface(Mesh.PRIMITIVE_TRIANGLES, _combine(source, surfaces), [], {}, mat)
	result.generate_lods(60.0, 25.0, [])
	return result.get_mesh()


func _combine(source: ArrayMesh, surfaces: Array) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in surfaces:
		var data := source.surface_get_arrays(i)
		var mat := source.surface_get_material(i) as StandardMaterial3D
		var start := vertices.size()
		vertices.append_array(data[Mesh.ARRAY_VERTEX])
		normals.append_array(data[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize(vertices.size() - start)
		tint.fill(mat.albedo_color)
		colors.append_array(tint)
		if data[Mesh.ARRAY_INDEX] == null:
			for index in range(start, vertices.size()):
				indices.append(index)
		else:
			for index in data[Mesh.ARRAY_INDEX]:
				indices.append(start + index)

	var combined := []
	combined.resize(Mesh.ARRAY_MAX)
	combined[Mesh.ARRAY_VERTEX] = vertices
	combined[Mesh.ARRAY_NORMAL] = normals
	combined[Mesh.ARRAY_COLOR] = colors
	combined[Mesh.ARRAY_INDEX] = indices
	return combined
