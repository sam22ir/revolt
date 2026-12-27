class_name SoundSettings
extends RefCounted
## Which sounds the player wants (Settings: music, effects, voices), kept on this device in the same user:// file as the language.
## Everything is on until it is turned off.

const FILE := "user://settings.cfg"
const SECTION := "sound"
const KINDS: Array[String] = ["music", "effects", "voices"]

static func is_on(kind: String, path := FILE) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return true
	return bool(cfg.get_value(SECTION, kind, true))

static func save(kind: String, on: bool, path := FILE) -> void:
	if not KINDS.has(kind):
		return
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, kind, on)
	cfg.save(path)
