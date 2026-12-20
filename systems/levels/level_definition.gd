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
## Optional level scene with Marker3D children in Site/HazardSpawns. Each marker allows specific variant IDs.
@export_file("*.tscn") var spawn_scene := ""
## Additional inspection PPE by selected variant ID. Existing check-ins keep their original requirements.
@export var variant_ppe: Dictionary = {}
## Map from variant ID -> HazardVariant .tres resource.
@export var variants: Dictionary

@export_group("PPE & Equippables")
@export var required_ppe: Array[String]
@export var equippables: Array[EquippableItem] = []

@export_group("Office Documents & Conditions")
@export var documents: Array[SiteDocument] = []
@export var conditions: Array[SiteConditionConfig] = []

@export_group("Site setup")
## Number of optional patrols. Safety personnel and hazard actors remain present.
@export_range(0, 2) var patrol_count := 2
## Initial lighting and weather for new attempts.
@export var default_condition := "afternoon"
## Empty allows all authored condition buttons.
@export var enabled_conditions: Array[String] = []

@export_group("Reassessment")
## One per new attempt. Supported IDs are equipment, delivery, activity, earthquake, fire and rain.
@export var event_order: Array[String] = ["equipment", "delivery", "earthquake", "fire", "rain"]

@export_group("Control outcomes")
## Hazard ID to control/reason pairs. Unlisted combinations leave the hazard unchanged.
@export var outcomes: Dictionary = {}
## Alternative rules for replacement worksheets.
@export var replacement_outcomes: Dictionary = {}


func starting_weather() -> String:
	if enabled_conditions.is_empty() or default_condition in enabled_conditions:
		return default_condition
	return enabled_conditions.front()
