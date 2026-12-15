extends Node3D
## 3D floor ring around the player with a directional arrow pointing toward the active
## non-hazard task (PPE station, unread records, or drill assembly point).
## Hidden automatically when only hazards remain.

@onready var arrow_pivot: Node3D = $ArrowPivot
@onready var arrow_head: MeshInstance3D = $ArrowPivot/ArrowHead

var _has_target := false
var _target_world := Vector3.ZERO
var _pulse := 0.0


func set_target(world_pos: Vector3) -> void:
	_has_target = true
	_target_world = world_pos
	visible = true


func clear_target() -> void:
	_has_target = false
	visible = false


func _process(delta: float) -> void:
	if not visible or not _has_target:
		return
	var origin := global_position
	var flat_dir := Vector3(_target_world.x - origin.x, 0.0, _target_world.z - origin.z)
	if flat_dir.length_squared() < 0.35:
		arrow_pivot.visible = false
		return
	arrow_pivot.visible = true
	var angle := atan2(-flat_dir.x, -flat_dir.z)
	arrow_pivot.global_rotation = Vector3(0.0, angle, 0.0)
	_pulse += delta * 4.2
	arrow_head.position.z = -0.84 - sin(_pulse) * 0.06
