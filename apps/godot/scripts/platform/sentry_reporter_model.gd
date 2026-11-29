class_name SentryReporterModel
extends RefCounted
## Pure helpers for the Sentry HTTP reporter (sentry_reporter.gd): DSN parsing, the event and the envelope body. No engine
## state, no I/O and no clock: the caller passes the time and the ids, so GUT can test every rule without a scene.
## Reports carry no user: no `user`, no account id, no typed text. Only the error text, its script location and the tags.

const CLIENT := "revolt-godot/0.1.0"
const SDK_NAME := "revolt.godot"
const SDK_VERSION := "0.1.0"
const LOGGER := "revolt.godot"
## Godot's Logger.ERROR_TYPE_* values (script and engine errors only; warnings and prints are never sent).
const ERROR_TYPE_ERROR := 0
const ERROR_TYPE_SCRIPT := 2
## Caps per session: each distinct error location is sent once, and no more than this many in all.
const MAX_EVENTS_PER_SESSION := 50
const MAX_QUEUE := 20

## Splits `https://PUBLICKEY@HOST[:PORT]/PROJECTID` (a trailing slash is allowed). `valid` is false for anything else.
static func parse_dsn(dsn: String) -> Dictionary:
	var empty := {"valid": false, "scheme": "", "key": "", "host": "", "project_id": ""}
	var s := dsn.strip_edges()
	var sep := s.find("://")
	if sep <= 0:
		return empty
	var scheme := s.substr(0, sep)
	if scheme != "https" and scheme != "http":
		return empty
	var rest := s.substr(sep + 3)
	var at := rest.find("@")
	if at <= 0:
		return empty
	var key := rest.substr(0, at)
	var after := rest.substr(at + 1).trim_suffix("/")
	var slash := after.rfind("/")
	if slash <= 0:
		return empty
	var host := after.substr(0, slash)
	var project_id := after.substr(slash + 1)
	if key.contains("/") or key.contains(" ") or host.contains(" ") or host.contains("/"):
		return empty
	if not project_id.is_valid_int():
		return empty
	return {"valid": true, "scheme": scheme, "key": key, "host": host, "project_id": project_id}

## The envelope endpoint for a parsed DSN.
static func endpoint(info: Dictionary) -> String:
	return "%s://%s/api/%s/envelope/" % [String(info.scheme), String(info.host), String(info.project_id)]

static func auth_header(key: String) -> String:
	return "Sentry sentry_version=7, sentry_key=%s, sentry_client=%s" % [key, CLIENT]

## Whether anything would be sent: the player agreed, the build has a valid DSN, the game is not headless (tests, CI), and
## the official Sentry SDK is not installed (it reports on its own; two reporters would send every error twice).
static func should_start(consented: bool, dsn: String, headless: bool, sdk_present: bool) -> bool:
	return consented and not headless and not sdk_present and bool(parse_dsn(dsn).valid)

static func reportable(error_type: int) -> bool:
	return error_type == ERROR_TYPE_ERROR or error_type == ERROR_TYPE_SCRIPT

static func dedupe_key(file: String, function: String, line: int) -> String:
	return "%s:%s:%d" % [file, function, line]

static func can_capture(distinct_sent: int, already_sent: bool) -> bool:
	return not already_sent and distinct_sent < MAX_EVENTS_PER_SESSION

## The event payload. `args` keys: event_id, timestamp (unix seconds), message, error_type, function, file, line,
## release, environment, platform.
static func event(args: Dictionary) -> Dictionary:
	var error_type := int(args.error_type)
	var type_name := "SCRIPT_ERROR" if error_type == ERROR_TYPE_SCRIPT else "ERROR"
	var frame := {"filename": String(args.file), "function": String(args.function), "lineno": int(args.line), "in_app": true}
	return {
		"event_id": String(args.event_id),
		"timestamp": float(args.timestamp),
		"level": "error",
		"logger": LOGGER,
		"platform": "native",
		"release": String(args.release),
		"environment": String(args.environment),
		"message": {"formatted": String(args.message)},
		"exception": {"values": [{"type": type_name, "value": String(args.message), "stacktrace": {"frames": [frame]}}]},
		"tags": {"service": "client", "platform": String(args.platform)},
		"sdk": {"name": SDK_NAME, "version": SDK_VERSION},
	}

## An ISO 8601 UTC time for the envelope header.
static func iso_utc(unix_seconds: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(unix_seconds)) + "Z"

## The envelope body: a header line, then one item (header line and the event JSON), each line ended by a newline.
static func envelope(dsn: String, event_id: String, sent_at: float, event_payload: Dictionary) -> String:
	var header := {"event_id": event_id, "sent_at": iso_utc(sent_at), "dsn": dsn}
	var item := {"type": "event", "content_type": "application/json"}
	return "%s\n%s\n%s\n" % [JSON.stringify(header), JSON.stringify(item), JSON.stringify(event_payload)]
