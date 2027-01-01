class_name LanguageSetting
extends RefCounted
## The language the player picked in Settings, kept on this device in the same user:// file as the privacy choice
## (section `language`, key `locale`). Until one is picked the game speaks the phone's own language when it can, else English. Pure apart from the file: the caller applies the returned code to TranslationServer.

const FILE := "user://settings.cfg"
const SECTION := "language"
const KEY := "locale"
const LANGS: Array[String] = ["en", "ar", "fr"]
const DEFAULT := "en"

static func is_supported(lang: Variant) -> bool:
	return lang is String and LANGS.has(lang)

## The saved language; when nothing valid is saved (no file, no key, or an unsupported code) the phone's (`phone`, as "ar" or "ar_DZ"), or DEFAULT.
static func load_locale(path := FILE, phone := OS.get_locale_language()) -> String:
	var own := phone.left(2).to_lower()
	var fallback := own if is_supported(own) else DEFAULT
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return fallback
	var value: Variant = cfg.get_value(SECTION, KEY, fallback)
	return value if is_supported(value) else fallback

## Saves a supported language. An unsupported code is refused and nothing is written; returns whether it was saved.
static func save_locale(lang: String, path := FILE) -> bool:
	if not is_supported(lang):
		return false
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, KEY, lang)
	return cfg.save(path) == OK
