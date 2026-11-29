extends GutTest

const DSN := "https://e7efae5cd739c5ad7de3d754253300e1@o4511096219238400.ingest.de.sentry.io/4511096226119760"

func _args(overrides: Dictionary = {}) -> Dictionary:
	var args := {
		"event_id": "0123456789abcdef0123456789abcdef", "timestamp": 1790000000.5, "message": "boom",
		"error_type": SentryReporterModel.ERROR_TYPE_SCRIPT, "function": "_ready", "file": "res://scripts/x.gd", "line": 12,
		"release": "revolt@0.1.1", "environment": "release", "platform": "android",
	}
	args.merge(overrides, true)
	return args

func test_parses_a_real_dsn() -> void:
	var info := SentryReporterModel.parse_dsn(DSN)
	assert_true(info.valid)
	assert_eq(info.scheme, "https")
	assert_eq(info.key, "e7efae5cd739c5ad7de3d754253300e1")
	assert_eq(info.host, "o4511096219238400.ingest.de.sentry.io")
	assert_eq(info.project_id, "4511096226119760")
	assert_eq(SentryReporterModel.endpoint(info), "https://o4511096219238400.ingest.de.sentry.io/api/4511096226119760/envelope/")

func test_accepts_surrounding_space_and_a_trailing_slash_and_a_port() -> void:
	var info := SentryReporterModel.parse_dsn("  http://k@localhost:8000/42/  ")
	assert_true(info.valid)
	assert_eq(SentryReporterModel.endpoint(info), "http://localhost:8000/api/42/envelope/")

func test_rejects_what_is_not_a_dsn() -> void:
	for bad: String in ["", "   ", "not a dsn", "ftp://k@h/1", "https://h/1", "https://@h/1", "https://k@/1",
			"https://k@h/", "https://k@h/abc", "https://k@h", "https://k/x@h/1", "https://k@h b/1"]:
		assert_false(SentryReporterModel.parse_dsn(bad).valid, bad)

func test_auth_header_names_the_key_and_the_client() -> void:
	assert_eq(SentryReporterModel.auth_header("abc"), "Sentry sentry_version=7, sentry_key=abc, sentry_client=revolt-godot/0.1.0")

func test_should_start_needs_consent_a_dsn_a_real_display_and_no_sdk() -> void:
	assert_true(SentryReporterModel.should_start(true, DSN, false, false))
	assert_false(SentryReporterModel.should_start(false, DSN, false, false), "no consent")
	assert_false(SentryReporterModel.should_start(true, "", false, false), "no dsn")
	assert_false(SentryReporterModel.should_start(true, "junk", false, false), "bad dsn")
	assert_false(SentryReporterModel.should_start(true, DSN, true, false), "headless")
	assert_false(SentryReporterModel.should_start(true, DSN, false, true), "the official SDK reports instead")

func test_only_script_and_engine_errors_are_reportable() -> void:
	assert_true(SentryReporterModel.reportable(SentryReporterModel.ERROR_TYPE_ERROR))
	assert_true(SentryReporterModel.reportable(SentryReporterModel.ERROR_TYPE_SCRIPT))
	assert_false(SentryReporterModel.reportable(1), "warning")
	assert_false(SentryReporterModel.reportable(3), "shader")

func test_each_location_is_sent_once_and_the_session_is_capped() -> void:
	var key := SentryReporterModel.dedupe_key("res://a.gd", "f", 3)
	assert_ne(key, SentryReporterModel.dedupe_key("res://a.gd", "f", 4))
	assert_true(SentryReporterModel.can_capture(0, false))
	assert_false(SentryReporterModel.can_capture(0, true), "already sent")
	assert_false(SentryReporterModel.can_capture(SentryReporterModel.MAX_EVENTS_PER_SESSION, false), "cap reached")
	assert_true(SentryReporterModel.can_capture(SentryReporterModel.MAX_EVENTS_PER_SESSION - 1, false))

func test_event_is_tagged_for_the_client_with_release_and_platform() -> void:
	var event := SentryReporterModel.event(_args())
	assert_eq(event.tags, {"service": "client", "platform": "android"})
	assert_eq(event.release, "revolt@0.1.1")
	assert_eq(event.environment, "release")
	assert_eq(event.level, "error")
	assert_eq(event.message, {"formatted": "boom"})
	var value: Dictionary = event.exception.values[0]
	assert_eq(value.type, "SCRIPT_ERROR")
	assert_eq(value.value, "boom")
	var frame: Dictionary = value.stacktrace.frames[0]
	assert_eq(frame, {"filename": "res://scripts/x.gd", "function": "_ready", "lineno": 12, "in_app": true})

func test_event_has_no_user_or_identity_fields() -> void:
	var text := JSON.stringify(SentryReporterModel.event(_args()))
	for word: String in ["\"user\"", "guest", "token", "account", "handle", "email"]:
		assert_false(text.contains(word), word)

func test_plain_errors_are_typed_as_errors() -> void:
	var event := SentryReporterModel.event(_args({"error_type": SentryReporterModel.ERROR_TYPE_ERROR}))
	assert_eq(event.exception.values[0].type, "ERROR")

func test_envelope_is_three_json_lines_header_item_and_event() -> void:
	var event := SentryReporterModel.event(_args())
	var body := SentryReporterModel.envelope(DSN, "0123456789abcdef0123456789abcdef", 1790000000.0, event)
	assert_true(body.ends_with("\n"))
	var lines := body.strip_edges(false, true).split("\n")
	assert_eq(lines.size(), 3)
	var header: Dictionary = JSON.parse_string(lines[0])
	assert_eq(header.event_id, "0123456789abcdef0123456789abcdef")
	assert_eq(header.dsn, DSN)
	assert_true(String(header.sent_at).ends_with("Z"))
	var item: Dictionary = JSON.parse_string(lines[1])
	assert_eq(item, {"type": "event", "content_type": "application/json"})
	var payload: Dictionary = JSON.parse_string(lines[2])
	assert_eq(payload.event_id, "0123456789abcdef0123456789abcdef")
	assert_eq(payload.tags.service, "client")

func test_iso_time_is_utc() -> void:
	assert_eq(SentryReporterModel.iso_utc(0.0), "1970-01-01T00:00:00Z")
