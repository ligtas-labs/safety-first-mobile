extends HBoxContainer

const Row = preload("res://ui/hazard_book/source_row.tscn")
signal turn_requested(forward: bool, change: Callable)
signal back_requested
signal next_requested
signal close_requested

var turning := false

func _ready() -> void:
	%LeftPage.resized.connect(_fit_figure)
	%HazardName.minimum_size_changed.connect(_fit_figure)
	%Caption.minimum_size_changed.connect(_fit_figure)
	%BackButton.pressed.connect(back_requested.emit)
	%NextHazard.pressed.connect(next_requested.emit)
	%DetailClose.pressed.connect(close_requested.emit)
	%Turn.pressed.connect(turn_page)

func _fit_figure() -> void:
	# Keep spare space below the caption, including when long titles wrap.
	var available: float = %LeftPage.size.y - %Left.get_theme_constant("separation") * (%Left.get_child_count() - 1)
	for item in [%BackButton, %HazardName, %Caption]:
		available -= item.get_combined_minimum_size().y
	%Figure.custom_minimum_size.y = maxf(56, floorf(minf(available, %LeftPage.size.x / %Figure.ratio)))

func reset_pages() -> void:
	_set_page(false)

func _set_page(second: bool) -> void:
	%Overview.visible = not second
	%Guidance.visible = second
	%Folio.text = "2 / 2" if second else "1 / 2"
	%Turn.text = "‹  Previous page" if second else "Next page  ›"
	%Reading.scroll_vertical = 0

func turn_page() -> void:
	var forward: bool = %Overview.visible
	turn_requested.emit(forward, _set_page.bind(forward))

func show_navigation(at_end: bool) -> void:
	%NextHazard.disabled = at_end
	if at_end and %NextHazard.has_focus():
		%BackButton.grab_focus()

func focus_back() -> void:
	%BackButton.grab_focus()

func bind_entry(entry: Dictionary) -> void:
	%HazardName.text = entry.name
	%Caption.text = "%s  ·  %s" % [entry.type, entry.task]
	%Figure.bind_entry(entry)
	reset_pages()
	%Description.text = entry.description
	%People.text = entry.people
	%Harm.text = entry.harm
	%ControlText.text = entry.control
	for old in %Sources.get_children():
		%Sources.remove_child(old)
		old.queue_free()
	%NoSources.visible = entry.sources.is_empty()
	for source in entry.sources:
		var row := Row.instantiate()
		%Sources.add_child(row)
		var lines := PackedStringArray([source.title])
		for field in ["organization", "year", "locator"]:
			if source.has(field):
				lines.append(str(source[field]))
		row.get_node("Citation").text = "\n".join(lines)
		var link: Button = row.get_node("Link")
		var url: String = source.get("url", "")
		link.visible = url.begins_with("https://drive.google.com/file/d/")
		if link.visible:
			link.pressed.connect(_open_source.bind(url, link))

func _open_source(url: String, link: Button) -> void:
	if turning:
		return
	if OS.shell_open(url) != OK:
		link.text = "Could not open · Retry"
