class_name Api
extends Node
## HTTP client for the game server. Intents go out, server state comes back; the client never decides.
## Every call returns {"ok": bool, "status": int, "data": Variant}. status 0 means the request never completed.

const DEFAULT_BASE_URL := "http://localhost:8787"
## The deployed server (docs/deploy.md), which a phone build talks to.
const LIVE_BASE_URL := "https://revolt-server.nafaa-store.workers.dev"
const TIMEOUT_S := 20.0
const SESSION_FILE := "user://session.cfg"

var base_url: String = DEFAULT_BASE_URL
var token: String = ""
## The last request that failed: {result: HTTPRequest.Result, status: HTTP status}, shown under the "could not reach" message.
var last_failure := {"result": 0, "status": 0}

## A phone build talks to the deployed server. On web the server address can be given as `?api=http://host:port` (used by the dev
## previews); otherwise a page on this machine talks to the local dev server, and any other page to the server it came from (the
## Worker serves the web build and the API from one address).
static func resolve_base_url() -> String:
	if OS.has_feature("mobile"):
		return LIVE_BASE_URL
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('api')")
		if q is String and q != "":
			return q
		return web_base_url(str(JavaScriptBridge.eval("window.location.origin")), str(JavaScriptBridge.eval("window.location.hostname")))
	return DEFAULT_BASE_URL

static func web_base_url(origin: String, hostname: String) -> String:
	return DEFAULT_BASE_URL if hostname in ["localhost", "127.0.0.1", "[::1]"] or not origin.begins_with("http") else origin

## Connections kept open to the server (HttpLine): as many as run at once, LINES at most.
const LINES := 3
var _lines: Array[HttpLine] = []
var _lines_to := ""

func request_json(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	var headers: PackedStringArray = ["content-type: application/json"]
	if token != "":
		headers.append("authorization: Bearer " + token)
	var payload := "" if body == null else JSON.stringify(body)
	# A browser keeps its connections open by itself, and its page has no threads.
	var done: Dictionary
	if OS.has_feature("web"):
		done = await _through_page(method, path, headers, payload)
	else:
		done = await _through_line(method, path, headers, payload)
	var status := int(done["status"])
	var text := (done["body"] as PackedByteArray).get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	var ok := int(done["result"]) == HTTPRequest.RESULT_SUCCESS and status >= 200 and status < 300
	if not ok:
		last_failure = {"result": int(done["result"]), "status": status}
	return {"ok": ok, "status": status, "data": parsed}

func _through_line(method: HTTPClient.Method, path: String, headers: PackedStringArray, payload: String) -> Dictionary:
	var job := HttpLine.Job.new()
	job.method = method
	job.path = path
	job.headers = headers + PackedStringArray(["accept-encoding: gzip", "accept: application/json"])
	job.payload = payload
	# A dead connection says so in seconds instead of keeping the player waiting without a word.
	job.timeout_ms = int(TIMEOUT_S * 1000.0)
	_line().send(job)
	return await job.done

## The line for the next request: one that is free, a new one while there may be more, else the one with the least to do.
func _line() -> HttpLine:
	if _lines_to != base_url:
		_close_lines()
		_lines_to = base_url
	var best: HttpLine = null
	for l: HttpLine in _lines:
		if best == null or l.waiting < best.waiting:
			best = l
	if best == null or (best.waiting > 0 and _lines.size() < LINES):
		best = HttpLine.new(base_url)
		_lines.append(best)
	return best

func _close_lines() -> void:
	for l: HttpLine in _lines:
		l.close()
	_lines.clear()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PREDELETE:
			_close_lines()
		NOTIFICATION_APPLICATION_RESUMED:
			# While the game was away the phone may have let its connections go.
			for l: HttpLine in _lines:
				l.drop()

func _through_page(method: HTTPClient.Method, path: String, headers: PackedStringArray, payload: String) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = TIMEOUT_S
	add_child(req)
	var err := req.request(base_url + path, headers, method, payload)
	if err != OK:
		req.queue_free()
		return {"result": -int(err), "status": 0, "body": PackedByteArray()}
	var done: Array = await req.request_completed
	req.queue_free()
	return {"result": int(done[0]), "status": int(done[1]), "body": done[3]}

func get_json(path: String) -> Dictionary:
	return await request_json(HTTPClient.METHOD_GET, path)

func post_json(path: String, body: Variant = {}) -> Dictionary:
	return await request_json(HTTPClient.METHOD_POST, path, body)

## Reuses the device's saved guest token if the server still knows it, otherwise creates a guest account.
## Guest creation is rate limited per IP, so the token is kept in user:// and reused. A saved token is only
## replaced when the server rejects it (see SessionPolicy); a transient failure returns the failed result and
## keeps the token. `new_land` is where a new player chose to start ("" leaves it to the server). Returns the /v1/state (or /v1/guest) reply, or an {"ok": false} result.
func ensure_session(new_land := "") -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_FILE) == OK:
		token = String(cfg.get_value("session", "token", ""))
	var state := {"ok": false, "status": 0, "data": null}
	if token != "":
		state = await get_json("/v1/state")
	match SessionPolicy.after_state_check(token != "", state["ok"], state["status"]):
		SessionPolicy.Action.USE_STATE, SessionPolicy.Action.UNREACHABLE:
			return state
	token = ""
	var guest := await post_json("/v1/guest", {"background": new_land} if new_land != "" else {})
	if guest["ok"]:
		token = String(guest["data"]["token"])
		cfg.set_value("session", "token", token)
		cfg.save(SESSION_FILE)
	return guest

## The saved session's state, and nothing else: a token the server does not know (401) is reported, and no new account is made for it.
func resume_session() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_FILE) == OK:
		token = String(cfg.get_value("session", "token", ""))
	return await get_json("/v1/state")

## Whether this device has a saved session: a first launch, or the start after signing out, has none (the onboarding screen shows).
func has_saved_token() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(SESSION_FILE) == OK and String(cfg.get_value("session", "token", "")) != ""

## Replaces the saved token (Google sign-in on a device whose Google account already owns another base).
func save_token(new_token: String) -> void:
	token = new_token
	var cfg := ConfigFile.new()
	cfg.load(SESSION_FILE)
	cfg.set_value("session", "token", token)
	cfg.save(SESSION_FILE)

## Forgets the saved token (sign-out): the next start creates a new guest.
func forget_token() -> void:
	token = ""
	var cfg := ConfigFile.new()
	cfg.load(SESSION_FILE)
	cfg.set_value("session", "token", "")
	cfg.save(SESSION_FILE)
