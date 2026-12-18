extends "res://systems/simulation/inspection_level.gd"

const LEVEL = preload("res://content/cases/work_at_height/work_at_height.tres")
const PLATE := preload("res://content/cases/work_at_height/textures/plate.png")
const REPLACEMENT := preload("res://content/cases/work_at_height/textures/replacement.png")


func _prepare_site() -> void:
	# Split the solid west fence into two panels around the second exit.
	var fence = $Site/Hoarding0
	for panel in [response.get_node("Panel0/Mesh"), response.get_node("Panel1/Mesh")]:
		panel.material_override = fence.get_node("Model").mesh.material
	for prop_name in ["Fence0", "Fence1", "Fence2", "Fence3", "Fence4", "Fence5", "Fire", "Drop"]:
		var prop := $Site.get_node_or_null(prop_name) as Node3D
		if prop != null:
			_shake_bases[prop_name] = prop.position


func _optimize_backdrop() -> void:
	if OS.has_feature("android"):
		# Mobile 30+ FPS optimization: disable shadow casting on heavy backdrop & net meshes,
		# tighten shadow distance, and prevent per-frame sky radiance cubemap rebaking.
		for branch in [$Neighborhood, response.get_node("Roadside"), $Site/Steel, $Site/MeshScreen0, $Site/MeshScreen1, $Site/MeshScreenWest, $Site/MeshScreenWest2, $Site/MeshScreenEast, $Site/MeshScreenBack, $Site/MeshScreenBlockwork, $Site/City0, $Site/City1, $Site/City2, $Site/City3]:
			if branch == null:
				continue
			for mesh in branch.find_children("*", "MeshInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if branch is MeshInstance3D:
				branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		$Sun.directional_shadow_max_distance = 16.0
		if $Sky.environment != null:
			$Sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			if $Sky.environment.sky != null:
				$Sky.environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
				$Sky.environment.sky.radiance_size = Sky.RADIANCE_SIZE_32


func _sync_plate(changed: bool) -> void:
	if $Site.has_node("Plate/Paper"):
		$Site/Plate/Paper.texture = REPLACEMENT if changed and run.variant == 0 else PLATE


func _place_hazards_for_case() -> void:
	var level_def := active_level()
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
			elif id == "edge_bay":
				$Site/DeckEnd1/Model.hide()


func _play_intro_cinematic() -> void:
	var shots: Array = [
		{
			"from_pos": Vector3(-5.8, 2.7, 17.6),
			"to_pos": Vector3(2.8, 2.4, 16.6),
			"look_from": Vector3(-2.7, 1.3, 13.5),
			"look_to": Vector3(-2.7, 1.3, 13.0),
			"duration": 3.0,
		},
		{
			"from_pos": Vector3(3.5, 3.6, 10.2),
			"to_pos": Vector3(-2.5, 2.8, 7.4),
			"look_from": Vector3(-8.0, 1.4, 3.2),
			"look_to": Vector3(-8.0, 1.3, 3.6),
			"duration": 3.2,
		},
		{
			"from_pos": Vector3(-2.8, 5.4, 6.2),
			"to_pos": Vector3(2.8, 8.2, 3.4),
			"look_from": Vector3(1.5, 5.2, -9.2),
			"look_to": Vector3(9.0, 9.2, -6.4),
			"duration": 3.4,
		},
	]
	cinematic_manager.play_sequence("intro", shots, _camera)


func _play_fire_cinematic() -> void:
	var fp: Vector3 = events_manager.FIRE_POS
	var shots: Array = [
		{
			"from_pos": fp + Vector3(3.8, 2.6, 4.4),
			"to_pos": fp + Vector3(2.2, 1.8, 3.0),
			"look_from": fp + Vector3(0.0, 0.9, 0.0),
			"look_to": fp + Vector3(0.0, 0.8, 0.0),
			"duration": 2.4,
		},
		{
			"from_pos": Vector3(-7.6, 2.4, 7.6),
			"to_pos": Vector3(-8.4, 1.9, 6.4),
			"look_from": $Site/Fire.global_position + Vector3(0.3, 1.0, 0.0),
			"look_to": $Site/Fire.global_position + Vector3(0.3, 0.9, 0.0),
			"duration": 2.0,
		},
	]
	cinematic_manager.play_sequence("fire", shots, _camera, "fire")


func _play_quake_cinematic() -> void:
	var shots: Array = [
		{
			"from_pos": Vector3(2.0, 2.6, 9.8),
			"to_pos": Vector3(0.5, 3.2, 7.8),
			"look_from": Vector3(0.0, 5.2, -10.5),
			"look_to": Vector3(0.0, 4.4, -10.5),
			"duration": 2.1,
			"shake": 0.09,
		},
		{
			"from_pos": Vector3(-1.5, 2.5, 4.8),
			"to_pos": Vector3(2.4, 2.0, 6.8),
			"look_from": Vector3(-1.8, 0.4, -3.2),
			"look_to": Vector3(3.2, 0.8, 5.5),
			"duration": 2.1,
			"shake": 0.07,
		},
	]
	cinematic_manager.play_sequence("earthquake", shots, _camera, "earthquake")
