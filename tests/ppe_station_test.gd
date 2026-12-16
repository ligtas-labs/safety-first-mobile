extends SceneTree

const MapScene := preload("res://content/cases/work_at_height/work_at_height.tscn")

const EXPECTED_PPE := [
	"Helmet",
	"Boots",
	"Vest",
	"Gloves",
	"Glasses",
	"Earplugs",
	"Mask",
	"Harness",
]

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

	# 1. Original first-person ArmsMesh preserved (material "Arms") + fitted GlovesMesh toggle.
	var hands: Node = game._player.get_node("Camera3D/Hands")
	var arms := hands.find_child("ArmsMesh", true, false) as MeshInstance3D
	var gloves := hands.find_child("GlovesMesh", true, false) as MeshInstance3D
	check(arms != null and arms.mesh != null, "ArmsMesh exists")
	check(gloves != null and gloves.mesh != null, "GlovesMesh exists")
	if arms != null and arms.mesh != null:
		var mat := arms.mesh.surface_get_material(0)
		check(mat != null and mat.resource_name == "Arms", "Original ArmsMesh material restored")
	game.run.ppe = ["Gloves"]
	game._apply_world()
	check(gloves != null and gloves.visible and arms.material_override == null, "GlovesMesh shown over original ArmsMesh")
	game.run.ppe = []
	game._apply_world()
	check(gloves != null and not gloves.visible, "GlovesMesh hidden when unequipped")

	# 2. All 8 PPE items are visibly displayed at the in-world PPE station.
	var display_items: Node = game.get_node_or_null("Site/Locker/Display/Items")
	check(display_items != null, "In-world PPE station display exists")
	if display_items != null:
		for item_name in EXPECTED_PPE:
			var slot := display_items.get_node_or_null(item_name) as Node3D
			check(slot != null and slot.visible, "In-world PPE visible: " + item_name)
			if slot != null:
				var meshes := slot.find_children("*", "MeshInstance3D", true, false)
				check(meshes.size() > 0, "In-world PPE has 3D mesh: " + item_name)

	# 3. Locker UI supports both full-body preview and close-up 3D inspection of every PPE item.
	game._action(0)
	game.nearby = "Equip PPE"
	game._interact()
	check(game.mode == "locker", "Locker opened")
	check(game.inspect_bar.visible, "InspectBar visible in locker")
	check(not game.preview.closeup_active, "Starts in full-body avatar view")
	check(game.fitting.get_node("Visitor").visible and not game.fitting.get_node("Closeup").visible, "Visitor shown initially")

	# Select Gloves and switch to close-up view.
	game.gear.get_node("Gloves").button_pressed = true
	check(game.fitting.get_node("Visitor/Gloves").visible, "VisitorGloves shown on avatar")
	check(game.preview.inspected_piece == &"Gloves", "Tapping Gloves focuses Gloves for close-up")

	var mode_btn: Button = game.inspect_bar.get_node("Controls/ModeToggle")
	mode_btn.emit_signal("pressed")
	check(game.preview.closeup_active, "Close-up view activated")
	var solo_toggle: Button = game.inspect_bar.get_node("Controls/ToggleEquip")
	check(solo_toggle.visible and solo_toggle.button_pressed, "Solo Close-up view shows clear Equipped check button")
	solo_toggle.button_pressed = false
	check(not game.gear.get_node("Gloves").button_pressed, "Unchecking solo Close-up equip button unequips item")
	solo_toggle.button_pressed = true
	check(game.gear.get_node("Gloves").button_pressed, "Checking solo Close-up equip button equips item")
	check(game.fitting.get_node("Closeup").visible and not game.fitting.get_node("Visitor").visible, "Closeup 3D stage visible")
	check(game.fitting.get_node("Closeup/Pivot/Gloves").visible, "Gloves close-up model visible")
	check(not game.fitting.get_node("Closeup/Pivot/Helmet").visible, "Other close-up models hidden")

	# Step through every PPE item and verify its close-up model is visible and has mesh geometry.
	var next_btn: Button = game.inspect_bar.get_node("Controls/NextItem")
	var seen := {}
	for _i in EXPECTED_PPE.size():
		var current := String(game.preview.inspected_piece)
		seen[current] = true
		var pivot_item := game.fitting.get_node("Closeup/Pivot").get_node(current) as Node3D
		check(pivot_item.visible, "Close-up model visible: " + current)
		check(pivot_item.find_children("*", "MeshInstance3D", true, false).size() > 0, "Close-up model has mesh: " + current)
		next_btn.emit_signal("pressed")
	check(seen.size() == EXPECTED_PPE.size(), "All 8 PPE models inspectable in close-up view")

	# Pinch-to-zoom replaces zoom buttons in both locker preview and artifact inspect overlay.
	check(game.inspect_bar.get_node_or_null("Controls/ZoomIn") == null, "ZoomIn button removed from locker InspectBar")
	check(game.ppe_inspect.get_node_or_null("Hud/BottomBar/Controls/ZoomIn") == null, "ZoomIn button removed from PpeInspectOverlay")
	var dist_before: float = game.fitting.get_node("Camera").position.z
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.25
	game.preview._gui_input(pinch)
	var dist_after: float = game.fitting.get_node("Camera").position.z
	check(dist_after < dist_before, "Pinch-to-zoom brings close-up camera closer")

	# Return to full avatar view and verify full-avatar is rotate-only (no zoom lag!).
	mode_btn.emit_signal("pressed")
	check(not game.preview.closeup_active and game.fitting.get_node("Visitor").visible, "Returned to full avatar view")
	var full_size_before: float = game.fitting.get_node("Camera").size
	game.preview._gui_input(pinch)
	check(is_equal_approx(game.fitting.get_node("Camera").size, full_size_before), "Full avatar view is rotate-only (pinch zoom disabled to prevent lag)")

	# 4. Tomb Raider-style 3D Artifact Inspect Mode from locker "Inspect 3D" button.
	game.inspect_bar.get_node("Controls/ArtifactInspect").emit_signal("pressed")
	check(game.mode == "ppe_inspect" and game.ppe_inspect.visible, "Artifact Inspect Mode opened from locker")
	game.ppe_inspect.close_inspect()
	check(game.mode == "locker", "Closing Artifact Inspect Mode returns to locker")
	game._action(1) # Close locker

	# 5. Picking up an in-world PPE item from the rack via Inspect opens Artifact Inspect Mode directly.
	var rack_gloves: Node = game.get_node("Site/Locker/Display/Items/Gloves")
	check(rack_gloves.is_in_group("inspectable") and rack_gloves.get_meta("ppe_item") == "Gloves", "Rack Gloves is inspectable")
	game._inspect_record(rack_gloves)
	check(game.mode == "ppe_inspect" and game.ppe_inspect.visible, "In-world inspect opens Artifact Inspect Mode")
	check(game.ppe_inspect.current_piece == &"Gloves", "Artifact Inspect Mode focuses picked-up Gloves")

	# Rotate Gloves to face palm hotspot toward camera (+Z) -> discovers hidden safety detail!
	check(game.ppe_inspect.discovered_count(&"Gloves") == 0, "Starts with 0 discovered details on Gloves")
	game.ppe_inspect.set_orbit_degrees(180.0, -8.0)
	check(game.ppe_inspect.discovered_count(&"Gloves") >= 1, "Rotating to hidden detail triggers discovery")
	check(game.ppe_inspect.detail_title.text.begins_with("Detail inspected:"), "Commentary card reveals safety detail")

	# Equip Gloves directly from Artifact Inspect Mode.
	game.ppe_inspect.equip_button.button_pressed = true
	check("Gloves" in game.run.ppe, "Equipping from Artifact Inspect Mode updates run.ppe")
	check(gloves.visible, "First-person GlovesMesh shown when equipped from Inspect Mode")

	# Closing returns to first-person gameplay.
	game.ppe_inspect.close_inspect()
	check(game.mode == "" and not game.ppe_inspect.visible, "Closing in-world Artifact Inspect Mode returns to gameplay")

	game.free()
	print("PPE station failed: ", failed)
	quit(int(failed))
