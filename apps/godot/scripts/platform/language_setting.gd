class_name LanguageSetting
extends RefCounted
## The language the player picked in Settings, kept on this device in the same user:// file as the privacy choice
## (section `language`, key `locale`). Missing or unsupported values fall back to the default (`en`), as before the choice
## was saved. Pure apart from the file: the caller applies the returned code to TranslationServer.

const FILE := "user://settings.cfg"
const SECTION := "language"
const KEY := "locale"
const LANGS: Array[String] = ["en", "ar", "fr"]
const DEFAULT := "en"

static func is_supported(lang: Variant) -> bool:
	return lang is String and LANGS.has(lang)

## The saved language, or DEFAULT when nothing valid is saved (no file, no key, or an unsupported code).
static func load_locale(path := FILE) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return DEFAULT
	var value: Variant = cfg.get_value(SECTION, KEY, DEFAULT)
	return value if is_supported(value) else DEFAULT

## Saves a supported language. An unsupported code is refused and nothing is written; returns whether it was saved.
static func save_locale(lang: String, path := FILE) -> bool:
	if not is_supported(lang):
		return false
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, KEY, lang)
	return cfg.save(path) == OK
