class_name SentryLogSink
extends Logger
## Receives Godot's error stream (OS.add_logger) and forwards script and engine errors to SentryReporter. Logger calls
## come from any thread, so this only forwards: the reporter takes the error on the main thread (call_deferred). Warnings
## and prints are never forwarded.

var _target: Object = null

func _init(target: Object) -> void:
	_target = target

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if not is_instance_valid(_target) or not SentryReporterModel.reportable(error_type):
		return
	var message := rationale if rationale != "" else code
	_target.call_deferred("capture_error", function, file, line, message, error_type)

func _log_message(_message: String, _error: bool) -> void:
	pass
