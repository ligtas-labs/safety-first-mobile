extends "res://systems/levels/inspection_level.gd"

const StaticBatch = preload("res://content/shared/construction/static_batch.gd")
const LEVEL = preload("res://content/cases/work_at_height/work_at_height.tres")
const PLATE := preload("res://content/cases/work_at_height/textures/plate.png")
const REPLACEMENT := preload("res://content/cases/work_at_height/textures/replacement.png")


func _prepare_site() -> void:
	if DisplayServer.get_name() != "headless":
		$Site/Workshop.play()
	# Split the solid west fence into two panels around the second exit.
	var fence = $Site/Hoarding0
	for panel in [response.get_node("Panel0/Mesh"), response.get_node("Panel1/Mesh")]:
		panel.material_override = fence.get_node("Model").mesh.material
	for prop_name in ["Fence0", "Fence1", "Fence2", "Fence3", "Fence4", "Fence5", "Fire", "Drop"]:
		var prop := $Site.get_node_or_null(prop_name) as Node3D
		if prop != null:
			_shake_bases[prop_name] = prop.position


func _optimize_backdrop() -> void:
	if not OS.has_feature("android"):
		return
	StaticBatch.group_site($Site)
	_project_floodlights()
	# Background scenery, thin netting and the locker contents add redundant
	# shadow passes. Keep the building, scaffold, cabinet and crew silhouettes.
	for branch in [
		$Neighborhood, response.get_node("Roadside"), $Site/Locker/Display, $Site/Ground,
		$Site/Steel, $Site/MeshScreens, $Site/City0, $Site/City1, $Site/City2, $Site/City3,
	]:
		if branch is MeshInstance3D:
			branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for mesh in branch.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	$Sun.directional_shadow_max_distance = 16.0
	var environment: Environment = $Sky.environment
	if environment:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		if environment.sky:
			environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
			environment.sky.radiance_size = Sky.RADIANCE_SIZE_32


# The four fixed spotlights overlap most of the yard. On mobile, project their
# spill onto both paving meshes once per weather change via the shared material.
func _project_floodlights() -> void:
	var lights := $Atmosphere/Lights
	var ground := $Site/Ground/Mesh.material_override as ShaderMaterial
	var near_lamp: Vector3 = lights.get_node("Flood0").global_position
	var far_lamp: Vector3 = lights.get_node("Flood3").global_position
	ground.set_shader_parameter("lamp_banks", Vector4(near_lamp.x, near_lamp.z, far_lamp.x, far_lamp.z))
	for light in lights.get_children():
		if light is SpotLight3D:
			light.hide()
	# Keep the luminous fixture visible from the yard and light the deck up close.
	var deck := lights.get_node("DeckLight") as OmniLight3D
	deck.distance_fade_enabled = true
	deck.distance_fade_begin = 8.0
	deck.distance_fade_length = 4.0
	conditions_manager.condition_changed.connect(_sync_mobile_lighting)
	var current := conditions_manager.current_id
	_sync_mobile_lighting(current, conditions_manager.get_preset(current))


func _sync_mobile_lighting(_id: String, preset: SiteConditionConfig) -> void:
	var ground := $Site/Ground/Mesh.material_override as ShaderMaterial
	ground.set_shader_parameter("projected_lights", preset.enable_floodlights)
	var spill := 0.17 if preset.enable_floodlights else 0.0
	$Sky.environment.ambient_light_energy = preset.ambient_energy + spill


func _sync_plate(changed: bool) -> void:
	if $Site.has_node("Plate/Paper"):
		$Site/Plate/Paper.texture = REPLACEMENT if changed and run.variant == 0 else PLATE


