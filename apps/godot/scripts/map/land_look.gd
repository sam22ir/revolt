class_name LandLook
extends RefCounted
## Which land of the world the map shows, and what is its own: its pictures (art/world/<land>, art/map/<piece>_<land>), its sea and its
## small map's colours. The country's first land has no folder of its own. Every land is planted by the same plan (LandPlan): a field is
## wheat in one, rice in another and cane in the third.

const FIRST := "algeria"
## The lands that are islands of green: sea on every side, no desert and no dry south.
const ISLANDS: Array = ["vietnam", "island"]
## The colours of the small map (MapPicture), for a land that has its own.
const PICTURE := {
	"vietnam": {"sand": Color("b6b45c"), "steppe": Color("9fae50"), "meadow": Color("7fa045"), "hill": Color("7f9a4c"), "wood": Color("4c7238"), "rock": Color("84857a"), "peak": Color("d2cfc0")},
	"island": {"sand": Color("e0cf94"), "steppe": Color("bdb95e"), "meadow": Color("95ad4c"), "hill": Color("93a552"), "wood": Color("5f8240"), "rock": Color("a08f72"), "peak": Color("e2d6bb")},
}

## The land shown now.
static var current := FIRST

## The land a map of the server belongs to: `vietnam-1` is a map of `vietnam`.
static func of_map(map: String) -> String:
	var name := map.trim_prefix("preview-")
	var cut := name.rfind("-")
	return name.left(cut) if cut > 0 else FIRST

static func is_island(land: String) -> bool:
	return land in ISLANDS

## The folder of a land's grounds, rock and props, and the list of its props.
static func dir(land: String) -> String:
	return "res://art/world/" if land == FIRST else "res://art/world/%s/" % land

static func props_data(land: String) -> String:
	return "res://data/world-art.json" if land == FIRST else "res://data/world-art-%s.json" % land

## The small map's colour for `part`, or `otherwise`.
static func tone(land: String, part: String, otherwise: Color) -> Color:
	return (PICTURE.get(land, {}) as Dictionary).get(part, otherwise)

static func title(land: String) -> String:
	return Loc.t("background.%s.name" % land)
