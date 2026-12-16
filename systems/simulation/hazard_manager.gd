class_name HazardManager
extends Node
## Reusable pooled hazard manager for weather-driven slippery hazards and post-event hazards
## (burning flammable planks + earthquake fallen masonry debris), including HIRAC definitions.

const POOL_SLIPPERY := &"slippery_puddle"
const POOL_FIRE := &"event_fire"
const POOL_DEBRIS := &"quake_debris"

const SLIPPERY_SPOTS := [
	Vector3(-2.4, 0.02, 5.2),
	Vector3(3.6, 0.02, 2.8),
	Vector3(1.2, 3.22, -5.8),
]

const DEBRIS_SPOTS := [
	Vector3(-1.8, 0.0, -3.2),
	Vector3(4.5, 0.0, 4.4),
]

var pool: ObjectPool
var site_root: Node3D
var rain_active := false


func setup(object_pool: ObjectPool, parent_site: Node3D, slippery_scene: PackedScene, fire_scene: PackedScene, debris_scene: PackedScene) -> void:
	pool = object_pool
	site_root = parent_site
	if slippery_scene != null:
		pool.register_pool(POOL_SLIPPERY, slippery_scene, site_root, SLIPPERY_SPOTS.size())
	if fire_scene != null:
		pool.register_pool(POOL_FIRE, fire_scene, site_root, 1)
	if debris_scene != null:
		pool.register_pool(POOL_DEBRIS, debris_scene, site_root, DEBRIS_SPOTS.size())


func sync_weather(weather: String) -> void:
	var is_rain := weather == "rainy"
	if is_rain == rain_active and (not is_rain or pool.active_count(POOL_SLIPPERY) > 0):
		return
	rain_active = is_rain
	pool.release_all(POOL_SLIPPERY)
	if is_rain:
		for pos in SLIPPERY_SPOTS:
			pool.acquire(POOL_SLIPPERY, Transform3D(Basis.IDENTITY, pos))


func spawn_fire_at(pos: Vector3) -> Node3D:
	pool.release_all(POOL_FIRE)
	var fire_node := pool.acquire(POOL_FIRE, Transform3D(Basis.IDENTITY, pos))
	if fire_node != null and fire_node.has_method("reset_fire"):
		fire_node.reset_fire()
	return fire_node


func active_fire_node() -> Node3D:
	var list: Array = pool.active_nodes(POOL_FIRE)
	return list[0] as Node3D if not list.is_empty() else null


func extinguish_fire() -> void:
	var fire_node := active_fire_node()
	if fire_node != null and fire_node.has_method("apply_extinguish"):
		fire_node.apply_extinguish(99.0)


func clear_fire() -> void:
	pool.release_all(POOL_FIRE)


func spawn_quake_debris() -> Array:
	pool.release_all(POOL_DEBRIS)
	var spawned: Array = []
	for pos in DEBRIS_SPOTS:
		var item := pool.acquire(POOL_DEBRIS, Transform3D(Basis.IDENTITY, pos))
		if item != null:
			spawned.append(item)
	return spawned


func clear_quake_debris() -> void:
	pool.release_all(POOL_DEBRIS)


static func build_event_hazard_entry(kind: String) -> Dictionary:
	if kind == "quake_debris":
		return {
			"hazard_id": &"quake_debris",
			"tab_label": "Quake Debris",
			"work_activity": "Post-earthquake site check",
			"hazard": "Fallen concrete debris & exposed rebar",
			"existing_control": "None observed",
			"possible_harm": "Struck-by or trip injury",
			"photos": [],
			"hazard_options": [
				{"id": "choice_0", "label": "Fallen concrete debris & exposed rebar"},
				{"id": "choice_1", "label": "No conflict observed"},
				{"id": "choice_2", "label": "Routine material staging"},
			],
			"possible_harm_options": [
				{"id": "choice_0", "label": "Struck-by or trip injury"},
				{"id": "choice_1", "label": "Noise fatigue"},
				{"id": "choice_2", "label": "Mild dust"},
			],
			"existing_control_options": [
				{"id": "choice_0", "label": "None observed"},
				{"id": "choice_1", "label": "Full exclusion zone"},
				{"id": "choice_2", "label": "Structural sign-off"},
			],
			"exposed_group_options": [
				{"id": "choice_0", "label": "Ground crew"},
				{"id": "choice_1", "label": "Elevated crew"},
				{"id": "choice_2", "label": "Visitors"},
			],
			"control_options": [
				{
					"id": "choice_0",
					"label": "Barricade drop zone & inspect structure",
					"reasons": [
						{"id": "choice_0", "label": "Post-quake structural risk remains"},
						{"id": "choice_1", "label": "Work schedule is urgent"},
						{"id": "choice_2", "label": "Debris is harmless"},
					],
				},
				{
					"id": "choice_1",
					"label": "Continue work without clearing",
					"reasons": [
						{"id": "choice_0", "label": "Post-quake structural risk remains"},
						{"id": "choice_1", "label": "Work schedule is urgent"},
						{"id": "choice_2", "label": "Debris is harmless"},
					],
				},
			],
		}
	return {
		"hazard_id": &"event_fire",
		"tab_label": "Fire Damage",
		"work_activity": "Post-fire yard check",
		"hazard": "Ignited wood planks beside flammable solvent",
		"existing_control": "Portable fire extinguisher",
		"possible_harm": "Burns and smoke inhalation",
		"photos": [],
		"hazard_options": [
			{"id": "choice_0", "label": "Ignited wood planks beside flammable solvent"},
			{"id": "choice_1", "label": "No conflict observed"},
			{"id": "choice_2", "label": "Routine timber storage"},
		],
		"possible_harm_options": [
			{"id": "choice_0", "label": "Burns and smoke inhalation"},
			{"id": "choice_1", "label": "Minor bruise"},
			{"id": "choice_2", "label": "Sun glare"},
		],
		"existing_control_options": [
			{"id": "choice_0", "label": "Portable fire extinguisher"},
			{"id": "choice_1", "label": "Fireproof storage cabinet"},
			{"id": "choice_2", "label": "None observed"},
		],
		"exposed_group_options": [
			{"id": "choice_0", "label": "Ground crew"},
			{"id": "choice_1", "label": "Elevated crew"},
			{"id": "choice_2", "label": "Visitors"},
		],
		"control_options": [
			{
				"id": "choice_0",
				"label": "Remove flammables & secure fire watch",
				"reasons": [
					{"id": "choice_0", "label": "Re-ignition and structural char risk"},
					{"id": "choice_1", "label": "Work schedule is urgent"},
					{"id": "choice_2", "label": "Area is already clear"},
				],
			},
			{
				"id": "choice_1",
				"label": "Resume hot work immediately",
				"reasons": [
					{"id": "choice_0", "label": "Re-ignition and structural char risk"},
					{"id": "choice_1", "label": "Work schedule is urgent"},
					{"id": "choice_2", "label": "Area is already clear"},
				],
			},
		],
	}
