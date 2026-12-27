extends SceneTree

const PhotoStore := preload("res://systems/assessment/photo_store.gd")
const MapScene := preload("res://content/cases/work_at_height/work_at_height.tscn")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _run() -> void:
	var attempt_id := "photo_test_%d" % Time.get_ticks_usec()
	# 1. Create a distinct synthetic captured frame (>960px wide to test downscale too).
	var img := Image.create(1280, 640, false, Image.FORMAT_RGB8)
	img.fill(Color(0.12, 0.72, 0.42))

	var saved_path := PhotoStore.save_photo(attempt_id, "initial", &"platform", img)
	check(not saved_path.is_empty() and FileAccess.file_exists(saved_path), "PhotoStore saves captured photo to disk")

	var loaded := PhotoStore.load_photo(saved_path)
	check(loaded != null, "PhotoStore reloads Texture2D from disk")
	if loaded != null:
		check(loaded.get_width() == PhotoStore.MAX_WIDTH and loaded.get_height() == 480, "Captured photo downscales cleanly preserving aspect")

	# 2. Verify Case 1 restores saved captured photos into the worksheet instead of preset image.
	var game = MapScene.instantiate()
	game.run = game.Generator.start(game.LEVEL, [])
	game.run.id = attempt_id
	game.run.selection = game.Generator.select_hazards(game.LEVEL, 1, 23)
	game.run.photos["initial/platform"] = saved_path
	root.add_child(game)
	await process_frame

	var restored_tex: Texture2D = null
	for hazard: Dictionary in game._attempt.initial_data.hazards:
		if hazard.hazard_id == &"platform":
			restored_tex = hazard.photos[0]
			break
	check(restored_tex != null and restored_tex is ImageTexture, "Restored hazard uses captured ImageTexture instead of preset resource")
	if restored_tex != null:
		check(restored_tex.get_width() == PhotoStore.MAX_WIDTH, "Restored ImageTexture matches saved capture dimensions")

	# 3. Verify _on_photo_captured updates run.photos with a persisted path.
	var img2 := Image.create(640, 360, false, Image.FORMAT_RGB8)
	img2.fill(Color(0.85, 0.35, 0.15))
	game._on_photo_captured(&"access", img2)
	var access_path = game.run.photos.get("initial/access", "")
	check(access_path is String and FileAccess.file_exists(access_path), "_on_photo_captured persists photo path in run.photos")

	check(game._on_photo_captured(&"access", img2), "successful retake replaces previous file")
	var blocked := ProjectSettings.globalize_path(str(access_path)) + ".pending.jpg"
	check(DirAccess.make_dir_absolute(blocked) == OK, "simulate unwritable retake")
	var before: int = game.run.events.size()
	check(not game._on_photo_captured(&"access", img), "report failed write")
	check(game.run.events.size() == before and PhotoStore.load_photo(access_path).get_width() == 640, "keep original evidence")
	DirAccess.remove_absolute(blocked)
	game.free()

	# Cleanup temporary test photos.
	for p in [saved_path, str(access_path)]:
		if not p.is_empty() and FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var test_dir := ProjectSettings.globalize_path(saved_path.get_base_dir())
	if DirAccess.dir_exists_absolute(test_dir):
		DirAccess.remove_absolute(test_dir)

	print("Photo capture store failed: ", failed)
	quit(int(failed))
