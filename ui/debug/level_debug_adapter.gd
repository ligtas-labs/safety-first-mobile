extends Node

var level: Node
@onready var dev_debugger := get_parent()


func attach(host: Node) -> void:
	if not OS.is_debug_build() or level != null:
		return
	level = host
	dev_debugger.state_provider = _debug_snapshot
	dev_debugger.popup_toggled.connect(_on_debugger_popup_toggled)
	dev_debugger.action_requested.connect(_on_debugger_action)
	dev_debugger.set_crew_frozen(level.crew_held)


func _debug_snapshot() -> Dictionary:
	var pos: Vector3 = level._player.position if level._player != null else Vector3.ZERO
	var count := 0
	for key in level.run.get("photos", {}):
		if str(key).begins_with(str(level.run.get("state", "initial")) + "/"):
			count += 1
	var ppe_list: Array = level.run.get("ppe", [])
	return {
		"stage": level.run.get("state", "initial"),
		"entered": level.run.get("entered", false),
		"weather": level.run.get("weather", "afternoon"),
		"records": SiteRecords.progress(level.run),
		"photos": str(count),
		"ppe": ", ".join(ppe_list) if not ppe_list.is_empty() else "None",
		"pos": "(%.1f, %.1f, %.1f)" % [pos.x, pos.y, pos.z],
		"crew_held": level.crew_held,
	}


func _on_debugger_popup_toggled(open: bool) -> void:
	if level._player == null:
		return
	if open:
		if level.mode == "":
			level._player.set_input_enabled(false)
	else:
		if level.mode == "" and not level._worksheet.visible and not level._assessment.visible and not level.climbing:
			level._player.set_input_enabled(true)


func _on_debugger_action(action: StringName) -> void:
	if not level.development_mode:
		return
	match action:
		&"conditions":
			if level.mode == "":
				level.pause_game()
			level._show_conditions()
		&"ppe":
			level._open_locker()
		&"equip_required":
			var chosen: Array = level.run.ppe.duplicate()
			for item in level.required_ppe():
				if not chosen.has(item):
					chosen.append(item)
			level.run.ppe = chosen
			level.run.entered = true
			level._apply_world()
			level._save()
		&"toggle_freeze":
			level.crew_held = not level.crew_held
			level.conditions.get_node("Freeze").set_pressed_no_signal(level.crew_held)
			level.conditions.get_node("Freeze").text = "Resume crew" if level.crew_held else "Pause crew"
			dev_debugger.set_crew_frozen(level.crew_held)
			level._hold_crew(level.crew_held)
		&"trigger_fire", &"trigger_quake":
			if level.events_manager != null:
				dev_debugger.set_popup_open(false)
				level.run.entered = true
				level.run["office_briefed"] = true
				level._apply_world()
				level.events_manager.resolve_event()
				var kind := "fire" if action == &"trigger_fire" else "earthquake"
				level.events_manager.trigger_event(kind, true)
		&"toggle_paths":
			_set_npc_paths_visible(not level.show_npc_paths)
		&"pause":
			level.pause_game()


func _set_npc_paths_visible(enabled: bool) -> void:
	level.show_npc_paths = enabled
	var paths_root := level.get_node_or_null("Site/NpcPaths")
	if paths_root != null:
		for child in paths_root.get_children():
			if child.has_method("set_debug_visible"):
				child.set_debug_visible(enabled)
	if dev_debugger != null and dev_debugger.has_method("set_paths_visible"):
		dev_debugger.set_paths_visible(enabled)
