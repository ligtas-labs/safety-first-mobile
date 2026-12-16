@tool
extends EditorScenePostImport
## Expose the skinned parts at stable paths for the fitting room and NPC scenes.

func _post_import(scene: Node) -> Object:
	var skeleton := scene.get_node("CrewRig/Skeleton3D") as Skeleton3D
	for child in skeleton.get_children():
		if child is MeshInstance3D:
			child.owner = null
			child.reparent(scene, false)
			child.owner = scene
			child.skeleton = child.get_path_to(skeleton)
			child.visible = child.name in [&"Uniform", &"Face0", &"Cut0", &"Helmet", &"Vest", &"Boots", &"Gloves", &"Glasses"]
	var animator := scene.get_node("AnimationPlayer") as AnimationPlayer
	for clip in animator.get_animation_list():
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return scene
