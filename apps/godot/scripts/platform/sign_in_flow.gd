class_name SignInFlow
extends RefCounted
## Signing in with a Google token on the first screen: a guest account for this device, then the link (the server answers with the
## Google account's own base if it has one). On a flaky network it asks again by itself, as the guest's start does (main._retry_start),
## but only TRIES times: the buttons wait meanwhile, and the player must get them back.

const TRIES := 5

var _api: Object
var _session: Object
## Called before each new try with the number of tries so far; awaited.
var _wait: Callable

func _init(api: Object, session: Object, wait: Callable) -> void:
	_api = api
	_session = session
	_wait = wait

## {ok: true, switched} or {ok: false, reason}, as Session.link_google. `land` is where a new player starts ("" when none was asked).
func run(id_token: String, land := "") -> Dictionary:
	var last := {"ok": false, "reason": "unreachable"}
	var lost := false
	for attempt: int in TRIES:
		if attempt > 0:
			await _wait.call(attempt - 1)
		var guest: Dictionary = await _api.ensure_session(land)
		if not guest["ok"]:
			if not SessionPolicy.is_transient(int(guest["status"])):
				return {"ok": false, "reason": "error"}
			last = {"ok": false, "reason": "unreachable"}
			continue
		_session.apply(guest["data"])
		last = await _session.link_google(id_token)
		if last["ok"]:
			return last
		if last["reason"] == "unreachable":
			lost = true
		elif last["reason"] == "invalid" and lost:
			# The lost answer may have been a yes, which ended this device's old session: a fresh session settles it.
			lost = false
		else:
			return last
	return last
