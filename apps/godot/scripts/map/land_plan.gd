class_name LandPlan
extends RefCounted
## What grows and stands on the world map, tile by tile, from the terrain seed: woods, olive groves, river banks, rocks, trees on the
## mountains' terraces, and the country people's farms, wells, shrines and flocks. Looks only: nothing here can be tapped or changes a rule.
##
## A prop is {i: the tile's index, at: its foot in tile coordinates, group: which pictures it may take (WorldArt), pick: 0..1 choosing
## one of them, scale, flip, lift: px it stands above the grid (on a mountain's terrace)}.

const PLAIN := 0
const HILLS := 1
const FOREST := 2
const MOUNTAIN := 3

## Tiles where nothing may stand: roads, rivers and pools.
const CLEAR := Geography.GEO_ROAD | Geography.GEO_OASIS | Geography.GEO_WADI

## Farms: at most one in every FARM_CELL x FARM_CELL tiles, its house and the plots round it.
const FARM_CELL := 9
const FARM_CHANCE := 0.62
## A farm's plots as offsets from its house.
const FARMS: Array[Dictionary] = [
	{Vector2i(0, 0): "farm", Vector2i(1, 0): "wheat", Vector2i(1, -1): "wheat", Vector2i(0, 1): "garden", Vector2i(-1, 1): "orchard", Vector2i(-1, 0): "orchard"},
	{Vector2i(0, 0): "farm", Vector2i(0, 1): "wheat", Vector2i(1, 1): "wheat", Vector2i(1, 0): "plough", Vector2i(-1, 0): "hay"},
	{Vector2i(0, 0): "farm", Vector2i(-1, 1): "garden", Vector2i(0, 1): "plough", Vector2i(1, 1): "orchard", Vector2i(1, 0): "well"},
	{Vector2i(0, 0): "farm", Vector2i(1, 0): "orchard", Vector2i(1, 1): "orchard", Vector2i(0, 1): "wheat"},
]
## One small sight in every SIGHT_CELL x SIGHT_CELL tiles, where its tile suits it.
const SIGHT_CELL := 11
const SIGHTS: Array[String] = ["flock", "shrine", "flock", "well", "ruin", "flock"]

## Everything the plan reads, once a map.
class Ground extends RefCounted:
	var size := 0
	## The land it is (LandLook): the far lands plant broad fields where the first has olive groves, and more towers of rock.
	var land := LandLook.FIRST
	var terrain: PackedInt32Array
	var flags: PackedByteArray
	var fertility: PackedFloat32Array
	var rocks: PackedByteArray
	var grove: PackedByteArray
	var relief: LandRelief.Sampler

	func terrain_at(x: int, y: int) -> int:
		return terrain[y * size + x] if x >= 0 and y >= 0 and x < size and y < size else -1

static func _h(x: int, y: int, salt: int) -> float:
	return GroundMath.hash01(x, y, salt)

static func _prop(g: Ground, x: int, y: int, salt: int, group: String, lo := 0.9, hi := 1.1, spread := 0.26) -> Dictionary:
	return {
		"i": y * g.size + x,
		"at": Vector2(x + 0.5 + (_h(x, y, salt + 1) - 0.5) * 2.0 * spread, y + 0.5 + (_h(x, y, salt + 2) - 0.5) * 2.0 * spread),
		"group": group,
		"pick": _h(x, y, salt),
		"scale": lo + _h(x, y, salt + 3) * (hi - lo),
		"flip": _h(x, y, salt + 4) < 0.5,
		"lift": 0.0,
	}

## 0 at the sea's corner of the map, 1 at the desert's.
static func south(g: Ground, x: int, y: int) -> float:
	return float(x + y) / maxf(2.0 * g.size - 2.0, 1.0)

## The props of tiles x0..x1-1, y0..y1-1. Every tile is worked out on its own, so chunks together are the whole map.
static func props_in(g: Ground, x0: int, y0: int, x1: int, y1: int) -> Array:
	var out: Array = []
	for y in range(maxi(y0, 0), mini(y1, g.size)):
		for x in range(maxi(x0, 0), mini(x1, g.size)):
			out.append_array(tile_props(g, x, y))
	return out

static func tile_props(g: Ground, x: int, y: int) -> Array:
	var i := y * g.size + x
	if (g.flags[i] & CLEAR) != 0:
		return []
	if g.terrain[i] == MOUNTAIN:
		return _mountain(g, x, y)
	var out: Array = []
	var plot := farm_piece(g, x, y)
	var sight := "" if plot != "" else sight_piece(g, x, y)
	if plot != "" or sight != "":
		# Plots lie square on the grid; a farm never mirrors, since the sun stands on one side.
		var p := _prop(g, x, y, 60, plot if plot != "" else sight, 1.0, 1.0, 0.0)
		p["flip"] = false
		out.append(p)
	elif g.terrain[i] == FOREST:
		out = _forest(g, x, y)
	else:
		out = _open(g, x, y)
	return out.filter(func(p: Dictionary) -> bool: return _in_sight(g, x, y, p["at"]))

