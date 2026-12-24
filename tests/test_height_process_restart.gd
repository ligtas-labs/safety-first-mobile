extends SceneTree
## Run twice with -- save <unique suffix>, then -- reopen <same suffix>.
## The test uses a separate SQLite file. It never touches account storage.
const Store = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const SCOPE := "synthetic-process"
const LEVEL := "work_at_height"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[1].is_valid_int():
		quit(2)
		return
	var store := Store.new()
	store.path = "user://height-process-" + args[1] + ".sqlite"
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/hirac_work_at_height_proposed.json"))
	var id: String = payload.clientAttemptId
	if args[0] == "save":
		if not store.finalize_height(SCOPE, payload) or not store.claim(SCOPE, LEVEL, id, false):
			quit(1)
			return
		print("Saved and claimed one offline attempt")
		# Simulate shutdown before the upload callback, without releasing the claim.
		quit()
		return
	if args[0] != "reopen":
		quit(2)
		return
	var rows := store.list_checkpoints(SCOPE, LEVEL)
	if rows.size() != 1 or not rows[0].queued or rows[0].checkpoint.upload != payload:
		quit(1)
		return
	if not store.claim(SCOPE, LEVEL, id, false) or store.claim(SCOPE, LEVEL, id, true):
		quit(1)
		return
	var grade: Dictionary = rows[0].checkpoint.assessment.duplicate(true)
	grade.status = "confirmed"
	var receipt := {"clientAttemptId":id,"attemptId":"44444444-4444-4444-8444-444444444444","assessment":grade}
	if not store.record_sync(SCOPE, LEVEL, id, "confirmed", receipt) or store.record_sync(SCOPE, LEVEL, id, "confirmed", receipt):
		quit(1)
		return
	var confirmed := store.list_checkpoints(SCOPE, LEVEL)
	if confirmed.size() != 1 or confirmed[0].status != "confirmed" or confirmed[0].queued:
		quit(1)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))
	print("Reopened one immutable attempt, reclaimed once, persisted one matching confirmation")
	quit()
