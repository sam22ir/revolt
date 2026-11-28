class_name EraSeen
extends RefCounted
## Remembers, on this device, which jump's cards were already shown (EraNoticeModel.seen_key), so each opens by itself once.
## `card` is "seen" for the notice before the jump and "welcomed" for the welcome after it.

const PATH := "user://era.cfg"

static func load_seen(card := "seen") -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return ""
	return String(cfg.get_value("notice", card, ""))

static func save_seen(key: String, card := "seen") -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("notice", card, key)
	cfg.save(PATH)
