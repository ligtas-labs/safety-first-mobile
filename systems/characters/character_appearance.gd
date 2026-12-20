class_name CharacterAppearance
extends RefCounted
## Applies a CharacterProfile to a character node using per-instance surface overrides.
## Never mutates shared mesh or material resources globally.


static func apply_profile(root: Node, profile: Resource) -> void:
	if root == null or profile == null:
		return
	if root.has_node("Cut0"):
		root.scale = Vector3(profile.build_scale, profile.height_scale, profile.build_scale)
		for i in 4:
			root.get_node("Cut%d" % i).visible = i == profile.hair_variant
			root.get_node("Face%d" % i).visible = i == profile.face_variant
		root.get_node("Stubble").visible = profile.facial_hair == "stubble"
		root.get_node("Mustache").visible = profile.facial_hair == "mustache"
		root.get_node("IDCard").visible = profile.has_id_card and profile.role != "Visitor"
		set_gear(root, &"Gloves", profile.gloves)
		set_gear(root, &"Boots", profile.boots)
	var palette := {
		"Skin": profile.skin_tone,
		"Shirt": profile.shirt_color,
		"Vest": profile.vest_color,
		"Helmet": profile.helmet_color,
		"Pants": profile.trouser_color,
		"Hair": profile.hair_color,
		"Boots": profile.boots_color,
	}
	# Keep one material per colour slot alive for the full lifetime of this rig,
	# including while its individual skinned children are released.
	var overrides: Dictionary = root.get_meta(&"crew_materials", {})
	root.set_meta(&"crew_materials", overrides)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null or not palette.has(source.resource_name):
				continue
			if not overrides.has(source):
				var material := source.duplicate() as StandardMaterial3D
				overrides[source] = material
			overrides[source].albedo_color = palette[source.resource_name]
			if mesh_instance.get_surface_override_material(surface) != overrides[source]:
				mesh_instance.set_surface_override_material(surface, overrides[source])


static func set_gear(root: Node, piece: StringName, enabled: bool) -> void:
	root.get_node(NodePath(piece)).visible = enabled
	if root.has_node("HelmetMuffs") and piece in [&"Helmet", &"Earplugs"]:
		var cups := root.get_node("Earplugs") as Node3D
		var clips := root.get_node("HelmetMuffs") as Node3D
		var worn := enabled if piece == &"Earplugs" else (cups.visible or clips.visible)
		var mounted: bool = root.get_node("Helmet").visible
		cups.visible = worn and not mounted
		clips.visible = worn and mounted
	if piece == &"Gloves":
		root.get_node("Hands").visible = not enabled
	elif piece == &"Boots":
		root.get_node("Shoes").visible = not enabled
