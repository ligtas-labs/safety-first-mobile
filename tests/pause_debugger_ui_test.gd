extends SceneTree

const MapScene := preload("res://content/cases/work_at_height/work_at_height.tscn")
const SiteMenuScene := preload("res://ui/gameplay/site_menu.tscn")
const DebuggerScene := preload("res://ui/debug/dev_debugger.tscn")
const RestartConfirmScene := preload("res://ui/modules/restart_confirm.tscn")
const LevelLoaderScene := preload("res://ui/shared/level_loader.tscn")
const TpassScene := preload("res://ui/gameplay/tpass_minigame.tscn")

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

	# 1. Left-side collapsible task guide dropdown & 3D floor task guide arrow.
	check(game.guide_panel.visible and game.guide_body.visible, "Task guide starts expanded")
	game.guide_toggle.button_pressed = false
	check(not game.guide_body.visible, "Task guide collapses on toggle")
	game.guide_toggle.button_pressed = true
	check(game.guide_body.visible, "Task guide expands on toggle")

	# Before entering site, 3D floor arrow points toward the PPE locker.
	game._update_task_guide()
	check(game.task_guide != null and game.task_guide.visible, "3D floor task guide visible before PPE check-in")

	# Obtrusive top-center Interact button stays hidden during normal gameplay; right-side button becomes Interact.
	game._player.position = Vector3(-2.6, 1.0, 14.8)
	game._update_prompt()
	check(game.nearby == "Equip PPE", "Nearby detects PPE locker")
	check(not game.get_node("Practice/Interact").visible, "Top-center Interact button stays hidden during gameplay")
	check(game._controls.get_node("InspectButton/Caption").text == "Interact", "Right-side Inspect button switches to Interact")

	# 2. Dev Debugger opens Conditions & PPE and shows live FPS.
	game.set_development_mode(true)
	check(game.dev_debugger.visible, "DevDebugger visible in development mode")
	check(game.dev_debugger.fps_label.text.ends_with("FPS"), "FPS readout displays FPS text")
	game.dev_debugger.debug_button.emit_signal("pressed")
	check(game.dev_debugger.popup_open and game.dev_debugger.popup_backdrop.visible, "Debugger popup opens on click")
	check(not game._player._input_enabled, "Player input paused while debugger popup is open")
	game.dev_debugger.action_requested.emit(&"equip_required")
	check(game.run.entered, "Debugger EquipRequired unlocks site entry")
	game.dev_debugger.close_header_button.emit_signal("pressed")
	check(game._player._input_enabled, "Player input restored when debugger closes")

	# After entering site with unread records, 3D arrow points to nearest record; once all 3 read, NO arrow for hazards!
	game._update_task_guide()
	check(game.task_guide.visible, "3D floor arrow guides to unread non-hazard records")
	for r in [game.get_node("Site/Register"), game.get_node("Site/Plate"), game.get_node("Site/Permit")]:
		game.run.records.append(r.get_meta("record"))
	game._update_task_guide()
	check(not game.task_guide.visible, "3D floor arrow hidden once only hazards remain")

	# 3. Pause menu has Menu, Settings, and Case Progress icon tabs (no CASE 01 badge, no redundant Controls or Back buttons).
	game.pause_game()
	check(game.folder_tabs.get_node_or_null("MenuTab") != null and game.folder_tabs.get_node("MenuTab").icon != null, "MenuTab has label and icon")
	check(game.folder_tabs.get_node("SettingsTab").text == "Settings" and game.folder_tabs.get_node("SettingsTab").icon != null, "SettingsTab has label and icon")
	check(game.folder_tabs.get_node("ProgressTab").text == "Case Progress" and game.folder_tabs.get_node("ProgressTab").icon != null, "ProgressTab has label and icon")
	check(game.menu.get_node_or_null("Top/Badge") == null, "CASE 01 badge removed from Pause header")
	check(game.menu.get_node("Top/Heading").text == "Menu", "Tab title is bold header at top")
	check(game.menu.get_node_or_null("Main/Links") == null, "Redundant Controls/Conditions/Gear links removed from Menu")
	check(game.settings_panel.get_node_or_null("Back") == null, "Redundant Back to pause button removed from Settings")
	check(not game.menu.get_node("Main/SummaryCard/Summary").text.contains("/"), "Pause summary has no ugly slash separator")

	game.folder_tabs.get_node("SettingsTab").emit_signal("pressed")
	check(game.mode == "settings" and game.settings_panel.visible and game.menu.get_node("Top/Heading").text == "Settings", "SettingsTab opens Settings panel")
	var controls_panel = game.settings_panel.get_node("Controls")
	check(controls_panel.get_node_or_null("InvertY") == null, "Invert vertical look removed")
	check(controls_panel.get_node_or_null("AppearanceSection") == null, "Appearance removed from Controls")

	game.folder_tabs.get_node("ProgressTab").emit_signal("pressed")
	check(game.mode == "progress" and game.progress_panel.visible and game.menu.get_node("Top/Heading").text == "Case Progress", "ProgressTab opens Case Progress panel")
	check(game.progress_panel.get_node("ProgressCard/BarStack/OverallBar").value > 0.0, "Case Progress displays non-zero progress bar")
	check(game.progress_panel.get_node("Metrics/StageTile/Box/StageValue").text == "Initial Inspection", "Progress shows current stage")
	check(game.progress_panel.get_node("Details/RecordsTile/Box/RecordsValue").text.contains("✓ Office log"), "Progress shows completed records")
	check(game.progress_panel.get_node("Details/PpeTile/Box/PpeStatus").text.begins_with("Cleared"), "Progress shows cleared PPE status")

	game.folder_tabs.get_node("MenuTab").emit_signal("pressed")
	check(game.mode == "pause" and game.menu.get_node("Main").visible, "MenuTab returns to Menu panel")

	# Save and exit uses the matching inline dark confirmation inside SiteMenu (not the old Shade dialog).
	game.menu.get_node("Main/Exit").emit_signal("pressed")
	check(game.mode == "exit" and game.exit_confirm.visible and not game.get_node("Practice/Shade").visible, "Save and exit opens matching inline confirmation")
	game.exit_confirm.get_node("Actions/Cancel").emit_signal("pressed")
	check(game.mode == "pause" and game.menu.get_node("Main").visible, "Keep inspecting returns to Menu panel")

	# Tap outside pause menu backdrop dismisses the menu.
	await process_frame
	var tap_out := InputEventMouseButton.new()
	tap_out.button_index = MOUSE_BUTTON_LEFT
	tap_out.pressed = true
	tap_out.global_position = Vector2(2, 2)
	game._on_menu_backdrop_input(tap_out)
	check(game.mode == "", "Tapping outside pause menu closes it")
	game.pause_game()

	# 4. Release / non-development gating hides DevDebugger and blocks Conditions.
	game.set_development_mode(false)
	check(not game.dev_debugger.visible, "DevDebugger hidden outside development")
	game._show_conditions()
	check(game.mode == "pause", "_show_conditions blocked outside development")

	# 4b. Verify ObjectPool, TaskManager (office-first), HazardManager (rainy puddles), EventsManager (Fire+T-PASS & Quake), FrontRoad & Extinguisher.
	game.set_development_mode(true)
	game._action(0)
	check(game.object_pool != null and game.task_manager != null and game.hazard_manager != null and game.events_manager != null, "Reusable managers initialized")
	check(game.get_node_or_null("Neighborhood/FrontRoad") != null, "FrontRoad mounted outside site")
	check(game.get_node_or_null("Site/Fire/Extinguisher") != null, "3D FireExtinguisher mounted at Fire Point")
	game._set_weather("rainy")
	check(game.object_pool.active_count(&"slippery_puddle") >= 2, "Rainy weather spawns pooled slippery puddle hazards")
	game._set_weather("afternoon")
	check(game.object_pool.active_count(&"slippery_puddle") == 0, "Dry weather returns slippery puddles to pool")
	game.dev_debugger.action_requested.emit(&"trigger_fire")
	check(game.events_manager.active_event == "fire" and game.object_pool.active_count(&"event_fire") == 1, "Fire event spawns pooled fire")
	check(game.task_manager.has_urgent_task(), "Fire event registers urgent task")
	game.events_manager.pickup_extinguisher()
	check(game.events_manager.has_extinguisher and not game.get_node("Site/Fire/Extinguisher").visible, "Picking up extinguisher hides prop")
	game._on_tpass_completed()
	check(game.object_pool.active_count(&"event_fire") == 0 and game.events_manager.event_stage == "evacuate", "Completing T-PASS clears fire and transitions to evacuation")
	game.events_manager.resolve_event()
	check(game.get_node("Site/Fire/Extinguisher").visible and not game.task_manager.has_urgent_task(), "Resolving event restores extinguisher and clears urgent task")
	game.dev_debugger.action_requested.emit(&"trigger_quake")
	check(game.events_manager.active_event == "earthquake" and game.object_pool.active_count(&"quake_debris") >= 1, "Earthquake spawns pooled debris")
	game.events_manager.resolve_event()

	game.free()

	# 5. Layout fit checks at landscape mobile sizes (844x390 and 640x360).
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
		check(screen.encloses(shell.get_global_rect()), "Pause Menu fits %s: %s" % [vp_size, shell.get_global_rect()])
		check(screen.encloses(bar.get_global_rect()), "Bottom FPS bar fits %s: %s" % [vp_size, bar.get_global_rect()])
		check(screen.encloses(popup.get_global_rect()), "Debugger popup fits %s: %s" % [vp_size, popup.get_global_rect()])
		# Also verify Case progress and ExitConfirm fit cleanly on landscape mobile.
		menu_ui.get_node("Center/Shell/Card/Stack/Main").hide()
		menu_ui.get_node("Center/Shell/Card/Stack/Progress").show()
		await process_frame
		check(screen.encloses(shell.get_global_rect()), "Case progress tab fits %s: %s" % [vp_size, shell.get_global_rect()])
		menu_ui.get_node("Center/Shell/Card/Stack/Progress").hide()
		menu_ui.get_node("Center/Shell/Card/Stack/ExitConfirm").show()
		await process_frame
		check(screen.encloses(shell.get_global_rect()), "Save and exit confirmation fits %s: %s" % [vp_size, shell.get_global_rect()])
		# Verify RestartConfirm & LevelLoader scenes instantiate & fit cleanly with high contrast.
		var rc: CanvasLayer = RestartConfirmScene.instantiate()
		rc.show()
		vp.add_child(rc)
		var loader: CanvasLayer = LevelLoaderScene.instantiate()
		vp.add_child(loader)
		await process_frame
		var rc_card: PanelContainer = rc.get_node("Scrim/Center/Card")
		check(screen.encloses(rc_card.get_global_rect()), "RestartConfirm fits %s" % vp_size)
		var rc_bg: Color = rc_card.get_theme_stylebox("panel").bg_color
		var rc_msg_col: Color = rc.get_node("Scrim/Center/Card/Stack/Notice/Message").get_theme_color("font_color")
		check(absf(rc_bg.get_luminance() - rc_msg_col.get_luminance()) > 0.45, "RestartConfirm message has strong contrast")
		var confirm_btn: Button = rc.get_node("Scrim/Center/Card/Stack/Actions/Confirm")
		var c_bg: Color = confirm_btn.get_theme_stylebox("normal").bg_color
		var c_fg: Color = confirm_btn.get_theme_color("font_color")
		check(absf(c_bg.get_luminance() - c_fg.get_luminance()) > 0.45, "RestartConfirm primary button has strong contrast")
		check(loader.get_node("Backdrop/SitePhoto").texture != null, "LevelLoader displays site background image")
		var tpass: Control = TpassScene.instantiate()
		vp.add_child(tpass)
		tpass.open_minigame()
		await process_frame
		var tpass_card: Control = tpass.get_node("Center/Card")
		check(screen.encloses(tpass_card.get_global_rect()), "TpassMinigame fits %s: %s" % [vp_size, tpass_card.get_global_rect()])
		vp.free()

	print("Pause & debugger UI failed: ", failed)
	quit(int(failed))