func _place_hazards_for_case() -> void:
	var level_def := active_level()
	if run.get("field_version") == "wah_site_1":
		if not run.selection.has("platform"):
			$Site/BayGuard5/Midrail.show()
			$Site/BayGuard5.remove_meta("hazard_id")
		if not run.selection.has("equipment"):
			$Site/Plate.remove_meta("hazard_id")
		if not run.selection.has("activity"):
			$Site/Crew.remove_meta("hazard_id")
			$Site/Crew.hide()
			$Site/Crew.set_meta("removed_by_control", true)
			$Site/Crew.process_mode = Node.PROCESS_MODE_DISABLED
			for shape in $Site/Crew.find_children("*", "CollisionShape3D", true, false):
				shape.disabled = true
	# Only migrate pre-marker saves. Authored picks stay stable across retries.
	for group in level_def.hazard_pool:
		if not run.has("spawn_revision") and run.selection.has(group.id) and group.id in ["edge_bay", "deck_gap", "bay_tag", "loose_ladder", "drop_zone", "lanyard"]:
			run.selection[group.id].position = group.position
	# Old saves and corrective retries may still point at the retired carrier.
	if run.selection.has("lanyard"):
		run.selection.lanyard.position = $Site/HazardSpawns/LanyardSpot.position
	if run.has("position"):
		run.position = _resume_position(run.position)
	run.switchback_layout = true
	run.scaffold_layout = true
	run.straight_yard_layout = true
	for id in run.selection:
		var pick: Dictionary = run.selection[id]
		if not level_def.variants.has(pick.id): continue
		var item = level_def.variants[pick.id].scene.instantiate()
		item.name = id
		item.position = pick.position
		$Site.add_child(item)
		if item.has_meta("elevated"):
			var observer = item.get_node("Observer")
			observer.apply_uniform(str(run.id).hash())
			if id == "lanyard":
				observer.model.get_node("Harness").show()

func _resume_position(saved: Vector3) -> Vector3:
	# The retired yard switchback crossed the new straight flight and its side rails.
	if run.has("switchback_layout") and not run.has("straight_yard_layout"):
		var old_stairs := AABB(Vector3(2.7, 0, -4.05), Vector3(6.9, 5.4, 4.2))
		if old_stairs.has_point(saved):
			return Vector3(8, 4.22, -4.65) if saved.y > 2.6 else Vector3(8, 1.02, 4.65)
	if not run.has("scaffold_layout"):
		var carrier := AABB(Vector3(-2.6, 4.1, -10.1), Vector3(5.2, 2.0, 1.45))
		if carrier.has_point(saved):
			return $Site/Ladder/Bottom.global_position
	if not run.has("switchback_layout"):
		var above_old_decks := saved.z > -8.1 and saved.z < -4.1 and saved.y > 4.8
		var beyond_walkway := saved.z > -5.3 and saved.z < -4.1 and saved.y > 3.2 and saved.x < 2.7
		if saved.x > -6.0 and (above_old_decks or beyond_walkway):
			return $Site/Ladder/Bottom.global_position
		saved = _restore_stair_position(saved)
	return _clear_entrance_pier(saved)


# Straight flights and the old projecting balconies no longer have matching
# floor surfaces. Resume on the nearest storey without moving new stair saves.
static func _restore_stair_position(saved: Vector3) -> Vector3:
	var floor_index := clampi(roundi((saved.y - 1.0) / 3.2), 0, 4)
	var west_bay := saved.x >= -12.0 and saved.x < -7.75 and saved.z >= -17.8 and saved.z <= -8.0
	var balcony := saved.x >= -12.0 and saved.x < -6.0 and saved.z > -8.0 and saved.z < -5.3 and saved.y > 4.6
	if west_bay or balcony:
		return Vector3(-10.82, floor_index * 3.2 + 1.02, -11.1)
	return saved

# The entrance pier occupies part of the old landing. Include capsule clearance.
static func _clear_entrance_pier(saved: Vector3) -> Vector3:
	var blocked := AABB(Vector3(-8.7, 0, -10.35), Vector3(1.05, 12.8, 2.7))
	if not blocked.has_point(saved):
		return saved
	var floor_index := clampi(roundi((saved.y - 1.0) / 3.2), 0, 3)
	return Vector3(-9.18, floor_index * 3.2 + 1.02, -11.1)
