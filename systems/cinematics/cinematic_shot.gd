class_name CinematicShot
extends Resource
## One Inspector-editable camera move inside a CinematicSequence.

@export var from_pos := Vector3(0.0, 6.0, 16.0)
@export var to_pos := Vector3(0.0, 6.0, 16.0)
@export var look_from := Vector3.ZERO
@export var look_to := Vector3.ZERO
@export_range(0.15, 20.0, 0.05) var duration := 2.0
@export_range(0.0, 0.5, 0.01) var shake := 0.0
## When enabled, from_pos/to_pos/look_from/look_to offset from the dynamic event origin (e.g. fire position).
@export var relative_to_origin := false
## Optional level-relative NodePath whose global_position offsets look_from and look_to (e.g. Site/Fire).
@export var look_target_path := NodePath("")


func to_dictionary(origin := Vector3.ZERO, root: Node = null) -> Dictionary:
	var base := origin if relative_to_origin else Vector3.ZERO
	var look_base := base
	if not look_target_path.is_empty() and root != null:
		var target := root.get_node_or_null(look_target_path) as Node3D
		if target != null:
			look_base = target.global_position
	return {
		"from_pos": base + from_pos,
		"to_pos": base + to_pos,
		"look_from": look_base + look_from,
		"look_to": look_base + look_to,
		"duration": duration,
		"shake": shake,
	}
