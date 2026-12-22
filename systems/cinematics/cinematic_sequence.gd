class_name CinematicSequence
extends Resource
## Named Inspector-editable list of CinematicShot resources for a level.

@export var tag := "intro"
@export_enum("none", "fire", "earthquake") var alarm_mode := "none"
@export var shots: Array[CinematicShot] = []


func build_shots(origin := Vector3.ZERO, root: Node = null) -> Array:
	var result: Array = []
	for shot in shots:
		if shot != null:
			result.append(shot.to_dictionary(origin, root))
	return result