## Whether no mountain down the screen hides the place.
static func _in_sight(g: Ground, x: int, y: int, at: Vector2) -> bool:
	for step: Vector2i in [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
		if g.terrain_at(x + step.x, y + step.y) == MOUNTAIN:
			return g.relief.seen(at, 1)
	return true

## A mountain's terraces: cedars low down, bare crags on the heights, fallen rocks at the foot.
static func _mountain(g: Ground, x: int, y: int) -> Array:
	var out: Array = []
	for n in 2:
		var salt := 10 + n * 9
		var r := _h(x, y, salt + 6)
		var p := _prop(g, x, y, salt, "", 0.85, 1.1, 0.42)
		var level := g.relief.flat_level(p["at"], 0.3)
		var dry := south(g, x, y)
		if level == 1:
			if n == 0 and r < 0.5:
				p["group"] = "rocks" if r < 0.34 else "crag"
		elif level == 2:
			if r < 0.52 - 0.25 * dry:
				p["group"] = "pine" if n == 1 else "pines"
			elif r < 0.62:
				p["group"] = "bush"
			elif r < 0.72:
				p["group"] = "rocks"
		elif level == 3:
			if r < 0.30 - 0.15 * dry:
				p["group"] = "pine"
			elif r < 0.46:
				p["group"] = "crag"
			elif r < 0.62:
				p["group"] = "rocks"
		elif level == 4 and r < 0.6:
			p["group"] = "crag" if r < 0.34 else ("pine" if r < 0.44 else "rocks")
		if p["group"] == "":
			continue
		p["lift"] = LandRelief.LIFT[level] - LandRelief.HILL if level > 1 else 0.0
		if g.relief.seen(p["at"], level):
			out.append(p)
	return out

## Whole woods of one kind: cedars and pines, or oaks; palms take their place in the far south.
static func _forest(g: Ground, x: int, y: int) -> Array:
	var kind := _h(int(x / 7.0), int(y / 7.0), 71) + (0.5 - south(g, x, y)) * 0.5
	var group := "pine" if kind > 0.42 else "oak"
	var same := 0
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if g.terrain_at(x + step.x, y + step.y) in [FOREST, -1]:
			same += 1
	var r := _h(x, y, 1)
	var out: Array = []
	if same >= 3:
		out.append(_prop(g, x, y, 10, group + "s", 0.92, 1.12, 0.16))
		if r < 0.45:
			out.append(_prop(g, x, y, 20, group, 0.8, 1.05, 0.44))
	elif same >= 1:
		out.append(_prop(g, x, y, 10, group + "s" if r < 0.5 else group, 0.85, 1.05, 0.24))
		if r > 0.7:
			out.append(_prop(g, x, y, 20, "bush", 0.9, 1.2, 0.42))
	else:
		out.append(_prop(g, x, y, 10, group, 0.8, 1.0))
	return out

## Plains and hills.
static func _open(g: Ground, x: int, y: int) -> Array:
	var i := y * g.size + x
	var f: int = g.flags[i]
	var r := _h(x, y, 1)
	var dry := south(g, x, y)
	var green := g.fertility[i]
	var out: Array = []
	if (f & (Geography.GEO_OASIS_SHORE | Geography.OASIS_FRONT)) != 0:
		if r < 0.6:
			out.append(_prop(g, x, y, 10, "reeds" if r < 0.35 else "oleander", 0.8, 1.05, 0.3))
		return out
	if (f & Geography.GEO_OASIS_RING) != 0:
		if r < 0.8:
			out.append(_prop(g, x, y, 10, "palms", 0.85, 1.05, 0.24))
		return out
	if (f & Geography.GEO_BANK) != 0:
		if r < 0.22:
			out.append(_prop(g, x, y, 10, "reeds", 0.8, 1.05, 0.3))
		elif r < 0.38:
			out.append(_prop(g, x, y, 10, "oleander", 0.85, 1.15, 0.3))
		elif r < 0.56:
			out.append(_prop(g, x, y, 10, "poplars" if dry + _h(x, y, 5) * 0.4 < 0.75 else "palms", 0.8, 1.0, 0.2))
		elif r < 0.64:
			out.append(_prop(g, x, y, 10, "oak", 0.8, 1.0, 0.25))
		if _h(x, y, 2) < 0.35:
			out.append(_prop(g, x, y, 30, "tuft", 0.9, 1.3, 0.44))
		return out
	var rocky := float(g.rocks[i]) / 255.0
	var grove := float(g.grove[i]) / 255.0
	if g.land != LandLook.FIRST and grove > FIELD_FROM and _farmland(g, x, y, 0.3):
		out.append(_field(g, x, y))
		return out
	if grove > 0.0 and green > 0.3:
		if r < 0.45 + 0.4 * grove:
			out.append(_prop(g, x, y, 10, "olives" if r < 0.35 else "olive", 0.85, 1.05, 0.2))
		elif r > 0.9:
			out.append(_prop(g, x, y, 10, "cypress", 0.85, 1.05, 0.25))
	elif rocky > 0.0:
		if r < 0.12 + 0.35 * rocky:
			var towers := 0.12 if g.land == LandLook.FIRST else 0.26
			out.append(_prop(g, x, y, 10, "crag" if rocky > 0.45 and r < towers else "rocks", 0.8, 1.15, 0.3))
	elif g.terrain[i] == HILLS:
		if r < 0.07 + 0.07 * (1.0 - dry):
			out.append(_prop(g, x, y, 10, "pine" if dry < 0.6 else "pear", 0.8, 1.05, 0.3))
		elif r < 0.20:
			out.append(_prop(g, x, y, 10, "rocks", 0.7, 1.05, 0.35))
		elif r < 0.28:
			out.append(_prop(g, x, y, 10, "bush", 0.8, 1.15, 0.35))
	elif green > 0.55:
		if r < 0.05:
			out.append(_prop(g, x, y, 10, "oak", 0.8, 1.05, 0.3))
		elif r < 0.12:
			out.append(_prop(g, x, y, 10, "bush", 0.8, 1.15, 0.35))
	elif r < 0.03:
		out.append(_prop(g, x, y, 10, "pear", 0.8, 1.1, 0.3))
	elif r < 0.06:
		out.append(_prop(g, x, y, 10, "rocks", 0.7, 1.0, 0.35))
	elif r < 0.075 and dry > 0.4:
		out.append(_prop(g, x, y, 10, "palm", 0.8, 1.0, 0.3))
	if _h(x, y, 2) < 0.22:
		out.append(_prop(g, x, y, 30, "tuft", 0.9, 1.3, 0.44))
	return out

## How thick a grove is where a far land has fields, and how many tiles across grow the same.
const FIELD_FROM := 0.12
const FIELD_ACROSS := 3.0

## A tile of a broad field: rice or cane, neighbours at the same ripeness, now and then a plot of leaves, a turned field or fruit trees.
static func _field(g: Ground, x: int, y: int) -> Dictionary:
	var plot := Vector2i(int(x / FIELD_ACROSS), int(y / FIELD_ACROSS))
	var kind := _h(plot.x, plot.y, 85)
	var p := _prop(g, x, y, 60, "wheat" if kind < 0.72 else ("garden" if kind < 0.84 else ("plough" if kind < 0.92 else "orchard")), 1.0, 1.0, 0.0)
	p["pick"] = _h(plot.x, plot.y, 86)
	p["flip"] = false
	return p

## The farm plot on a tile ("farm", "wheat", ...), or "". The house stands well inside its cell, so its plots do too.
static func farm_piece(g: Ground, x: int, y: int) -> String:
	var cx := int(x / float(FARM_CELL))
	var cy := int(y / float(FARM_CELL))
	if _h(cx, cy, 81) >= FARM_CHANCE:
		return ""
	var inner := FARM_CELL - 2
	var house := Vector2i(cx * FARM_CELL + 1 + int(_h(cx, cy, 82) * inner), cy * FARM_CELL + 1 + int(_h(cx, cy, 83) * inner))
	var plots := FARMS[int(_h(cx, cy, 84) * FARMS.size())]
	var here := Vector2i(x, y) - house
	if not plots.has(here) or not _farmland(g, house.x, house.y, 0.40) or not _farmland(g, x, y, 0.0):
		return ""
	return plots[here]

static func _farmland(g: Ground, x: int, y: int, least: float) -> bool:
	if x < 1 or y < 1 or x >= g.size - 1 or y >= g.size - 1:
		return false
	var i := y * g.size + x
	return g.terrain[i] == PLAIN and (g.flags[i] & (CLEAR | Geography.GEO_OASIS_RING | Geography.GEO_OASIS_SHORE | Geography.OASIS_FRONT)) == 0 and g.fertility[i] >= least

## The small sight on a tile, or "".
static func sight_piece(g: Ground, x: int, y: int) -> String:
	var cx := int(x / float(SIGHT_CELL))
	var cy := int(y / float(SIGHT_CELL))
	if x != cx * SIGHT_CELL + 1 + int(_h(cx, cy, 91) * (SIGHT_CELL - 2)) or y != cy * SIGHT_CELL + 1 + int(_h(cx, cy, 92) * (SIGHT_CELL - 2)):
		return ""
	var i := y * g.size + x
	if g.terrain[i] == FOREST or (g.flags[i] & (Geography.GEO_BANK | Geography.GEO_OASIS_RING | Geography.GEO_OASIS_SHORE | Geography.OASIS_FRONT)) != 0:
		return ""
	return SIGHTS[int(_h(cx, cy, 93) * SIGHTS.size())]
