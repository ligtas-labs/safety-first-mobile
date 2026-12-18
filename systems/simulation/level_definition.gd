class_name LevelDefinition
extends Resource
## Reusable top-level case configuration resource (e.g. content/cases/work_at_height/work_at_height.tres).
## Edit `hazard_count`, `required_hazards`, `hazard_pool`, `required_ppe`, `documents`,
## `equippables`, and `conditions` directly in the Godot Inspector or .tres file.

@export var level_id: String
@export var revision: String
@export var hazards: Dictionary
@export var changes: Array[Dictionary]

@export_group("Hazards")
## Number of active hazards selected per attempt (excluding dynamic event / rainy hazards).
@export var hazard_count := 6
## Hazard group IDs guaranteed to spawn on every attempt.
@export var required_hazards: Array[String]
## Candidate hazard groups: each entry has {id, variants, position} or optional {positions: [Vector3, ...]}.
@export var hazard_pool: Array[Dictionary]
## Map from variant ID -> HazardVariant .tres resource.
@export var variants: Dictionary

@export_group("PPE & Equippables")
@export var required_ppe: Array[String]
@export var equippables: Array[EquippableItem] = []

@export_group("Office Documents & Conditions")
@export var documents: Array[SiteDocument] = []
@export var conditions: Array[SiteConditionConfig] = []
