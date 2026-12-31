class_name CampArt
extends RefCounted
## The camp's pictures, rendered from the Blender models (docs/camp-3d-plan.md): the ground in tiles, and for each building four
## looks, each a body, the shade it adds to the ground, its tap outline and its base line. Places come from data/camp-art.json in
## painting px; everything here is given in world units (half that). Which look a level shows is art, not a rule.

const DIR_LIBERATION := "res://art/camp/"
const DATA_LIBERATION := "res://data/camp-art.json"
const DIR_MODERN := "res://art/camp_modern/"
const DATA_MODERN := "res://data/camp-art-modern.json"
## The first level each look shows at.
const LOOK_FROM: Array[int] = [1, 3, 6, 9]
## The ground's tiles.
const COLS := 3
const ROWS := 4
## World units per painting px.
const WORLD_PER_PX := 0.5

## The places of the pictures, by the file they were read from.
static var _data: Dictionary = {}
## The land whose camp it is. Each has its own ground, places and houses (tools/blender/camp_plan_*.py), and a camp that sails away keeps
## them: what changes abroad is its look on the world map.
static var home := LandLook.FIRST
## The modern camp (one look per building, no people) is drawn once the server is in the modern era.
static var modern := false

## The folder of a land's camp and the places of its pictures.
static func dir(land: String) -> String:
	if modern:
		return DIR_MODERN
	return DIR_LIBERATION if land == LandLook.FIRST else "res://art/camp_%s/" % land

static func data_path(land: String) -> String:
	if modern:
		return DATA_MODERN
	return DATA_LIBERATION if land == LandLook.FIRST else "res://data/camp-art-%s.json" % land

## Says whose camp it is; true when that changed.
static func use_land(of: String) -> bool:
	var to := of if ResourceLoader.exists(dir(of) + "buildings/hq_1.webp") and ResourceLoader.exists(dir(of) + "ground/0_0.webp") else LandLook.FIRST
	if to == home:
		return false
	home = to
	CampPlaces.use_land(home)
	FigureLibrary.use_land(home)
	return true

## Picks the camp's art for the era ("modern" or any other id for the liberation camp).
static func use_era(era: String) -> void:
	modern = era == "modern"

## The look (1 to 4) a building has at `level`.
static func look_for(level: int) -> int:
	if modern:
		return 1
	var look := 1
	for i in LOOK_FROM.size():
		if level >= LOOK_FROM[i]:
			look = i + 1
	return look

