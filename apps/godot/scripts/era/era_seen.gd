class_name EraSeen
extends RefCounted
## Remembers, on this device, which jump's notice card was already shown (EraNoticeModel.seen_key), so it opens by itself once.

const PATH := "user://era.cfg"

static func load_seen() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return ""
	return String(cfg.get_value("notice", "seen", ""))

static func save_seen(key: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("notice", "seen", key)
	cfg.save(PATH)
