class_name HudIcon
extends TextureRect
## One icon of the HUD set (art/icons/*.svg): full-colour illustrations on a 256 px grid, drawn by tools/icons/build_icons.py.
## They carry their own colours, so nothing tints them; `set_dimmed` darkens one (an idle or muted icon).

const DIR := "res://art/icons/"
const NAMES: Array[String] = ["food", "materiel", "funds", "support", "heroes", "alliance", "reports", "map", "base", "builders", "marches", "avatar", "back", "chevron", "upgrade", "info", "train", "settings", "power", "hammer", "wounded", "clock", "lock", "storage",
	"troop_infantry", "music", "effects", "language", "help",
	"link", "victory", "defeat", "gone", "npc_patrol", "npc_convoy", "npc_outpost", "npc_fortified_line",
	"chat", "hourglass", "offline", "search", "hero_mountain_guide", "hero_dock_foreman", "hero_iron_quartermaster", "hero_hill_commander", "hero_trail_scout",
	"hero_field_medic", "hero_porter_chief", "hero_column_commander"]

## The modern era's painted icons (art/icons_modern/*.webp, cut by tools/icons/cut_modern_icons.py), by the camp icon they replace.
## water, fuel and bag are there too, for the modern resources and the bag screen to come.
const MODERN_DIR := "res://art/icons_modern/"
const MODERN := {"food": "wheat", "materiel": "crates", "support": "population", "heroes": "heroes", "map": "map", "hammer": "build",
	"builders": "build", "train": "army"}

## Icons drawn with another one until their own art exists: the modern era's snipers and tanks (docs/era-plan.md, batch A).
const STAND_IN := {"troop_sniper": "troop_infantry", "troop_tank": "troop_infantry"}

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
	var path := path_of(name_id)
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

## The file an icon is drawn from: the modern one while the HUD wears the modern kit (HudTheme.use_era), else the camp's.
static func path_of(name_id: String) -> String:
	name_id = String(STAND_IN.get(name_id, name_id))
	if HudTheme.KIT == HudTheme.KIT_MODERN and MODERN.has(name_id):
		return MODERN_DIR + String(MODERN[name_id]) + ".webp"
	return DIR + name_id + ".svg"