static func _entry(key: String) -> Dictionary:
	var path := data_path(home)
	if not _data.has(path):
		_data[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _data[path][key]

static func _look(id: String, look: int) -> Dictionary:
	return _entry("%s_%d" % [id, look])

static func _rect(values: Array) -> Rect2:
	return Rect2(Vector2(values[0], values[1]) * WORLD_PER_PX, Vector2(values[2], values[3]) * WORLD_PER_PX)

static func _points(values: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in values:
		out.append(Vector2(p[0], p[1]) * WORLD_PER_PX)
	return out

## The ground's tiles: the liberation camp has 3 x 4, the modern town is one picture.
static func cols() -> int:
	return 1 if modern else COLS

static func rows() -> int:
	return 1 if modern else ROWS

static func ground_tile(col: int, row: int) -> Texture2D:
	if modern:
		return load(dir(home) + "ground.webp")
	return load(dir(home) + "ground/%d_%d.webp" % [col, row])

## Where the painted ground shows water (visuals/parts/water.gdshader moves it), or null for a camp without any.
static func water() -> Texture2D:
	var path := dir(home) + "water.webp"
	return load(path) if ResourceLoader.exists(path) else null

static func body(id: String, look: int) -> Texture2D:
	return load(dir(home) + "buildings/%s_%d.webp" % [id, look])

static func body_rect(id: String, look: int) -> Rect2:
	return _rect(_look(id, look)["body"])

static func shade(id: String, look: int) -> Texture2D:
	return load(dir(home) + "buildings/%s_%d_shade.webp" % [id, look])

static func shade_rect(id: String, look: int) -> Rect2:
	return _rect(_look(id, look)["shade"])

## A building's place before the building (level 0): its own piece of the camp's ground, dug and lived on (tools/blender/camp_plots.py). The
## modern town has none and shows one plain plot for the buildings that come with it.
const PLAIN_PLOT := "res://art/camp/still/plot.webp"

static func has_place() -> bool:
	return not modern

static func place(id: String) -> Texture2D:
	return load(dir(home) + "plots/%s.webp" % id if has_place() else PLAIN_PLOT)

static func place_rect(id: String) -> Rect2:
	return _rect(_entry(id + "_plot")["body"])

## The line round everything on the place, for taps.
static func place_outline(id: String) -> PackedVector2Array:
	return _points(_entry(id + "_plot")["outline"])

## What the villages sent, waiting in the camp at the start of the game: small stacks set into the ground where they will be used
## (tools/blender/camp_supplies.py), by the guide's own ids (GuideModel.LOOT).
static func supply(id: String) -> Texture2D:
	return load(dir(home) + "supplies/%s.webp" % id)

static func supply_rect(id: String) -> Rect2:
	return _rect(_entry(id + "_supply")["body"])

## The middle of the ground a stack stands on.
static func supply_at(id: String) -> Vector2:
	return _points([_entry(id + "_supply")["at"]])[0]

## What a building has gained by `level` (tools/blender/camp_growth.py), farthest first: {pieces: [{picture, rect}], lamps}. Empty at level 1 and
## in the modern town.
static func grown(id: String, level: int) -> Dictionary:
	var pieces := []
	var lamps := PackedVector2Array()
	var key := id + "_gains"
	if modern or level < 2 or not _has(key):
		return {"pieces": pieces, "lamps": lamps}
	var look := look_for(level)
	var gains := _entries(key)
	for n in gains.size():
		var gain: Dictionary = gains[n]
		if int(gain["level"]) > level:
			continue
		if (gain["looks"] as Dictionary).has(str(look)):
			pieces.append({"picture": dir(home) + "growth/%s_%d_%d.webp" % [id, look, n], "rect": _rect(gain["looks"][str(look)])})
		lamps.append_array(_points(gain["lamps"]))
	return {"pieces": pieces, "lamps": lamps}

static func _has(key: String) -> bool:
	_entry("hq_1")
	return (_data[data_path(home)] as Dictionary).has(key)

## What moves in the land by itself (tools/blender/camp_scenery.py): the moored boats as [{rect, at}], the sheet of the one that comes and
## goes as {cell, foot, headings, cols, scale}, and the mill as {hub, side}. Empty where the land has none.
static func scenery(name: String) -> Texture2D:
	return load(dir(home) + "scenery/%s.webp" % name)

static func boats() -> Array:
	var out := []
	if not modern and _has("boats"):
		for b: Dictionary in _entries("boats"):
			out.append({"rect": _rect(b["body"]), "at": _points([b["at"]])[0]})
	return out

static func _entries(key: String) -> Array:
	_entry("hq_1")
	return _data[data_path(home)][key]

static func ferry() -> Dictionary:
	if modern or not _has("ferry"):
		return {}
	var f := _entry("ferry")
	return {"cell": Vector2(f["cell"][0], f["cell"][1]), "foot": Vector2(f["foot"][0], f["foot"][1]), "headings": int(f["headings"]), "cols": int(f["cols"]), "scale": float(f["scale"])}

static func mill() -> Dictionary:
	if modern or not _has("mill"):
		return {}
	var m := _entry("mill")
	return {"hub": _points([m["hub"]])[0], "side": float(m["side"]) * WORLD_PER_PX}

static func scaffold(id: String) -> Texture2D:
	return load(dir(home) + "buildings/%s_scaffold.webp" % id)

static func scaffold_rect(id: String) -> Rect2:
	return _rect(_entry(id + "_scaffold")["body"])

## A square picture of the building on its ground, for the cards.
static func card(id: String, look: int) -> Texture2D:
	return load(dir(home) + "cards/%s_%d.webp" % [id, look])

## The tap outline.
static func outline(id: String, look: int) -> PackedVector2Array:
	return _points(_look(id, look)["outline"])

## The left, front and right corners of the building's foot.
static func base(id: String, look: int) -> PackedVector2Array:
	return _points(_look(id, look)["base"])

## Whether feet at `at` are behind the building: above its base line, where its picture could cover them.
static func is_behind(id: String, look: int, at: Vector2) -> bool:
	if not body_rect(id, look).grow_side(SIDE_TOP, 60.0).has_point(at):
		return false
	var line := base(id, look)
	if at.x <= line[0].x:
		return at.y < line[0].y
	if at.x >= line[2].x:
		return at.y < line[2].y
	var a := line[0] if at.x < line[1].x else line[1]
	var b := line[1] if at.x < line[1].x else line[2]
	return at.y < lerpf(a.y, b.y, (at.x - a.x) / (b.x - a.x))

## The top of the farm's chimney.
static func chimney(look: int) -> Vector2:
	var p: Array = _look("farm", look)["chimney"]
	return Vector2(p[0], p[1]) * WORLD_PER_PX
