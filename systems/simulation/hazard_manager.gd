class_name HazardManager
extends Node
## Reusable pooled hazard manager for weather-driven slippery hazards and post-event hazards.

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
	return pool.acquire(POOL_FIRE, Transform3D(Basis.IDENTITY, pos))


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
