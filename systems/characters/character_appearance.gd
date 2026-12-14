class_name CharacterAppearance
extends RefCounted
## Applies a CharacterProfile to a character node using per-instance surface overrides.
## Never mutates shared mesh or material resources globally.


static func apply_profile(root: Node, profile: Resource) -> void:
	if root == null or profile == null:
		return
	var palette := {
		"Skin": profile.skin_tone,
		"Shirt": profile.shirt_color,
		"Vest": profile.vest_color,
		"Helmet": profile.helmet_color,
		"Pants": profile.trouser_color,
		"Hair": profile.hair_color,
		"Boots": profile.boots_color,
	}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null or not palette.has(source.resource_name):
				continue
			var override := mesh_instance.get_surface_override_material(surface) as StandardMaterial3D
			if override == null:
				override = source.duplicate() as StandardMaterial3D
				mesh_instance.set_surface_override_material(surface, override)
			# Replace albedo texture tint cleanly when overriding color on untextured or white-multiplied surfaces.
			if source.resource_name in ["Skin", "Shirt", "Pants"]:
				override.albedo_texture = null
			override.albedo_color = palette[source.resource_name]
