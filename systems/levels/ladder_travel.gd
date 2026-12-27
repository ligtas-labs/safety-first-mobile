extends RefCounted


static func start(player: Node3D, lad: Node3D, up: bool) -> Tween:
	var bottom: Vector3 = lad.get_node("Bottom").global_position
	var top: Vector3 = lad.get_node("Top").global_position
	var lip: Vector3 = lad.get_node("Lip").global_position
	var climbing := player.create_tween()
	climbing.tween_property(player,"global_position",bottom if up else lip,0.35)
	climbing.tween_property(player,"global_position",lip if up else bottom,1.45)
	if up: climbing.tween_property(player,"global_position",top,0.38)
	return climbing
