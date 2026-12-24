extends SceneTree

const Store = preload("res://systems/attempts/hirac_checkpoint_store.gd")
const Sync = preload("res://systems/sync/hirac_attempt_sync.gd")
const BASELINE = "11111111-1111-4111-8111-111111111111"

class Transport extends Node:
	var account_scope := "draft-learner"
	var authority := 1
	var revision := 0
	var draft: Variant
	var saves := 0
	func cache_scope() -> String: return account_scope
	func api(path: String, method: int, body: Dictionary) -> Dictionary:
		if path == "attempts/hirac/setup" and method == HTTPClient.METHOD_POST:
			if authority > 1 and body.get("recoverRevision") != revision:
				return {"status":409, "data":{"code":"device_transfer_required","revision":revision}}
			return {"status":200, "data":{"revision":revision, "authorityRevision":authority, "baselineId":BASELINE,"independent":draft,"guided":null}}
		if path == "attempts/hirac/draft" and method == HTTPClient.METHOD_PUT and body.revision == revision and body.authorityRevision == authority:
			saves += 1
			revision += 1
			draft = body.checkpoint.duplicate(true)
			return {"status":200, "data":{"revision":revision}}
		return {"status":409, "data":{"code":"revision_conflict"}}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var store := Store.new()
	store.path = "user://draft-sync-%s.sqlite" % Time.get_ticks_usec()
	var client := Transport.new()
	root.add_child(client)
	var sync := Sync.new()
	if not sync.has_method("setup_height"):
		push_error("Missing device setup")
		quit(1)
		return
	var account_scope := client.account_scope
	var setup: Dictionary = await sync.call("setup_height", client, store)
	var checkpoint := {"clientAttemptId":BASELINE,"stage":"initial","identified":["edge_bay"]}
	if setup.get("baselineId") != BASELINE or not store.call("save_height_draft",account_scope,"independent",checkpoint):
		quit(1)
		return
	var reopened := Store.new()
	reopened.path = store.path
	await Sync.new().flush(client, reopened)
	await sync.flush(client, reopened)
	if client.saves != 1 or client.draft != checkpoint:
		quit(1)
		return
	client.authority = 2
	var conflict: Dictionary = await sync.call("setup_height",client,reopened)
	if conflict.get("code") != "device_transfer_required":
		quit(1)
		return
	var recovered: Dictionary = await sync.call("setup_height",client,reopened,client.revision)
	if recovered.get("independent") != checkpoint or not reopened.call("height_slot","other").is_empty():
		quit(1)
		return
	var upload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/hirac_work_at_height_proposed.json"))
	if reopened.finalize_height(account_scope, upload) or reopened.list_checkpoints(account_scope, "work_at_height").size() != 0:
		push_error("stale authority must roll back both checkpoint and outbox")
		quit(1)
		return
	upload.authorityRevision = 2
	if not reopened.finalize_height(account_scope, upload) or reopened.height_slot(account_scope).independent != null:
		push_error("completion closes the active draft atomically")
		quit(1)
		return
	DirAccess.remove_absolute(store.path)
	client.queue_free()
	print("Draft restart, device transfer and isolation passed")
	quit()
