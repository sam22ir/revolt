extends Node
## Autoload `SentryReporter`. Sends the errors Godot logs to Sentry over the HTTP envelope endpoint, with no SDK. It runs only
## when the player turned crash reports on (Privacy), the build has a DSN (CrashReporting.dsn), the official SDK is not
## installed and the game is not headless. Tags: service=client, the release, the platform. The rules are in
## SentryReporterModel; this node only does the engine work (the Logger, the HTTP request and the queue).

var _active := false
var _dsn := ""
var _key := ""
var _endpoint := ""
var _sink: SentryLogSink = null
var _http: HTTPRequest = null
var _queue: Array[String] = []
var _busy := false
var _seen: Dictionary = {}

func _ready() -> void:
	apply(Privacy.crash_reports_on())

func _exit_tree() -> void:
	_stop()

func is_active() -> bool:
	return _active

## Starts or stops reporting to match the player's choice. Safe to call again when the choice changes.
func apply(consented: bool) -> void:
	var want := SentryReporterModel.should_start(consented, CrashReporting.dsn(), _headless(), CrashReporting.sdk_present())
	if want and not _active:
		_start()
	elif not want and _active:
		_stop()

static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"

func _start() -> void:
	var info := SentryReporterModel.parse_dsn(CrashReporting.dsn())
	_dsn = CrashReporting.dsn().strip_edges()
	_key = String(info.key)
	_endpoint = SentryReporterModel.endpoint(info)
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	_sink = SentryLogSink.new(self)
	OS.add_logger(_sink)
	_active = true

func _stop() -> void:
	if _sink != null:
		OS.remove_logger(_sink)
		_sink = null
	_active = false
	_queue.clear()
	_busy = false
	if is_instance_valid(_http):
		_http.queue_free()
	_http = null

## Called by SentryLogSink on the main thread (call_deferred).
func capture_error(function: String, file: String, line: int, message: String, error_type: int) -> void:
	if not _active:
		return
	var key := SentryReporterModel.dedupe_key(file, function, line)
	if not SentryReporterModel.can_capture(_seen.size(), _seen.has(key)):
		return
	_seen[key] = true
	if _queue.size() >= SentryReporterModel.MAX_QUEUE:
		return
	var event_id := _event_id()
	var now := Time.get_unix_time_from_system()
	var payload := SentryReporterModel.event({
		"event_id": event_id, "timestamp": now, "message": message, "error_type": error_type,
		"function": function, "file": file, "line": line, "release": _release(), "environment": _environment(),
		"platform": OS.get_name().to_lower(),
	})
	_queue.append(SentryReporterModel.envelope(_dsn, event_id, now, payload))
	_pump()

func _pump() -> void:
	if _busy or not _active or _queue.is_empty():
		return
	_busy = true
	var body: String = _queue.pop_front()
	var headers := PackedStringArray(["Content-Type: application/x-sentry-envelope", "X-Sentry-Auth: " + SentryReporterModel.auth_header(_key)])
	if _http.request(_endpoint, headers, HTTPClient.METHOD_POST, body) != OK:
		_busy = false
		_pump()

func _on_request_completed(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_busy = false
	_pump()

func _release() -> String:
	return "revolt@%s" % String(ProjectSettings.get_setting("application/config/version", "0"))

func _environment() -> String:
	return "debug" if OS.is_debug_build() else "release"

static func _event_id() -> String:
	var id := ""
	for i: int in 4:
		id += "%08x" % randi()
	return id
