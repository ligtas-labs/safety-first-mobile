extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for size in [Vector2i(512, 320), Vector2i(844, 390), Vector2i(867, 390)]:
		await check_tutorial_buttons(size)
	if failures:
		quit(1)
		return
	var host = load("res://gyms/controls_test.tscn").instantiate()
	root.add_child(host)
	await process_frame
	var book = host.get_node("HUD/BookLayer/HazardBook")
	if not book.has_node("%IndexNext"):
		check(false, "missing paginated index")
		quit(1)
		return
	var controls = host.get_node("HUD/MobileControls")
	var player = host.get_node("Player")
	player.enter_slippery_surface()
	player.velocity = Vector3.RIGHT * 2.0
	var start: Transform3D = player.transform
	controls.move_input = Vector2.ONE
	controls.open_book_button.pressed.emit()
	check(book.visible and controls.move_input == Vector2.ZERO, "open resets joystick")
	check(player.velocity == Vector3.ZERO, "opening stops slippery momentum immediately")
	controls.look_dragged.emit(Vector2(20, 0))
	for frame in 4:
		await physics_frame
	check(player.transform.is_equal_approx(start), "reading prevents sliding and turning")
	player.set_input_enabled(false)
	host.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not book.active and not player.is_input_enabled(), "gym Back respects a newer movement lock")
	controls.open_book_button.pressed.emit()
	book.close_book()
	check(not player.is_input_enabled(), "preserve a pre-existing movement lock")
	player.set_input_enabled(true)
	player.exit_slippery_surface()
	controls.open_book_button.pressed.emit()
	player.set_input_enabled(true)
	check(not player.is_input_enabled(), "gameplay cannot resume movement while reading")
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
	await process_frame
	await process_frame
	var tabs = book.get_node("%Tabs")
	var area = book.get_node("%BookPanel").get_global_rect()
	if book.get_node("%Search").global_position.y < area.position.y + area.size.y * 0.026 + 5:
		check(false, "search needs space below the curved paper edge")
		quit(1)
		return
	check(is_equal_approx(book.get_theme_stylebox("panel").bg_color.a, 0.9), "translucent surround")
	var electrical = tabs.get_child(book.CATEGORIES.find("Electrical"))
	var all_tab = tabs.get_child(0)
	electrical.grab_focus()
	electrical.pressed.emit()
	all_tab.grab_focus()
	all_tab.pressed.emit()
	if not all_tab.has_focus() or electrical.has_focus():
		check(false, "reselecting All must not restore focus to the opener")
		quit(1)
		return
	electrical.pressed.emit()
	if not book.category.is_empty():
		check(false, "first tap should only expand bookmarks")
		quit(1)
		return
	await create_timer(0.25).timeout
	check(tabs.size.x > 48 and book.get_node("%BookPanel").get_global_rect() == area, "expand without reflow")
	book.request_back()
	check(book.visible and book.category.is_empty(), "dismiss without choosing")
	check(all_tab.has_focus() and not electrical.has_focus(), "dismissal restores the highlighted bookmark")
	electrical.pressed.emit()
	electrical.pressed.emit()
	await process_frame
	await process_frame
	var visible_ids := PackedStringArray()
	for page in book.pages.size():
		for card in book.get_node("%ActivityGrid").get_children():
			if card.visible:
				visible_ids.append(book.Entries.DATA[str(card.name)].id)
		if book.get_node("%IndexNext").disabled:
			break
		book.get_node("%IndexNext").pressed.emit()
		await create_timer(0.5).timeout
	for step in book.page_index:
		book.get_node("%IndexPrevious").pressed.emit()
		await create_timer(0.5).timeout
	check(book.page_index == 0, "return to first filtered page")
	var origin = book.results[0]
	origin.pressed.emit()
	var next = book.get_node("%Detail").get_node("%NextHazard")
	for i in range(1, 4):
		next.pressed.emit()
		next.pressed.emit()
		await create_timer(0.5).timeout
		check(book.current_index == i, "single filtered advance")
	check(next.disabled and book.current_index == 3, "stop at last filtered hazard")
	book.request_back()
	check(origin.has_focus() and book.category == "Electrical", "return to filtered origin")
	origin.pressed.emit()
	book.get_node("%Tabs").get_child(0).pressed.emit()
	check(book.get_node("%Detail").visible, "opening bookmarks preserves detail")
	book.get_node("%Tabs").get_child(book.CATEGORIES.find("Ergonomic")).pressed.emit()
	check(book.results.size() == 1 and not book.get_node("%Pager").visible, "bookmark from detail")
	book.results[0].pressed.emit()
	check(next.disabled, "only hazard")
	book.get_node("%Detail").turn_page()
	book.get_node("%Detail").get_node("%DetailClose").pressed.emit()
	check(not book.visible and not book.get_node("%Leaf").visible, "close during turn")
	controls.open_book_button.pressed.emit()
	check(book.results.size() == 20 and book.page_index == 0, "fresh open")
	check(visible_ids == PackedStringArray(["damaged_cable", "power_lines", "grounding", "welding"]), "Electrical tab")
	book.get_node("%ClearFilters").pressed.emit()
	var seen := {}
	check(book.find_ids("scraps", "") == PackedStringArray(["walkway"]), "keywords")
	book.filter_entries("", "Empty")
	check(book.get_node("%EmptyResults").text == "No hazards in this category.", "category empty")
	book.filter_entries("zzzz", "Physical")
	check(book.get_node("%EmptyResults").text == "No hazards found.", "empty")
	book.get_node("%ClearFilters").pressed.emit()
	check(book.results.size() == 20 and book.page_index == 0, "reset restores first page")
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
		if not card.visible:
			book.get_node("%IndexNext").pressed.emit()
			await create_timer(0.5).timeout
		check(card.visible, "reachable " + str(card.name))
		if not card.visible:
			quit(1)
			return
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
		check(detail.get_node("%Overview").visible and not book.get_node("%Leaf").visible, "reverse turn")
		check(clip.is_playing(), "video continues through the curl")
		var copy = entry.duplicate()
		copy.sources = []
		detail.bind_entry(copy)
		check(not clip.is_playing() and clip.stream == null, "release previous video")
		check(detail.get_node("%NoSources").visible and detail.get_node("%Sources").get_child_count() == 0, "no stale references")
		detail.turn_page()
		figure.get_node("Play").pressed.emit()
		book.request_back()
		check(not clip.is_playing() and clip.stream == null, "stop video on back")
		check(not book.get_node("%Leaf").visible, "cancel turn on back")
		check(card.has_focus(), "restore focus")
		await process_frame
		await process_frame
	book.request_back()
	check(not book.visible and controls.visible, "close")
	host.queue_free()
	await process_frame
	var tutorial = load("res://content/cases/hot_work/hirac_tutorial.tscn").instantiate()
	root.add_child(tutorial)
	await process_frame
	var camera_layer = tutorial.get_node("CameraLayer")
	var opener = tutorial.get_node("HUD/MobileControls/OpenBook")
	var exits := [0]
	tutorial.preview_closed.connect(func(): exits[0] += 1)
	opener.pressed.emit()
	check(not camera_layer.visible, "camera hidden")
	camera_layer.worksheet_requested.emit(opener)
	check(not tutorial.get_node("WorksheetLayer/HiracWorksheet").visible, "worksheet blocked")
	tutorial.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(exits[0] == 0 and not tutorial._controls.book_is_open, "Back closes only the book in the tutorial")
	check(camera_layer.visible and opener.has_focus(), "restore HUD")
	camera_layer.hide()
	opener.pressed.emit()
	tutorial.get_node("HUD/BookLayer/HazardBook").close_book()
	check(not camera_layer.visible, "respect hidden camera")
	tutorial.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(exits[0] == 1, "normal tutorial Back resumes")
	tutorial.queue_free()
	await process_frame
	await check_layout(Vector2i(512, 320))
	await check_layout(Vector2i(640, 360))
	await check_layout(Vector2i(844, 390))
	await check_layout(Vector2i(800, 360))
	print("Book failures: ", failures)
	quit(int(failures > 0))


