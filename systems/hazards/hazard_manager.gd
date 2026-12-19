class_name HazardManager
extends Node
## Reusable pooled hazard manager for:
## 1) Rainy weather hazards: slippery wet floors (`slippery_floor`) + sparking wet wiring (`wet_wiring`)
## 2) Special event hazards: burning flammable planks (`event_fire`) + earthquake masonry debris (`quake_debris`)
## Edit SLIPPERY_SPOTS, WET_WIRING_SPOTS, and DEBRIS_SPOTS below to relocate pooled hazards.

const POOL_SLIPPERY := &"slippery_puddle"
const POOL_WET_WIRING := &"wet_wiring"
const POOL_FIRE := &"event_fire"
const POOL_DEBRIS := &"quake_debris"

const SLIPPERY_SPOTS := [
	Vector3(-2.4, 0.02, 5.2),
	Vector3(3.6, 0.02, 2.8),
	Vector3(1.2, 3.22, -5.8),
]

const WET_WIRING_SPOTS := [
	Vector3(9.2, 0.02, 5.4),
	Vector3(-4.4, 0.02, 1.4),
]

const DEBRIS_SPOTS := [
	Vector3(-1.8, 0.0, -3.2),
	Vector3(4.5, 0.0, 4.4),
]

var pool: ObjectPool
var site_root: Node3D
var rain_active := false


func setup(
	object_pool: ObjectPool,
	parent_site: Node3D,
	slippery_scene: PackedScene,
	fire_scene: PackedScene,
	debris_scene: PackedScene,
	wet_wiring_scene: PackedScene = null
) -> void:
	pool = object_pool
	site_root = parent_site
	if slippery_scene != null:
		pool.register_pool(POOL_SLIPPERY, slippery_scene, site_root, SLIPPERY_SPOTS.size())
	if wet_wiring_scene != null:
		pool.register_pool(POOL_WET_WIRING, wet_wiring_scene, site_root, WET_WIRING_SPOTS.size())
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
	pool.release_all(POOL_WET_WIRING)
	if is_rain:
		for pos in SLIPPERY_SPOTS:
			pool.acquire(POOL_SLIPPERY, Transform3D(Basis.IDENTITY, pos))
		for pos in WET_WIRING_SPOTS:
			pool.acquire(POOL_WET_WIRING, Transform3D(Basis.IDENTITY, pos))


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
	if kind == "slippery_floor":
		return {
			"hazard_id": &"slippery_floor",
			"tab_label": "Slippery Floor",
			"work_activity": "Rainy-weather yard & deck inspection",
			"hazard": "Standing rainwater on walkways and deck slab",
			"existing_control": "Small warning cone only",
			"possible_harm": "Slip, fall, or sprain injury",
			"photos": [],
			"hazard_options": [
				{"id": "choice_0", "label": "Standing rainwater on walkways and deck slab"},
				{"id": "choice_1", "label": "No conflict observed"},
				{"id": "choice_2", "label": "Dry concrete paving"},
			],
			"possible_harm_options": [
				{"id": "choice_0", "label": "Slip, fall, or sprain injury"},
				{"id": "choice_1", "label": "Sun glare"},
				{"id": "choice_2", "label": "Noise fatigue"},
			],
			"existing_control_options": [
				{"id": "choice_0", "label": "Small warning cone only"},
				{"id": "choice_1", "label": "Full anti-slip matting & drainage"},
				{"id": "choice_2", "label": "Covered enclosed walkway"},
			],
			"exposed_group_options": [
				{"id": "choice_0", "label": "Ground crew"},
				{"id": "choice_1", "label": "Elevated crew"},
				{"id": "choice_2", "label": "Visitors"},
			],
			"control_options": [
				{
					"id": "choice_0",
					"label": "Drain puddles, add anti-slip mats & restrict slick zones",
					"reasons": [
						{"id": "choice_0", "label": "Wet surfaces increase slip & fall risk"},
						{"id": "choice_1", "label": "Work schedule is urgent"},
						{"id": "choice_2", "label": "Rain stops quickly"},
					],
				},
				{
					"id": "choice_1",
					"label": "Continue work without drainage",
					"reasons": [
						{"id": "choice_0", "label": "Wet surfaces increase slip & fall risk"},
						{"id": "choice_1", "label": "Work schedule is urgent"},
						{"id": "choice_2", "label": "Rain stops quickly"},
					],
				},
			],
		}
	if kind == "wet_wiring":
		return {
			"hazard_id": &"wet_wiring",
			"tab_label": "Wet Wiring",
			"work_activity": "Rainy-weather electrical check",
			"hazard": "Exposed wet electrical outlet & sparking power cables",
			"existing_control": "None observed",
			"possible_harm": "Electric shock, electrocution, or arc burns",
			"photos": [],
			"hazard_options": [
				{"id": "choice_0", "label": "Exposed wet electrical outlet & sparking power cables"},
				{"id": "choice_1", "label": "No conflict observed"},
				{"id": "choice_2", "label": "Weatherproof elevated cable tray"},
			],
			"possible_harm_options": [
				{"id": "choice_0", "label": "Electric shock, electrocution, or arc burns"},
				{"id": "choice_1", "label": "Mild dust"},
				{"id": "choice_2", "label": "Noise fatigue"},
			],
			"existing_control_options": [
				{"id": "choice_0", "label": "None observed"},
				{"id": "choice_1", "label": "GFCI breaker & waterproof enclosure"},
				{"id": "choice_2", "label": "Locked-out de-energized circuit"},
			],
			"exposed_group_options": [
				{"id": "choice_0", "label": "Ground crew"},
				{"id": "choice_1", "label": "Electricians"},
				{"id": "choice_2", "label": "Visitors"},
			],
			"control_options": [
				{
					"id": "choice_0",
					"label": "Isolate power (LOTO), elevate cables & install GFCI cover",
					"reasons": [
						{"id": "choice_0", "label": "Water conducts electricity and sparks cause shock/fire"},
						{"id": "choice_1", "label": "Work schedule is urgent"},
						{"id": "choice_2", "label": "Cable looks insulated"},
					],
				},
				{
					"id": "choice_1",
					"label": "Keep using wet outlet",
					"reasons": [
						{"id": "choice_0", "label": "Water conducts electricity and sparks cause shock/fire"},
						{"id": "choice_1", "label": "Work schedule is urgent"},
						{"id": "choice_2", "label": "Cable looks insulated"},
					],
				},
			],
		}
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
				"label": "Isolate flammables, inspect char & maintain fire watch",
				"reasons": [
					{"id": "choice_0", "label": "Smoldering material can re-ignite"},
					{"id": "choice_1", "label": "Work schedule is urgent"},
					{"id": "choice_2", "label": "Flames are small"},
				],
			},
			{
				"id": "choice_1",
				"label": "Resume hot work immediately",
				"reasons": [
					{"id": "choice_0", "label": "Smoldering material can re-ignite"},
					{"id": "choice_1", "label": "Work schedule is urgent"},
					{"id": "choice_2", "label": "Flames are small"},
				],
			},
		],
	}
