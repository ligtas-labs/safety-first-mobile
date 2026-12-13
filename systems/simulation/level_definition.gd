extends Resource

@export var level_id: String
@export var revision: String
@export var hazards: Dictionary
@export var changes: Array[Dictionary]

@export var hazard_count := 6
@export var required_hazards: Array[String]
@export var hazard_pool: Array[Dictionary]
@export var required_ppe: Array[String]
@export var variants: Dictionary
