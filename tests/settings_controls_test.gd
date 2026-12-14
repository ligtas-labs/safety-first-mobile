extends SceneTree

const SettingsRepository := preload("res://systems/settings/settings_repository.gd")
const SettingsManagerScript := preload("res://systems/settings/settings_manager.gd")
const ControlsSettingsScene := preload("res://ui/settings/controls_settings.tscn")
const MapScene := preload("res://content/cases/work_at_height/work_at_height.tscn")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _run() -> void:
	var test_path := "user://test_player_settings_%d.cfg" % Time.get_ticks_usec()
	var manager := root.get_node_or_null("SettingsManager")
	if manager == null:
		manager = SettingsManagerScript.new()
		manager.name = "SettingsManager"
		root.add_child(manager)
	manager.reload(test_path)

	# 1. Defaults, clamping and local persistence.
	check(is_equal_approx(manager.look_sensitivity, 0.003), "default sensitivity")
	check(manager.look_sensitivity_percent() == 100, "default percent")
	manager.set_look_sensitivity_percent(180.0)
	manager.set_invert_y(true)
	manager.set_skin_tone(3)

	var reloaded := SettingsManagerScript.new()
	reloaded.reload(test_path)
	check(reloaded.look_sensitivity_percent() == 180, "persisted sensitivity")
	check(reloaded.invert_y == true, "persisted invert_y")
	check(reloaded.skin_tone == 3, "persisted skin_tone")
	reloaded.set_look_sensitivity(99.0)
	check(is_equal_approx(reloaded.look_sensitivity, SettingsManagerScript.MAX_LOOK_SENSITIVITY), "clamped max sensitivity")
	reloaded.set_look_sensitivity(0.0)
	check(is_equal_approx(reloaded.look_sensitivity, SettingsManagerScript.MIN_LOOK_SENSITIVITY), "clamped min sensitivity")
	reloaded.free()

	# 2. UI panel syncs with manager.
	var panel := ControlsSettingsScene.instantiate()
	root.add_child(panel)
	await process_frame
	check(roundi(panel.sensitivity_slider.value) == 180, "slider reflects saved sensitivity")
	check(panel.invert_toggle.button_pressed, "toggle reflects saved invert_y")
	panel.sensitivity_slider.value = 150.0
	check(manager.look_sensitivity_percent() == 150, "slider updates manager immediately")
	panel.reset_button.emit_signal("pressed")
	check(manager.look_sensitivity_percent() == 100 and not manager.invert_y, "reset restores defaults")
	panel.queue_free()

	# 3. Live application in Case 1 without resetting inspection state.
	var game = MapScene.instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.selection = game.Generator.select_hazards(game.LEVEL, 1, 23)
	root.add_child(game)
	await process_frame
	game._action(0)
	var start_id: String = game.run.id
	var start_pos: Vector3 = game._player.position
	game.pause_game()
	game._show_settings()
	check(game.mode == "settings" and game.settings_panel.visible, "pause settings panel visible")
	manager.set_look_sensitivity_percent(200.0)
	manager.set_invert_y(true)
	check(is_equal_approx(game._player.look_sensitivity, 0.006), "player receives live sensitivity")
	check(game._player.invert_y == true, "player receives live invert_y")
	game._show_pause()
	game._action(0)
	check(game.run.id == start_id and game._player.position == start_pos, "settings change does not reset attempt")

	# 4. Verify look rotation responds to updated sensitivity and invert_y.
	var yaw_before: float = game._player.rotation.y
	var pitch_before: float = game._camera.rotation.x
	game._player._look_around(Vector2(10.0, 10.0))
	check(is_equal_approx(game._player.rotation.y, yaw_before - 10.0 * 0.006), "yaw uses updated sensitivity")
	check(is_equal_approx(game._camera.rotation.x, pitch_before + 10.0 * 0.006), "pitch respects invert_y")

	# 5. Verify gloves toggle does not override arm material.
	game.run.ppe = ["Gloves"]
	game._apply_world()
	var arms := game._player.get_node("Camera3D/Hands").find_child("ArmsMesh", true, false) as MeshInstance3D
	check(arms != null and arms.material_override == null, "gloves do not override entire arm material")
	var gloves := game._player.get_node("Camera3D/Hands").find_child("GlovesMesh", true, false) as MeshInstance3D
	check(gloves != null and gloves.visible, "gloves mesh shown when equipped")
	game.run.ppe = []
	game._apply_world()
	check(gloves != null and not gloves.visible, "gloves mesh hidden when unequipped")

	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	print("Settings controls failed: ", failed)
	quit(int(failed))
