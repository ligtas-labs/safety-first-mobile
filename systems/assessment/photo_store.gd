class_name PhotoStore
extends RefCounted
## Persists player-captured hazard photos under user://attempt_photos/<attempt_id>/
## so real in-game snapshots stay attached to the HIRAC worksheet across restarts.

const ROOT_DIR := "user://attempt_photos"
const MAX_WIDTH := 960
const JPG_QUALITY := 0.85


static func photo_path(attempt_id: String, stage: String, hazard_id: StringName) -> String:
	var safe_attempt := _sanitize(attempt_id)
	var safe_stage := _sanitize(stage)
	var safe_hazard := _sanitize(String(hazard_id))
	return "%s/%s/%s_%s.jpg" % [ROOT_DIR, safe_attempt, safe_stage, safe_hazard]


static func save_photo(attempt_id: String, stage: String, hazard_id: StringName, image: Image) -> String:
	if attempt_id.is_empty() or image == null or image.is_empty():
		return ""
	var out_path := photo_path(attempt_id, stage, hazard_id)
	var dir_path := out_path.get_base_dir()
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	if DirAccess.make_dir_recursive_absolute(abs_dir) != OK:
		return ""
	var copy := image.duplicate() as Image
	if copy.get_width() > MAX_WIDTH and copy.get_width() > 0:
		var scale := float(MAX_WIDTH) / float(copy.get_width())
		var new_h := maxi(1, roundi(copy.get_height() * scale))
		copy.resize(MAX_WIDTH, new_h, Image.INTERPOLATE_BILINEAR)
	# Keep the last good capture if a retake fails or storage fills mid-write.
	var target := ProjectSettings.globalize_path(out_path)
	var temporary := target + ".pending.jpg"
	var bytes := copy.save_jpg_to_buffer(JPG_QUALITY)
	if bytes.is_empty():
		return ""
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return ""
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(temporary) == bytes and DirAccess.rename_absolute(temporary, target) == OK:
		return out_path
	if FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return ""


static func load_photo(path: String) -> Texture2D:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	if image.load(path) != OK or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


static func _sanitize(value: String) -> String:
	var cleaned := value.strip_edges()
	for bad in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|", " "]:
		cleaned = cleaned.replace(bad, "_")
	return cleaned if not cleaned.is_empty() else "default"
