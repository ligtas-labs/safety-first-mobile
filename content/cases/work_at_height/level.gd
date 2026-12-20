extends "res://systems/levels/inspection_level.gd"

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
	# Only migrate pre-marker saves. Authored picks stay stable across retries.
	for group in level_def.hazard_pool:
		if not run.has("spawn_revision") and run.selection.has(group.id) and group.id in ["edge_bay", "deck_gap", "bay_tag", "loose_ladder", "drop_zone", "lanyard"]:
			run.selection[group.id].position = group.position
	var saved: Vector3 = run.get("position", Vector3.ZERO)
	if saved.z >= -8.2 and saved.z <= -3.9 and absf(saved.x) <= 12.5 and saved.y > 3.9:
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
