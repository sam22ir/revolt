class_name Loc
extends RefCounted
## Translation lookup. Keys are the dotted i18n keys from the TypeScript locales (exported to locale/*.po).
## Background-specific text overrides the shared key: `background.<id>.<key>` beats `<key>`
## (same rule as bgKeys in packages/locales/src/bg-keys.ts). `{name}` placeholders are filled from `vars`.
## Once the server has made the jump to the modern era, `modern.<key>` beats both (era plan: buildings, resources and troops
## take their modern names; the liberation background's own names belong to the first era).
## A missing key returns the key itself so it is visible on screen.

## The account's background, set by Session when the server says it; texts follow it unless a call names another.
static var background_id := ""
## The server's era (EraModel), set by Session; "modern" turns on the `modern.` names.
static var era_id := ""

static func t(key: String, vars: Dictionary = {}, background: String = "") -> String:
	if background == "":
		background = background_id
	var candidates: Array[String] = [key]
	if background != "" and not key.begins_with("background."):
		candidates.push_front("background.%s.%s" % [background, key])
	if era_id == "modern" and not key.begins_with("modern.") and not key.begins_with("background."):
		candidates.push_front("modern." + key)
	for candidate in candidates:
		var text := TranslationServer.translate(candidate)
		if text != candidate:
			return text.format(vars) if not vars.is_empty() else text
	return key
