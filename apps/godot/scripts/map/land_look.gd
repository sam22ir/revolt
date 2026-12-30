class_name LandLook
extends RefCounted
## The lands of the one world map (rules: src/lands.ts): every region belongs to one, so they meet along region borders like patches of a
## quilt. What is a land's own: its grounds and rock (slices of art/world/grounds.webp and cliff.webp), what grows there (WorldArt), its
## villages, fields and camps (art/map/<piece>_<land>) and the names of its regions.

const FIRST := "algeria"
## In the order their pictures are stacked (tools/pack_lands.py) and the ground shader counts them.
const IDS: Array[String] = ["algeria", "vietnam", "island"]
## The colours of the small map (MapPicture), for a land that has its own.
const PICTURE := {
	"vietnam": {"sand": Color("b6b45c"), "steppe": Color("9fae50"), "meadow": Color("7fa045"), "hill": Color("7f9a4c"), "wood": Color("4c7238"), "rock": Color("84857a"), "peak": Color("d2cfc0")},
	"island": {"sand": Color("e0cf94"), "steppe": Color("bdb95e"), "meadow": Color("95ad4c"), "hill": Color("93a552"), "wood": Color("5f8240"), "rock": Color("a08f72"), "peak": Color("e2d6bb")},
}

## The regions of the map shown now, per tile, and its size (WorldMap.build).
static var _regions := PackedInt32Array()
static var _size := 0

static func set_map(size: int, regions: PackedInt32Array) -> void:
	_size = size
	_regions = regions

## The land a region belongs to. A small map (tests, the frontier) has regions of the first land only.
static func of_region(id: int) -> String:
	var lands: Array = Balance.data()["lands"]["regions"]
	return String(lands[id]) if id >= 0 and id < lands.size() else FIRST

## The land a tile of the map shown now lies in; past its edges, that of the nearest tile.
static func at(x: int, y: int) -> String:
	if _size == 0 or _regions.size() != _size * _size:
		return FIRST
	return FIRST if _size < WHOLE else of_region(_regions[clampi(y, 0, _size - 1) * _size + clampi(x, 0, _size - 1)])

## The land something of the snapshot stands in.
static func under(it: Dictionary) -> String:
	return at(int(it.get("x", 0)), int(it.get("y", 0)))

## The land a camp looks like: the one its player comes from, which the server says when it stands in another.
static func of_camp(it: Dictionary) -> String:
	return String(it["home"]) if String(it.get("home", "")) != "" else under(it)

## A map at least this wide has the three lands (rules: MAP_SIZE).
const WHOLE := 192

## The lands of all tiles, as their numbers in IDS.
static func grid(size: int, regions: PackedInt32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size * size)
	if size < WHOLE:
		return out
	var of := PackedByteArray()
	for id in 36:
		of.append(IDS.find(of_region(id)))
	for i in out.size():
		out[i] = of[regions[i]]
	return out

## The small map's colour for `part`, or `otherwise`.
static func tone(land: String, part: String, otherwise: Color) -> Color:
	return (PICTURE.get(land, {}) as Dictionary).get(part, otherwise)

static func title(land: String) -> String:
	return Loc.t("background.%s.name" % land)
