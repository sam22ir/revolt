class_name MapArt
extends RefCounted
## The map's places, from the shared picture of them (MapSheet), rendered from the Blender models (tools/blender/world_places.py): camps, posts, villages, sites and alliance halls.
## Each picture's size, its px per world px and the px its footprint's centre is at come from data/map-art.json.

const DIR := "res://art/map/"
const DATA_PATH := "res://data/map-art.json"
## Picture px per world px, for an entry that does not say.
const SCALE := 3.0
## A picture drawn larger than it was made for: the first headquarters stands on its nine squares.
const GROWN := {"alliance_hq": 1.65}

static var _data: Dictionary = {}
## Kept, so a picture is read from disk once.
static var _textures := {}

static func _entry(name: String) -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data.get(name, {})

static func has(name: String) -> bool:
	return not _entry(name).is_empty()

static func texture(name: String) -> Texture2D:
	if MapSheet.has(MapSheet.PLACES, name):
		return MapSheet.piece(name)
	if not _textures.has(name):
		_textures[name] = load(DIR + name + ".webp")
	return _textures[name]

## Where piece `name` is drawn when its footprint's centre is at `centre`.
static func rect(name: String, centre: Vector2) -> Rect2:
	var e := _entry(name)
	var px: float = float(e.get("px", SCALE)) / float(GROWN.get(name, 1.0))
	return Rect2(centre - Vector2(e["centre"][0], e["centre"][1]) / px, Vector2(e["size"][0], e["size"][1]) / px)

## The piece a resource site shows.
static func site(kind: String, level: int, land := LandLook.FIRST) -> String:
	return era_piece("%s_%d" % [kind, clampi(level, 1, 3)], land)

## How strong a target of `level` is, for its picture: 1 (levels 1 to 5), 2 (to 10) or 3.
static func tier(level: int) -> int:
	return 1 if level <= 5 else (2 if level <= 10 else 3)

## The piece for `kind` (an NPC kind or "base"): its modern one once the camp is modern and the kind has one, else the era-1 piece, which
## for most kinds comes in three sizes by `level` (tools/blender/world_posts.py).
static func npc_piece(kind: String, level := 1) -> String:
	if CampArt.modern and has(kind + "_modern"):
		return kind + "_modern"
	# A region's stronghold: the citadel under the iron crown (tools/blender/world_fortress.py).
	if kind == "fortified_line":
		return "fortress"
	if kind == "base":
		return camp_piece(2)
	var sized := "%s_%d" % [kind, tier(level)]
	return sized if has(sized) else kind

## How far a camp has come, 1 to 4, by its command post's level (campLook in the rules).
static func look_of(hq_level: int) -> int:
	var look := 1
	for from: Variant in Balance.data()["map"]["campLookFrom"]:
		look += 1 if hq_level >= int(from) else 0
	return look

## `name` as `land` builds it, where it has its own way (tools/blender/land_lanrei.py, land_isla.py).
static func land_piece(name: String, land: String) -> String:
	var own := "%s_%s" % [name, land]
	return own if has(own) else name

## A player's camp at its look, 1 to 4. A camp keeps the look of its `home` land wherever it stands.
static func camp_piece(look: int, home := LandLook.FIRST) -> String:
	return "base_modern" if CampArt.modern and has("base_modern") else land_piece("base_%d" % clampi(look, 1, 4), home)

## An alliance's headquarters, as large as the alliance has come: levels 1, 2 and 3, then 4 and 5 (tools/blender/world_alliance.py).
static func hq_piece(level: int) -> String:
	var sized := "alliance_hq" if level <= 1 else ("alliance_hq_2" if level <= 3 else "alliance_hq_3")
	return "alliance_hq_modern" if CampArt.modern and has("alliance_hq_modern") else sized

## A building of an alliance's village at `level`: the marked ground at 0, a small one, then the grown one from level 3.
static func ally_piece(building: String, level: int) -> String:
	var post := building.begins_with("lantern")
	var sized := "ally_%s_%d" % ["lantern" if post else building, 1 if level <= (1 if post else 2) else 2]
	return sized if level > 0 and has(sized) else "ally_site"

## `name`'s modern picture (painted in the town's style, tools/town/map_pieces.py) once the camp is modern and it has one, else as `land` builds it.
static func era_piece(name: String, land := LandLook.FIRST) -> String:
	if CampArt.modern and has(name + "_modern"):
		return name + "_modern"
	return land_piece(name, land)
