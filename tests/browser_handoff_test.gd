extends SceneTree

func _initialize() -> void:
	var implementation = load("res://systems/account/browser_handoff.gd")
	if implementation == null:
		quit(1)
		return
	var flow = implementation.new()
	var first: Dictionary = flow.begin()
	var second: Dictionary = flow.begin()
	if first.state == second.state or second.code_challenge.length() != 43:
		quit(1)
		return
	if not flow.exchange(first.state, "stale").is_empty():
		quit(1)
		return
	var exchange: Dictionary = flow.exchange(second.state, "once")
	if exchange.get("code", "") != "once":
		quit(1)
		return
	var expected := Marshalls.raw_to_base64(str(exchange.code_verifier).sha256_buffer())
	if expected.replace("+", "-").replace("/", "_").trim_suffix("=") != second.code_challenge:
		quit(1)
		return
	if not flow.exchange(second.state, "once").is_empty():
		quit(1)
		return
	var canceled: Dictionary = flow.begin()
	flow.cancel()
	quit(0 if flow.exchange(canceled.state, "late").is_empty() else 1)
