extends SceneTree

const Level = preload("res://content/cases/work_at_height/work_at_height.tres")
const Gen = preload("res://systems/hazards/hazard_generator.gd")

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var history := []
	var missing := {}
	var failed := false
	for i in 45:
		var run := Gen.start(Level, history, {}, 6)
		var s: Dictionary = run.selection
		for id in ["platform", "equipment", "activity"]:
			if not s.has(id): missing[id] = true
		if s.size() != 6 or not (s.has("edge_bay") or s.has("deck_gap")): failed = true
		if not (s.has("activity") or s.has("objects") or s.has("drop_zone")): failed = true
		history.push_front(run)
	var repo = preload("res://systems/attempts/attempt_repository.gd").new()
	repo.path = "user://field_case_%s.sqlite" % Time.get_ticks_usec()
	var completed: Dictionary = history[0].duplicate(true)
	completed.state = "complete"
	completed.completed = completed.started
	completed.events = [{"stage":"initial","decision":"Defer for review"}, {"stage":"reassessment","decision":"Proceed"}]
	completed.initial = {"identified":[], "order":[], "drafts":{}}
	completed.reassessment = completed.initial.duplicate(true)
	if not repo.open("field-fixture") or not repo.save(completed): failed = true
	var queue = preload("res://systems/attempts/hirac_checkpoint_store.gd").new()
	queue.path = repo.path
	var entries := queue.list_checkpoints("field-fixture", Level.level_id)
	if entries.size() != 1 or not entries[0].queued or entries[0].checkpoint.format != 5: failed = true
	if entries[0].checkpoint.upload.decisions.initial != "defer": failed = true
	repo.db.close_db()
	repo.db = null
	DirAccess.remove_absolute(repo.path)
	var binder = load("res://ui/gameplay/document_folder_overlay.tscn").instantiate()
	root.add_child(binder)
	if not binder.has_method("configure_case") or missing.size() != 3 or failed:
		push_error("Fixed hazards or missing case-specific files")
		quit(1)
		return
	for dims in [Vector2i(568,320), Vector2i(960,540)]:
		root.size = dims
		binder.configure_case({"selection":{"equipment":{}}, "event_id":"rain"})
		binder.open_binder(Level.documents, [], true, 1)
		await process_frame
		await process_frame
		if binder.sheet_preview.texture != Level.documents[1].attachment_texture: failed = true
		binder.configure_case({"selection":{"equipment":{}}, "event_id":"equipment"})
		binder.show_page(1)
		await process_frame
		if binder.sheet_preview.texture != Level.documents[1].reassessment_texture: failed = true
		if binder.get_node("%Copy").get_minimum_size().y > binder.get_node("%TextArea").size.y: failed = true
	binder.configure_case({"field_version":"wah_site_1","selection":{}, "event_id":"delivery","state":"initial"})
	binder.open_binder(Level.documents, [])
	if not binder.viewed_ids.is_empty(): failed = true
	if not binder.has_method("check_detail"):
		push_error("Files need an explicit evidence check")
		quit(1)
		return
	binder.check_detail("P-17")
	if not binder.viewed_ids.is_empty(): failed = true
	binder.check_detail("P-19")
	if binder.viewed_ids != ["log"]: failed = true
	print("Field rotation and folder checks ", not failed)
	quit(int(failed))
