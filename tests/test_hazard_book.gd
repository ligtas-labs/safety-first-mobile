extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var host = load("res://content/controls_test.tscn").instantiate()
	root.add_child(host)
	await process_frame
	var book = host.get_node("HUD/HazardBook")
	var controls = host.get_node("HUD/MobileControls")
	controls.move_input = Vector2.ONE
	controls.open_book_button.pressed.emit()
	check(book.visible and controls.move_input == Vector2.ZERO, "open resets joystick")
	if not book.has_method("find_ids"):
		check(false, "missing search")
		quit(1)
		return
	check(book.find_ids("  DeBr ", "") == PackedStringArray(["walkway"]), "partial")
	check(book.find_ids("obstructs", "") == PackedStringArray(["carrying"]), "description")
	var counts := {"Physical": 12, "Electrical": 4, "Chemical": 3, "Ergonomic": 1}
	check(book.find_ids("", "").size() == 20, "20 hazards")
	for category in counts:
		check(category in book.CATEGORIES, "category tab " + category)
		check(book.find_ids("  ", category).size() == counts[category], category)
	check(book.find_ids(" kUrYeNtE ", "Electrical").size() == 4, "Filipino electrical search")
	check(book.find_ids("alikabok", "Chemical").has("paint_dust"), "Filipino dust search")
	book.get_node("%Tabs").get_child(book.CATEGORIES.find("Electrical")).pressed.emit()
	var visible_ids := PackedStringArray()
	for card in book.get_node("%ActivityGrid").get_children():
		if card.visible:
			visible_ids.append(book.Entries.DATA[str(card.name)].id)
	check(visible_ids == PackedStringArray(["damaged_cable", "power_lines", "grounding", "welding"]), "Electrical tab")
	book.get_node("%ClearFilters").pressed.emit()
	var seen := {}
	check(book.find_ids("scraps", "") == PackedStringArray(["walkway"]), "keywords")
	book.filter_entries("", "Empty")
	check(book.get_node("%EmptyResults").text == "No hazards in this category.", "category empty")
	book.filter_entries("zzzz", "Physical")
	check(book.get_node("%EmptyResults").text == "No hazards found.", "empty")
	book.get_node("%ClearFilters").pressed.emit()
	for card in book.get_node("%ActivityGrid").get_children():
		check(card.visible, "reset restores " + str(card.name))
	var search = book.get_node("%Search")
	search.text = " TRuC "
	search.text_changed.emit(search.text)
	var truck = book.get_node("%ActivityGrid/HeavyEquipmentCard")
	truck.pressed.emit()
	book.request_back()
	check(search.text == " TRuC " and truck.has_focus(), "restore search")
	search.grab_focus()
	book.request_back()
	check(book.visible and not search.has_focus(), "dismiss keyboard first")
	search.clear()
	search.text_changed.emit("")
	for card in book.get_node("%ActivityGrid").get_children():
		card.pressed.emit()
		await process_frame
		var entry = book.Entries.DATA[str(card.name)]
		var detail = book.get_node("%Detail")
		check(detail.get_node("%HazardName").text == entry.name, "correct title")
		check(detail.get_node("%Figure/Image").texture.resource_path.ends_with(entry.id + ".webp"), "image")
		check(not seen.has(entry.id), "unique hazard " + entry.id)
		seen[entry.id] = true
		for field in ["name", "description", "people", "harm", "control"]:
			check(not entry[field].strip_edges().is_empty(), entry.id + " " + field)
		check(entry.sources.size() > 0 and detail.get_node("%Sources").get_child_count() == entry.sources.size(), "references")
		check(not entry.has("practice"), "dictionary only")
		if not detail.has_method("turn_page"):
			check(false, "missing page turn")
			quit(1)
			return
		check(detail.get_node("%Overview").visible and not detail.get_node("%Guidance").visible, "first page")
		var fixed = detail.get_node("%Figure").get_global_rect()
		detail.turn_page()
		detail.turn_page()
		await create_timer(0.5).timeout
		check(detail.get_node("%Guidance").visible and not detail.get_node("%Overview").visible, "single turn")
		check(detail.get_node("%Figure").get_global_rect() == fixed, "fixed left page")
		for i in entry.sources.size():
			var citation = detail.get_node("%Sources").get_child(i).get_node("Citation").text
			check(entry.sources[i].title in citation and entry.sources[i].locator in citation, "source locator")
			if entry.sources[i].has("url"):
				check("DOLE-OSHC" in citation, "source credit")
		var figure = detail.get_node("%Figure")
		if not figure.has_node("Clip"):
			check(false, "missing offline construction clip")
			quit(1)
			return
		var clip = figure.get_node("Clip")
		check(not entry.has("video_id") and not clip.is_playing(), "no external video or autoplay")
		figure.get_node("Play").pressed.emit()
		check(clip.is_playing() and clip.stream.resource_path.ends_with(entry.id + ".ogv"), "matching offline clip")
		figure.get_node("Play").pressed.emit()
		check(not clip.is_playing() and not clip.visible, "restore poster")
		figure.get_node("Play").pressed.emit()
		detail.turn_page()
		await create_timer(0.5).timeout
		check(detail.get_node("%Overview").visible and not detail.get_node("%Leaf").visible, "reverse turn")
		var copy = entry.duplicate()
		copy.sources = []
		detail.bind_entry(copy)
		check(not clip.is_playing() and clip.stream == null, "release previous video")
		check(detail.get_node("%NoSources").visible and detail.get_node("%Sources").get_child_count() == 0, "no stale references")
		detail.turn_page()
		figure.get_node("Play").pressed.emit()
		book.request_back()
		check(not clip.is_playing() and clip.stream == null, "stop video on back")
		check(not detail.get_node("%Leaf").visible, "cancel turn on back")
		check(card.has_focus(), "restore focus")
	book.request_back()
	check(not book.visible and controls.visible, "close")
	host.queue_free()
	await process_frame
	var tutorial = load("res://content/cases/hot_work/hirac_tutorial.tscn").instantiate()
	root.add_child(tutorial)
	await process_frame
	var camera_layer = tutorial.get_node("CameraLayer")
	var opener = tutorial.get_node("HUD/MobileControls/OpenBook")
	opener.pressed.emit()
	check(not camera_layer.visible, "camera hidden")
	camera_layer.worksheet_requested.emit(opener)
	check(not tutorial.get_node("WorksheetLayer/HiracWorksheet").visible, "worksheet blocked")
	tutorial.get_node("HUD/HazardBook").close_book()
	check(camera_layer.visible and opener.has_focus(), "restore HUD")
	camera_layer.hide()
	opener.pressed.emit()
	tutorial.get_node("HUD/HazardBook").close_book()
	check(not camera_layer.visible, "respect hidden camera")
	tutorial.queue_free()
	await process_frame
	await check_layout(Vector2i(512, 320))
	await check_layout(Vector2i(800, 360))
	print("Book failures: ", failures)
	quit(int(failures > 0))


func check_layout(view_size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = view_size
	root.add_child(viewport)
	var book = load("res://ui/hazard_book/hazard_book.tscn").instantiate()
	viewport.add_child(book)
	book.open_book()
	await process_frame
	await process_frame
	check(book.size.x <= view_size.x, "index fits viewport")
	check(book.get_node("%Category").visible == (view_size.x < 560), "compact categories")
	book.get_node("%ActivityGrid").get_child(0).pressed.emit()
	await process_frame
	await process_frame
	var detail = book.get_node("%Detail")
	check(detail.get_node("%Left").visible, "left page stays visible")
	check(book.size.x <= view_size.x and book.size.y <= view_size.y, "detail fits viewport")
	var sample = book.Entries.DATA.HousekeepingCard.duplicate()
	sample.sources = [{"title": "Example", "year": 2026, "organization": "Fixture"}, {"title": "Second"}]
	detail.bind_entry(sample)
	var rows = detail.get_node("%Sources")
	check(rows.get_child_count() == 2, "multiple sources")
	check(rows.get_child(0).get_node("Citation").text == "Example\nFixture\n2026", "optional metadata")
	check(not rows.get_child(1).get_node("Link").visible, "no missing URL button")
	book.close_book()
	viewport.queue_free()
	await process_frame

