class_name HudIcon
extends TextureRect
## One icon of the HUD set (art/icons/*.webp): painted pictures 256 px a side, cut by tools/icons/cut_icons.py.
## They carry their own colours, so nothing tints them; `set_dimmed` darkens one (an idle or muted icon).

const DIR := "res://art/icons/"
const NAMES: Array[String] = ["food", "materiel", "funds", "support", "heroes", "alliance", "reports", "map", "base", "builders", "marches", "avatar", "back", "chevron", "upgrade", "info", "train", "settings", "power", "hammer", "wounded", "clock", "lock", "storage",
	"troop_infantry", "music", "effects", "language", "help",
	"link", "trophy", "victory", "defeat", "gone", "npc_patrol", "npc_convoy", "npc_outpost", "npc_garrison", "npc_fortified_line",
	"chat", "hourglass", "offline", "search", "book", "goals", "banner", "gift", "bag",
	"troop_scout", "troop_saboteur", "troop_heavy", "troop_porters", "alarm", "neighbours", "shards", "xp", "crate",
	"ship", "season", "contest", "gear_dagger", "gear_cloak", "gear_boots", "gear_satchel", "gear_compass"]

## The painted faces (see Picture), asked for as icons in rows and chips: "hero_<id>" and "person_<who>".
const FACES := {"hero_": "heroes/", "person_": "people/"}

## The modern era's painted icons (art/icons_modern/*.webp, cut by tools/icons/cut_modern_icons.py), by the camp icon they replace.
## `water` and `fuel` have no camp icon: they are only asked for in the modern era.
const MODERN_DIR := "res://art/icons_modern/"
const MODERN := {"food": "wheat", "materiel": "crates", "support": "population", "heroes": "heroes", "map": "map", "hammer": "build",
	"builders": "build", "train": "army", "bag": "bag", "troop_tank": "army", "troop_sniper": "heroes", "troop_truck": "troop_truck", "water": "water", "fuel": "fuel"}

## Icons that exist only in the modern set (no camp icon to fall back on).
const MODERN_ONLY: Array[String] = ["water", "fuel"]

static var _cache := {}

var icon_name := ""

## `size` is in mockup px (see HudTheme).
func _init(name_id := "", size := 20.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2.ONE * HudTheme.px(size)
	set_icon(name_id)

## Half dark, for an icon with nothing to say at the moment.
func set_dimmed(dimmed: bool) -> void:
	self_modulate = Color(0.6, 0.58, 0.55) if dimmed else Color.WHITE

func set_icon(name_id: String) -> void:
	icon_name = name_id
	texture = load_texture(name_id)

static func load_texture(name_id: String) -> Texture2D:
	if name_id == "":
		return null
	var face := face_of(name_id)
	if face != "":
		return Picture.texture_of(face)
	var path := path_of(name_id)
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

## The picture behind a face's name ("heroes/line_breaker"), or "" for an icon.
static func face_of(name_id: String) -> String:
	for prefix: String in FACES:
		if name_id.begins_with(prefix):
			return Picture.of_land(FACES[prefix] + name_id.trim_prefix(prefix))
	return ""

## The file an icon is drawn from: the modern one while the HUD wears the modern kit (HudTheme.use_era), else the camp's.
static func path_of(name_id: String) -> String:
	if MODERN_ONLY.has(name_id):
		return MODERN_DIR + String(MODERN[name_id]) + ".webp"
	if HudTheme.KIT == HudTheme.KIT_MODERN and MODERN.has(name_id):
		return MODERN_DIR + String(MODERN[name_id]) + ".webp"
	if name_id.begins_with("troop_") and not NAMES.has(name_id):
		return DIR + "troop_infantry.webp" # the modern troops have no camp icon; the camp era never trains them
	return DIR + name_id + ".webp"
