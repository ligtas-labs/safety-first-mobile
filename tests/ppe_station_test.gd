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
	var before_office = game._player.position
	game._player.global_position = game.get_node("Site/Office/OfficeWindow").global_position + Vector3.BACK
	game._update_prompt()
	game._inspect_record(game.get_node("Site/Office/OfficeWindow"))
	check(game.mode == "documents", "Collect files before PPE")
	game.document_folder.close_binder()
	game._player.position = before_office
	game.nearby = "Equip PPE"
	game._interact()
	check(game.mode == "locker", "Locker opened")
	await process_frame
	for slot in game.gear.get_children():
		var bounds: Rect2 = slot.get_global_rect()
		var title: Rect2 = slot.get_node("Card/Name").get_global_rect()
		var purpose: Rect2 = slot.get_node("Card/Use").get_global_rect()
		check(title.position.y >= bounds.end.y - 36.1 and title.size.x == bounds.size.x, "Caption below icon on " + str(slot.name))
		check(purpose.position.y >= title.end.y and bounds.encloses(purpose), "Purpose fits " + str(slot.name))
		if slot.get_node("Card/Required").visible:
			check(bounds.encloses(slot.get_node("Card/Required").get_global_rect()), "Badge inside " + str(slot.name))
		check(slot.has_node("Card/Name") and slot.has_node("Card/Use"), "Label and purpose under " + str(slot.name))
	check(root.disable_3d and not game.fitting.disable_3d, "Only equipment renders behind locker")
	check(game.inspect_bar.visible, "InspectBar visible in locker")
	check(game.preview.closeup_active and game.ppe_station.portrait.visible, "Portrait and item visible together")
	game.gear.get_node("Gloves").button_pressed = true
	check(game.ppe_station.portrait.visitor.get_node("Gloves").visible, "Worker wears selected gloves")
	check(game.preview.inspected_piece == &"Gloves", "Selection focuses 3D item")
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
	var dist_before: float = game.fitting.get_node("Camera").position.z
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.25
	game.preview._gui_input(pinch)
	var dist_after: float = game.fitting.get_node("Camera").position.z
	check(dist_after < dist_before, "Pinch-to-zoom brings close-up camera closer")

	check(game.mode == "locker", "Rotation and zoom stay in locker")
	game._action(1) # Close locker
	check(not root.disable_3d, "Site renders after locker closes")

	# Rack inspection shares the locker, including rotation discoveries.
	var rack_gloves: Node = game.get_node("Site/Locker/Display/Items/Gloves")
	check(rack_gloves.is_in_group("inspectable") and rack_gloves.get_meta("ppe_item") == "Gloves", "Rack Gloves is inspectable")
	game._inspect_record(rack_gloves)
	check(game.mode == "locker" and game.preview.inspected_piece == &"Gloves", "Rack opens same glove view")
	game.preview._rotate_by(Vector2(204.0 / 0.65, 4.0 / 0.55))
	check(game.ppe_station.discovered.has(&"Gloves"), "Rotation reveals glove inspection guidance")
	game._action(1)
	check(game.mode == "" and not game.ppe_station.visible, "Return directly to the site")

	game._inspect_record(rack_gloves)
	var ears: Button = game.gear.get_node("Earplugs")
	var helmet: Button = game.gear.get_node("Helmet")
	ears.button_pressed = true
	for mounted in [true, false]:
		helmet.button_pressed = mounted
		game.preview.set_inspected_piece(&"Earplugs")
		check(game.ppe_station.portrait.visitor.get_node("HelmetMuffs").visible == mounted, "Helmet mounts follow helmet")
		check(game.ppe_station.portrait.visitor.get_node("Earplugs").visible != mounted, "Band is exclusive to unmounted cups")
		check(game.preview.caption_text().contains("helmet clips") == mounted, "Caption matches ear protection")
		check(ears.icon.resource_path.contains("ppe_mounted") == mounted, "Earmuff icon follows mounted model")
	game.free()
	print("PPE station failed: ", failed)
	quit(int(failed))
