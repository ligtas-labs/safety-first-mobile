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
		$Site/Steel, $Site/MeshScreen0, $Site/MeshScreen1, $Site/MeshScreenWest,
		$Site/MeshScreenWest2, $Site/MeshScreenEast, $Site/MeshScreenBack,
		$Site/MeshScreenBlockwork, $Site/City0, $Site/City1, $Site/City2, $Site/City3,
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
	# Only migrate pre-marker saves. Authored picks stay stable across retries.
	for group in level_def.hazard_pool:
		if not run.has("spawn_revision") and run.selection.has(group.id) and group.id in ["edge_bay", "deck_gap", "bay_tag", "loose_ladder", "drop_zone", "lanyard"]:
			run.selection[group.id].position = group.position
	var saved: Vector3 = run.get("position", Vector3.ZERO)
	# Old saves can be wedged between the right stringer and the return.
	var floor_index := clampi(roundi((saved.y - 1.0) / 3.2), 0, 4)
	var in_stringer_gap := (-8.86 < saved.x and saved.x < -7.75) or (-12.0 < saved.x and saved.x < -11.15)
	if in_stringer_gap and saved.z > -15.95 and saved.z < -8.0:
		run.position = Vector3(-7.1, floor_index * 3.2 + 1.02, -14.0 if floor_index == 4 else -9.2)
	elif saved.x >= -11.55 and saved.x <= -6.6 and saved.z >= -8.2 and saved.z <= -6.62 and floor_index >= 2:
		# The new upper return decks support saved positions here.
		pass
	elif saved.z >= -8.2 and saved.z <= -3.9 and absf(saved.x) <= 12.5 and saved.y > 3.9:
		var on_bay := saved.y < 4.6 and saved.z <= -5.3 and absf(saved.x) < 10.8
		var on_stairs := saved.y < 4.6 and absf(saved.x - 8.0) < 1.2
		if not on_bay and not on_stairs:
			run.position = $Site/Ladder/Bottom.global_position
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
