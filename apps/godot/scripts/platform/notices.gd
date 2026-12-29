class_name Notices
extends RefCounted
## The phone's notifications through the RevoltNotices plugin (android-plugin/google-signin, one library for both plugins). The list of what is
## to come (NoticeModel) is handed over when the game goes to the background and taken back when it returns. Without the plugin (desktop, web,
## tests, an older APK) nothing is offered and nothing happens. The player's choice is kept on the device, on until they turn it off; Android's
## own question comes once, the first time something is running that is worth being told about.

const SINGLETON := "RevoltNotices"
const FILE := "user://settings.cfg"
## A job at least this long is what the question waits for: its use is plain then.
const ASK_FROM_MS := 5 * 60_000

var _plugin: Object = null
var _file := FILE

func _init(plugin: Object = null, file := FILE) -> void:
	_file = file
	_plugin = plugin
	if _plugin == null and Engine.has_singleton(SINGLETON):
		_plugin = Engine.get_singleton(SINGLETON)

func available() -> bool:
	return _plugin != null

func _read(key: String, fallback: bool) -> bool:
	var cfg := ConfigFile.new()
	return bool(cfg.get_value("notices", key, fallback)) if cfg.load(_file) == OK else fallback

func _write(key: String, value: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_file)
	cfg.set_value("notices", key, value)
	cfg.save(_file)

func is_on() -> bool:
	return _read("on", true)

## Whether the phone itself allows them.
func is_allowed() -> bool:
	return available() and bool(_plugin.call("isAllowed"))

## The switch in Settings. Turning it on asks Android when it has not allowed them yet.
func set_on(on: bool) -> void:
	_write("on", on)
	if not available():
		return
	if not on:
		_plugin.call("cancelAll")
	elif not is_allowed():
		_plugin.call("askPermission")

## Android's question, once ever by itself, when `upgrades` hold a job long enough to leave for.
func ask_when_useful(upgrades: Array, now_ms: int) -> void:
	if not available() or not is_on() or _read("asked", false):
		return
	if upgrades.any(func(j: Dictionary) -> bool: return int(j["endsAt"]) - now_ms >= ASK_FROM_MS):
		_write("asked", true)
		if not is_allowed():
			_plugin.call("askPermission")

## The game goes to the background: this is what the phone tells from now on.
func leave(planned: Array, background: String) -> void:
	if available() and is_on():
		_plugin.call("plan", Loc.t("notice.channel"), JSON.stringify(planned.map(func(n: Dictionary) -> Dictionary: return NoticeModel.worded(n, background))))

func back() -> void:
	if available():
		_plugin.call("cancelAll")
