extends HBoxContainer

const Row = preload("res://ui/hazard_book/source_row.tscn")
const TURN_SECONDS := 0.34

var _turn: Tween

func _ready() -> void:
	%Turn.pressed.connect(turn_page)

func reset_pages() -> void:
	if _turn and _turn.is_valid():
		_turn.kill()
	%Leaf.hide()
	_set_page(false)

func _set_page(second: bool) -> void:
	%Overview.visible = not second
	%Guidance.visible = second
	%Folio.text = "2 / 2" if second else "1 / 2"
	%Turn.text = "‹  Previous page" if second else "Next page  ›"
	%Reading.scroll_vertical = 0

func turn_page() -> void:
	if _turn and _turn.is_valid():
		return
	var forward: bool = %Overview.visible
	var start := 0.0 if forward else 1.0
	%Leaf.material.set_shader_parameter("progress", start)
	%Leaf.show()
	_turn = create_tween()
	_turn.tween_property(%Leaf.material, "shader_parameter/progress", 0.5, TURN_SECONDS / 2)
	_turn.tween_callback(_set_page.bind(forward))
	_turn.tween_property(%Leaf.material, "shader_parameter/progress", 1.0 - start, TURN_SECONDS / 2)
	_turn.tween_callback(%Leaf.hide)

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
	if %Leaf.visible:
		return
	if OS.shell_open(url) != OK:
		link.text = "Could not open · Retry"
