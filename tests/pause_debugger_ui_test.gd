extends SceneTree

const MapScene := preload("res://content/cases/work_at_height/work_at_height.tscn")
const SiteMenuScene := preload("res://ui/gameplay/site_menu.tscn")
const DebuggerScene := preload("res://ui/debug/dev_debugger.tscn")
const RestartConfirmScene := preload("res://ui/modules/restart_confirm.tscn")
const LevelLoaderScene := preload("res://ui/shared/level_loader.tscn")
const TpassScene := preload("res://ui/gameplay/tpass_hud.tscn")
const PpeStationScene := preload("res://ui/gameplay/ppe_station_overlay.tscn")
const EventBannerScene := preload("res://ui/gameplay/event_banner.tscn")
const CinematicBarScene := preload("res://ui/gameplay/cinematic_bar.tscn")
const DocumentFolderScene := preload("res://ui/gameplay/document_folder_overlay.tscn")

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
	check(game.nearby == "Collect files first", "Locker waits for office files")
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

	# After entering site, 3D arrow points to Site Office window; once office files collected, NO arrow for hazards!
	game._update_task_guide()
	check(game.task_guide.visible, "3D floor arrow guides to Site Office window before briefing")
	var before_office = game._player.position
	game._player.global_position = game.get_node("Site/Office/OfficeWindow").global_position + Vector3.BACK
	game._update_prompt()
	game._inspect_record(game.get_node("Site/Office/OfficeWindow"))
	check(game.mode == "documents" and game.document_folder.visible, "Office window opens flip-page Document Binder")
	check(game.equippable_manager.is_unlocked(&"documents") and game._camera_layer._documents_slot.visible, "Office window unlocks Documents equippable in hotbar")
	game.document_folder.show_page(1)
	game.document_folder.show_page(2)
	game.document_folder.close_binder()
	check(game.run.records.size() == 3, "Flipping through binder marks all 3 compliance records read")
	game._update_task_guide()
	check(not game.task_guide.visible, "3D floor arrow hidden once only hazards remain")

	# 3. Pause menu has Menu, Settings, and Case Progress icon tabs (no CASE 01 badge, no redundant Controls or Back buttons).
	game.pause_game()
	check(game.folder_tabs.get_node_or_null("MenuTab") != null and game.folder_tabs.get_node("MenuTab").icon != null, "MenuTab has label and icon")
	check(game.folder_tabs.get_node("SettingsTab").text == "Settings" and game.folder_tabs.get_node("SettingsTab").icon != null, "SettingsTab has label and icon")
	check(game.folder_tabs.get_node("ProgressTab").text == "Case progress" and game.folder_tabs.get_node("ProgressTab").icon != null, "ProgressTab has label and icon")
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
	check(game.mode == "progress" and game.progress_panel.visible and game.menu.get_node("Top/Heading").text == "Case progress", "ProgressTab opens Case Progress panel")
	check(game.progress_panel.get_node("ProgressCard/BarStack/OverallBar").value > 0.0, "Case Progress displays non-zero progress bar")
	check(game.progress_panel.get_node("Metrics/StageTile/Box/StageValue").text == "Initial inspection", "Progress shows current stage")
	check(game.progress_panel.get_node("Details/RecordsTile/Box/RecordsValue").text.contains("✓ " + game.case_documents[0].title), "Progress shows completed office documents")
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

	# 4b. Verify ObjectPool, TaskManager, HazardManager, EventsManager, EquippableManager, ConditionsManager, NpcPath3D, Rainy hazards & 1-event rule.
	game.set_development_mode(true)
	game._action(0)
	check(game.object_pool != null and game.task_manager != null and game.hazard_manager != null and game.events_manager != null and game.cinematic_manager != null and game.equippable_manager != null and game.conditions_manager != null, "All reusable managers initialized")
	check(game.get_node_or_null("Neighborhood/FrontRoad") != null, "FrontRoad mounted outside site")
	check(game.get_node_or_null("Site/MeshScreenBack") != null, "Green safety mesh wraps back of facade")
	check(game.get_node_or_null("Site/TowerDeck4") == null, "East viewing tower removed")
	check(game.get_node_or_null("Site/NpcPaths/YardPatrolPath") != null, "Editable NpcPath3D nodes present")
	game.dev_debugger.action_requested.emit(&"toggle_paths")
	check(game.show_npc_paths and game.get_node("Site/NpcPaths/YardPatrolPath").show_in_game, "DevDebugger toggles visible NPC path lines")
	game.dev_debugger.action_requested.emit(&"toggle_paths")
	check(game.get_node_or_null("Site/Fire/Extinguisher") != null, "3D FireExtinguisher mounted at Fire Point")
	check(game.held_extinguisher != null, "First-person HeldExtinguisher mounted on player camera")
	game._set_weather("rainy")
	check(game.object_pool.active_count(&"slippery_puddle") >= 2, "Rainy weather spawns pooled slippery floor hazards")
	check(game.object_pool.active_count(&"wet_wiring") >= 1, "Rainy weather spawns pooled sparking wet wiring hazards")
	var puddle_list: Array = game.object_pool.active_nodes(&"slippery_puddle")
	check(not puddle_list.is_empty() and puddle_list[0].collision_layer == 2, "Slippery puddles are walkable (non-blocking layer 2)")
	game._player.enter_slippery_surface()
	check(game._player.is_on_slippery_surface(), "Player enters slow slippery physics on puddle")
	game._player.exit_slippery_surface()
	check(not game._player.is_on_slippery_surface(), "Player exits slow slippery physics cleanly")
	check(game._attempt.active.is_configured_hazard(&"slippery_floor") and game._attempt.active.is_configured_hazard(&"wet_wiring"), "Rainy hazards registered in HIRAC")
	check(not game.conditions_manager.allows_special_events("rainy"), "Rainy weather suppresses extra Fire/Earthquake events (no evacuation on rain)")
	game._set_weather("afternoon")
	check(game.object_pool.active_count(&"slippery_puddle") == 0 and game.object_pool.active_count(&"wet_wiring") == 0, "Dry weather returns rainy hazards to pool")
	var base_hazards: int = game._total_stage_hazards()
	game.dev_debugger.action_requested.emit(&"trigger_fire")
	check(game.events_manager.active_event == "fire" and game.object_pool.active_count(&"event_fire") == 1, "Fire event spawns pooled wood-plank fire")
	check(game._total_stage_hazards() == base_hazards + 1, "Fire event adds dynamic photographable hazard")
	check(game.event_banner.visible and game.event_banner.theme_kind == "fire", "Non-blocking Fire event banner shown")
	check(game.mode == "", "Fire event does not trap player in blocking modal")
	check(game.task_manager.has_urgent_task(), "Fire event registers urgent task")
	game.events_manager.pickup_extinguisher()
	check(game.events_manager.has_extinguisher and game.equippable_manager.is_unlocked(&"extinguisher") and game._camera_layer._extinguisher_slot.visible, "Picking up extinguisher unlocks hotbar slot")
	check(not game.get_node("Site/Fire/Extinguisher").visible and game.held_extinguisher.visible, "Picking up extinguisher hides prop and shows held 3D extinguisher")
	var fire_node: Node3D = game.hazard_manager.active_fire_node()
	check(fire_node != null, "active_fire_node returns live FireSource")
	var start_intensity: float = fire_node.intensity
	fire_node.apply_extinguish(0.4)
	check(fire_node.intensity < start_intensity, "Partial suppression reduces fire intensity")
	fire_node.apply_extinguish(fire_node.intensity)
	game._on_tpass_completed()
	check(game.object_pool.active_count(&"event_fire") == 1 and fire_node.is_extinguished and game.events_manager.event_stage == "evacuate", "Completing T-PASS extinguishes fire while keeping charred planks photographable")
	check(not game.events_manager.has_extinguisher, "Completing T-PASS releases held extinguisher state")
	game.events_manager.resolve_event()
	check(game.get_node("Site/Fire/Extinguisher").visible and not game.task_manager.has_urgent_task(), "Resolving event restores extinguisher and clears urgent task")
	# Strict 1-event-per-level rule: non-debug trigger_event must NOT fire a second event!
	game.events_manager.trigger_event("earthquake", false)
	check(game.events_manager.active_event == "", "Only one special event allowed per attempt")
	# Debug force trigger still works for testing Earthquake
	game.dev_debugger.action_requested.emit(&"trigger_quake")
	check(game.events_manager.active_event == "earthquake" and game.object_pool.active_count(&"quake_debris") >= 1, "Earthquake spawns pooled debris")
	check(game._attempt.active.is_configured_hazard(&"quake_debris"), "Earthquake debris registered as photographable HIRAC hazard")
	check(game.event_banner.visible and game.event_banner.theme_kind == "earthquake", "Non-blocking Earthquake event banner shown")
	game.events_manager.resolve_event()
	# Verify CinematicCameraManager plays and skips cleanly
	game._play_intro_cinematic()
	check(game.cinematic_manager.is_playing and game.cinematic_bar.visible, "CinematicCameraManager starts intro sequence")
	game.cinematic_manager.skip()
	check(not game.cinematic_manager.is_playing and not game.cinematic_bar.visible, "CinematicCameraManager skips cleanly")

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
		check(loader.get_node("Backdrop/TitleGraphic").texture != null, "LevelLoader displays top-right supplied title graphic")
		check(screen.encloses(loader.get_node("Backdrop/TitleGraphic").get_global_rect()), "LevelLoader title graphic fits top-right on %s" % vp_size)
		var tpass: Control = TpassScene.instantiate()
		vp.add_child(tpass)
		tpass.show()
		var ppe_st: Control = PpeStationScene.instantiate()
		ppe_st.show()
		vp.add_child(ppe_st)
		var eb: Control = EventBannerScene.instantiate()
		vp.add_child(eb)
		eb.show_event("earthquake", "EARTHQUAKE ALERT", "Duck, Cover & Hold!")
		var cb: Control = CinematicBarScene.instantiate()
		cb.show()
		vp.add_child(cb)
		var df: Control = DocumentFolderScene.instantiate()
		df.show()
		vp.add_child(df)
		await process_frame
		await process_frame
		check(screen.encloses(tpass.get_node("BottomHint").get_global_rect()), "TpassHud bottom hint fits %s" % vp_size)
		check(screen.encloses(ppe_st.get_node("Layout/InspectBar").get_global_rect()), "Full-screen PpeStation fits %s" % vp_size)
		for ppe_btn in ppe_st.get_node("Layout/Fitting/Gear").get_children():
			check(screen.encloses(ppe_btn.get_global_rect()), "PPE gear button %s fits %s" % [ppe_btn.name, vp_size])
		check(screen.encloses(eb.get_global_rect()), "EventBanner fits %s" % vp_size)
		check(eb.get_node("Card").size.y <= 104.0, "EventBanner stays compact top banner (%s)" % eb.get_node("Card").size)
		check(screen.encloses(cb.get_node("SkipButton").get_global_rect()), "Cinematic SkipButton fits %s" % vp_size)
		check(cb.get_node_or_null("TopBar") == null and cb.get_node_or_null("DialogueBox/DialogueLabel") != null, "Cinematic uses fade gradient and site dialogue")
		check(screen.encloses(df.get_node("Backdrop/Center/Binder").get_global_rect()), "DocumentFolder binder fits %s" % vp_size)
		vp.free()

	print("Pause & debugger UI failed: ", failed)
	quit(int(failed))
