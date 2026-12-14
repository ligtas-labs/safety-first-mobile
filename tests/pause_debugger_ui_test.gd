extends SceneTree

const MapScene := preload("res://content/cases/work_at_height/work_at_height.tscn")
const SiteMenuScene := preload("res://ui/gameplay/site_menu.tscn")
const DebuggerScene := preload("res://ui/debug/dev_debugger.tscn")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _run() -> void:
	var game = MapScene.instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.selection = game.Generator.select_hazards(game.LEVEL, 1, 23)
	root.add_child(game)
	await process_frame

	# Dismiss intro brief
	game._action(0)

	# 1. Development mode shows folder tabs including Conditions, View PPE (after entry), and FPS/Debugger bar.
	game.set_development_mode(true)
	check(game.dev_debugger.visible, "DevDebugger visible in development mode")
	check(game.dev_debugger.fps_label.text.ends_with("FPS"), "FPS readout displays FPS text")
	check(not game.dev_debugger.popup_open, "Debugger popup closed initially")

	# Open debugger popup and test dev actions.
	game.dev_debugger.debug_button.emit_signal("pressed")
	check(game.dev_debugger.popup_open and game.dev_debugger.popup_backdrop.visible, "Debugger popup opens on click")
	check(game.dev_debugger.stats_label.text.contains("FPS:"), "Debugger stats contain FPS")
	check(not game._player._input_enabled, "Player input paused while debugger popup is open")

	# Equip required PPE from debugger action.
	game.dev_debugger.action_requested.emit(&"equip_required")
	check(game.run.entered, "Debugger EquipRequired unlocks site entry")
	game.dev_debugger.action_requested.emit(&"toggle_freeze")
	check(game.crew_held, "Debugger ToggleFreeze pauses crew")
	game.dev_debugger.action_requested.emit(&"toggle_freeze")
	check(not game.crew_held, "Debugger ToggleFreeze resumes crew")

	# Close debugger popup restores input.
	game.dev_debugger.close_header_button.emit_signal("pressed")
	check(not game.dev_debugger.popup_open, "Debugger popup closes")
	check(game._player._input_enabled, "Player input restored when debugger closes")

	# 2. Folder-tabbed Pause / Settings menu switching.
	game.pause_game()
	check(game.folder_tabs.get_node("PauseTab").button_pressed, "PauseTab active when paused")
	check(game.folder_tabs.get_node("ConditionsTab").visible, "ConditionsTab visible in dev mode")
	check(game.menu.get_node("Main/Links/Conditions").visible, "Site conditions button visible in dev mode")
	check(game.menu.get_node("Main/Links/Gear").visible, "View PPE button visible in dev mode after entry")

	var controls_panel = game.settings_panel.get_node("Controls")
	game.folder_tabs.get_node("ControlsTab").emit_signal("pressed")
	check(game.mode == "settings" and game.settings_panel.visible, "ControlsTab opens settings")
	check(controls_panel.controls_section.visible and not controls_panel.appearance_section.visible, "ControlsTab shows only Controls section")

	game.folder_tabs.get_node("AppearanceTab").emit_signal("pressed")
	check(game.mode == "settings" and game.settings_panel.visible, "AppearanceTab stays in settings")
	check(controls_panel.appearance_section.visible and not controls_panel.controls_section.visible, "AppearanceTab shows only Appearance section")

	game.folder_tabs.get_node("ConditionsTab").emit_signal("pressed")
	check(game.mode == "conditions" and game.conditions.visible, "ConditionsTab opens Site conditions in dev mode")

	game.folder_tabs.get_node("PauseTab").emit_signal("pressed")
	check(game.mode == "pause" and game.menu.get_node("Main").visible, "PauseTab returns to Pause overview")

	# 3. Release / non-development gating hides Site conditions, View PPE, and DevDebugger.
	game.set_development_mode(false)
	game._show_pause()
	check(not game.folder_tabs.get_node("ConditionsTab").visible, "ConditionsTab hidden outside development")
	check(not game.menu.get_node("Main/Links/Conditions").visible, "Site conditions hidden outside development")
	check(not game.menu.get_node("Main/Links/Gear").visible, "View PPE hidden outside development")
	check(not game.dev_debugger.visible, "DevDebugger hidden outside development")
	game._show_conditions()
	check(game.mode == "pause", "_show_conditions blocked outside development")
	game._action(2)
	check(game.mode == "pause", "View PPE action blocked outside development")

	game.free()

	# 4. Layout fit checks at landscape mobile sizes (844x390 and 640x360).
	for vp_size in [Vector2i(844, 390), Vector2i(640, 360)]:
		var vp := SubViewport.new()
		vp.size = vp_size
		root.add_child(vp)
		var menu_ui: Control = SiteMenuScene.instantiate()
		vp.add_child(menu_ui)
		var dbg_ui: Control = DebuggerScene.instantiate()
		vp.add_child(dbg_ui)
		dbg_ui.set_popup_open(true)
		await process_frame
		await process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(vp_size))
		var shell: Control = menu_ui.get_node("Center/Shell")
		var bar: Control = dbg_ui.get_node("Bar")
		var popup: Control = dbg_ui.get_node("PopupBackdrop/PopupCard")
		check(screen.encloses(shell.get_global_rect()), "Pause folder menu fits %s: %s" % [vp_size, shell.get_global_rect()])
		check(screen.encloses(bar.get_global_rect()), "Bottom FPS bar fits %s: %s" % [vp_size, bar.get_global_rect()])
		check(screen.encloses(popup.get_global_rect()), "Debugger popup fits %s: %s" % [vp_size, popup.get_global_rect()])
		vp.free()

	print("Pause & debugger UI failed: ", failed)
	quit(int(failed))
