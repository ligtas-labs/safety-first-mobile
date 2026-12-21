extends Node3D
## Follow the next non-hazard objective, using the marked exit and access points.

var trail: MultiMesh
var upper_exit: Path3D
var main_gate: Node3D
var west_gate: Node3D


func _ready() -> void:
	# Godot duplicates an empty MultiMesh buffer on scene instantiation in headless mode.
	trail = MultiMesh.new()
	trail.transform_format = MultiMesh.TRANSFORM_3D
	trail.mesh = $Trail.multimesh.mesh
	trail.instance_count = 16
	trail.visible_instance_count = 0
	$Trail.multimesh = trail


func set_target(destination: Vector3) -> void:
	visible = true
	var origin := global_position
	var points := PackedVector3Array([origin])
	if origin.y > 0.8 and upper_exit:
		var curve := upper_exit.curve
		var nearest := curve.get_closest_offset(upper_exit.to_local(origin))
		for i in curve.point_count:
			if curve.get_closest_offset(curve.get_point_position(i)) > nearest + 0.3:
				var point := upper_exit.to_global(curve.get_point_position(i))
				if point.z > 10:
					break
				points.append(point + Vector3.UP * 0.12)
	var last := points[points.size() - 1]
	if main_gate and west_gate:
		var fence_z := west_gate.global_position.z
		if last.z > fence_z and destination.z < fence_z:
			points.append(Vector3(main_gate.global_position.x, 0.12, fence_z + 0.6))
			points.append(Vector3(main_gate.global_position.x, 0.12, fence_z - 1.5))
		elif last.z < fence_z and destination.z > fence_z:
			var exit_gate := main_gate if destination.x > 0.0 else west_gate
			points.append(Vector3(exit_gate.global_position.x, 0.12, fence_z - 1))
			points.append(Vector3(exit_gate.global_position.x, 0.12, fence_z + 0.65))
			if exit_gate == main_gate:
				points.append(Vector3(0, 0.12, destination.z + 0.95))
	points.append(Vector3(destination.x, 0.12, destination.z))
	_draw_trail(points)


func _draw_trail(points: PackedVector3Array) -> void:
	var count := 0
	var travel := 1.0
	for i in range(1, points.size()):
		var segment := points[i] - points[i - 1]
		var direction := segment.normalized()
		if segment.length() < 0.1:
			continue
		var angle := atan2(-direction.x, -direction.z)
		if i == 1:
			$ArrowPivot.global_rotation = Vector3(0, angle, 0)
		var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -PI / 2)
		while travel < segment.length() and count < trail.instance_count:
			var point := points[i - 1] + direction * travel
			trail.set_instance_transform(count, global_transform.affine_inverse() * Transform3D(basis, point))
			count += 1
			travel += 1.28
		travel -= segment.length()
	trail.visible_instance_count = count
	$ArrowPivot.visible = count == 0


func clear_target() -> void:
	visible = false
	trail.visible_instance_count = 0
