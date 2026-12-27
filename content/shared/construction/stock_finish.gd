@tool
extends EditorScenePostImport
## One shared surface atlas for timber, metal, masonry and painted yard models.

func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		part.material_override = load("res://content/shared/hazards/site_surfaces.tres")
	return scene