func click_center(viewport: SubViewport, button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		viewport.push_input(event, true)
		await process_frame


func check_tutorial_buttons(view_size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = view_size
	viewport.world_3d = World3D.new()
	root.add_child(viewport)
	var scene = load("res://content/cases/hot_work/hirac_tutorial.tscn").instantiate()
	viewport.add_child(scene)
	await process_frame
	await process_frame
	var opener: Button = scene.get_node("HUD/MobileControls/OpenBook")
	var submit: Button = scene.get_node("CameraLayer/SubmitAssessment")
	var book = scene.get_node("HUD/BookLayer/HazardBook")
	var assessment = scene.get_node("WorksheetLayer/AssessmentPanel")
	check(opener.get_global_rect().end.x < submit.get_global_rect().position.x, "book left of Submit at " + str(view_size))
	await click_center(viewport, opener)
	check(book.is_visible_in_tree() and not assessment.visible, "tap opens only the book at " + str(view_size))
	if book.visible:
		await click_center(viewport, book.get_node("%CloseButton"))
		check(opener.is_visible_in_tree() and submit.is_visible_in_tree(), "HUD restored after close")
		await click_center(viewport, submit)
		check(assessment.is_visible_in_tree() and not book.visible, "Submit opens only the assessment")
	viewport.queue_free()
	await process_frame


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
	check(book.get_node("%Tabs").is_visible_in_tree(), "persistent bookmarks")
	check(book.get_node("%Tabs").size.x == 48, "compact icons")
	var panel = book.get_node("%BookPanel").get_global_rect()
	var header = book.get_node("%Filters").get_global_rect()
	check(header.position.y >= panel.position.y + panel.size.y * 0.026 + 5, "header inset")
	book.get_node("%IndexNext").pressed.emit()
	book.turn.pause()
	book.turn.custom_step(0.12)
	check(book.get_node("%Leaf").get_global_rect().encloses(panel), "curl spans paper edges")
	check(book.get_node("%Filters").get_global_rect().size.x < header.size.x, "header moves with paper")
	book.filter_entries("", "")
	check(book.get_node("%Filters").get_global_rect() == header, "cancel restores header")
	for i in book.pages.size():
		book.show_page(i)
		await process_frame
		await process_frame
		for card in book.pages[i]:
			check(book.get_node("%Rows").get_global_rect().encloses(card.get_global_rect()), "whole row " + str(card.name) + str(view_size))
	var detail = book.get_node("%Detail")
	for i in book.pages.size():
		book.show_page(i)
		for card in book.pages[i]:
			card.pressed.emit()
			await process_frame
			await process_frame
			var figure = detail.get_node("%Figure").get_global_rect()
			var gap = detail.get_node("%HazardName").global_position.y - detail.get_node("%Figure/Image").get_global_rect().end.y
			check(gap >= 5 and gap <= 9, "image gap " + str(gap) + str(card.name))
			check(detail.get_node("%LeftPage").get_global_rect().encloses(detail.get_node("%Caption").get_global_rect()), "caption fits " + str(card.name) + str(view_size))
			detail._set_page(true)
			await process_frame
			await process_frame
			check(figure == detail.get_node("%Figure").get_global_rect(), "stationary figure " + str(card.name) + str(view_size))
			check(book.size.x <= view_size.x and book.size.y <= view_size.y, "long detail fits " + str(card.name) + str(view_size))
			book.request_back()
	book.show_page(0)
	book.get_node("%ActivityGrid").get_child(0).pressed.emit()
	await process_frame
	await process_frame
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
