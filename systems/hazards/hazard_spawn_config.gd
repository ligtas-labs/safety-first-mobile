class_name HazardSpawnConfig
extends Resource
## Reusable hazard type + candidate spawn location definition for a case level.
## Edit `hazard_count`, `required_hazards`, and `hazard_pool` in work_at_height.tres
## (or add HazardSpawnConfig entries / Marker3D nodes under Site/HazardSpawns).

@export var group_id: String = ""
@export var variant_ids: PackedStringArray = PackedStringArray()
@export var candidate_positions: Array[Vector3] = []
@export var required: bool = false
