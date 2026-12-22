extends GdUnitTestSuite


func test_background_keeps_its_geometry_and_palette_in_two_surfaces() -> void:
	var backdrop = auto_free(load("res://content/cases/work_at_height/models/Barangay.glb").instantiate())
	var mesh: ArrayMesh = backdrop.get_node("Barangay").mesh
	assert_int(mesh.get_surface_count()).is_less_equal(2)
	var indices := 0
	var palette := {}
	for i in mesh.get_surface_count():
		indices += mesh.surface_get_array_index_len(i)
		var colors = mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]
		if colors != null:
			for color in colors:
				palette[color] = true
	assert_int(indices / 3).is_equal(29890)
	assert_int(palette.size()).is_greater(30)


func test_scaffold_instances_preserve_positions_and_walkable_bays() -> void:
	var site := Node3D.new()
	auto_free(site)
	add_child(site)
	site.position = Vector3(1, 2, -4)
	var source := preload("res://content/cases/work_at_height/scaffold_bay.tscn")
	var original := []
	for i in 4:
		var bay := source.instantiate()
		site.add_child(bay)
		bay.position.x = 2.0 * i
		for part in bay.find_children("*", "MeshInstance3D", true, false):
			original.append(part.global_transform)
	preload("res://content/shared/construction/static_batch.gd").group_site(site)
	var batches := site.find_children("*", "MultiMeshInstance3D", false, false)
	# One board mesh and a shared mesh for the two steel standards.
	assert_int(batches.size()).is_equal(2)
	assert_int(original.size()).is_equal(12)
	var count := 0
	for batch in batches:
		count += batch.multimesh.instance_count
	assert_int(count).is_equal(original.size())
	for i in 4:
		assert_bool(site.get_child(i).get_node("Floor").disabled).is_false()
	# The headless dummy renderer does not retain MultiMesh transform buffers.
	if DisplayServer.get_name() == "headless":
		return
	for batch in batches:
		for i in batch.multimesh.instance_count:
			var xf: Transform3D = batch.global_transform * batch.multimesh.get_instance_transform(i)
			var index := original.find_custom(func(previous: Transform3D): return previous.is_equal_approx(xf))
			assert_int(index).is_greater_equal(0)
			if index >= 0:
				original.remove_at(index)
	assert_array(original).is_empty()


func test_mobile_light_spill_follows_weather_without_accumulating() -> void:
	var game = auto_free(preload("res://content/cases/work_at_height/work_at_height.tscn").instantiate())
	add_child(game)
	game._project_floodlights()
	var ground: ShaderMaterial = game.get_node("Site/Ground/Mesh").material_override
	var env: Environment = game.get_node("Sky").environment
	for weather in ["rainy", "evening", "afternoon"]:
		game._set_weather(weather)
		assert_bool(ground.get_shader_parameter("projected_lights")).is_equal(weather != "afternoon")
		assert_bool(game.get_node("Atmosphere/Lights/Flood0").is_visible_in_tree()).is_false()
		assert_bool(game.get_node("Atmosphere/Lights/DeckLight").is_visible_in_tree()).is_equal(weather != "afternoon")
		var energy := env.ambient_light_energy
		game._set_weather(weather)
		assert_float(env.ambient_light_energy).is_equal(energy)
