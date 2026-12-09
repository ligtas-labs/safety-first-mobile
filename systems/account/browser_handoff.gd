extends RefCounted

# One browser round trip belongs to one running app instance. A restart or a
# second sign-in discards the old verifier; onboarding can start again.
var _state := ""
var _verifier := ""

func begin() -> Dictionary:
	var crypto := Crypto.new()
	_state = _base64url(crypto.generate_random_bytes(32))
	_verifier = _base64url(crypto.generate_random_bytes(32))
	return {
		"state": _state,
		"code_challenge": _base64url(_verifier.sha256_buffer()),
		"code_challenge_method": "S256",
	}

func exchange(state: String, code: String) -> Dictionary:
	if _state.is_empty() or state != _state or code.is_empty():
		return {}
	var request := {"code": code, "code_verifier": _verifier}
	cancel()
	return request

func cancel() -> void:
	_state = ""
	_verifier = ""

func _base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=")
