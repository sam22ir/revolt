class_name Sights
extends RefCounted
## The seven sights of Tamoura (tools/blender/world_sights.py): one of each, each in a region of its own. The server places those inland
## (rules sights.ts) and keeps their ground free; one where a camp stood before that is not drawn while the camp is there. An older server sends
## none, and they are placed here on ground nobody holds.
##
## A sight is {id, x, y (its middle, in tiles; outside the map on the coast), span (how many tiles across), edge}.

const SPAN := 4
## Inland: [id, the regions it may take (the first with fitting ground that no other sight has), the terrain it needs].
const INLAND: Array = [["peak", [14, 20, 25, 19], LandPlan.MOUNTAIN], ["gorge", [19, 25, 20, 26], LandPlan.HILLS], ["roman_city", [20, 26, 25, 31], LandPlan.PLAIN], ["oasis", [32, 33, 31, 34], LandPlan.PLAIN], ["ksar", [34, 35, 33, 26], LandPlan.PLAIN]]
## On the coast past the first column: [id, region, on a cape].
const COASTAL: Array = [["lighthouse", 24, true], ["port", 30, false]]
const COAST_SIDE := 1

## The sights of a map. `taken` holds the tile indices where something already stands when the map is built.
static func plan(size: int, cell: int, regions: PackedInt32Array, terrain: PackedInt32Array, flags: PackedByteArray, phases: PackedFloat32Array, taken: Dictionary, sent: Variant = null) -> Array:
	var out: Array = []
	var n := ceili(float(size) / cell)
	if n < 6:
		return out
	var used := {}
	if sent is Array:
		for s: Variant in sent:
			# It is named by the second of its four squares; its middle is the corner after that.
			if s is Dictionary and MapArt.has("sight_" + String(s.get("id", ""))) and WireCheck.is_num(s.get("x")) and WireCheck.is_num(s.get("y")):
				out.append({"id": String(s["id"]), "x": float(s["x"]) + 1.0, "y": float(s["y"]) + 1.0, "span": SPAN, "edge": false})
	for s: Array in INLAND if not sent is Array else []:
		for region: int in s[1]:
			if used.has(region):
				continue
			var at := _ground(size, cell, n, region, int(s[2]), regions, terrain, flags, taken)
			if at.x >= 0:
				used[region] = true
				out.append({"id": s[0], "x": float(at.x), "y": float(at.y), "span": SPAN, "edge": false})
				break
	for s: Array in COASTAL:
		var from := float(int(s[1]) / n) * cell + 4.0
		var along := Coast.best(COAST_SIDE, phases, from, from + cell - 8.0, bool(s[2]))
		var reach := Coast.out(along, COAST_SIDE, phases)
		# A light stands at the end of its cape, a harbour where the land gives way to the water.
		var p := Coast.point(along, COAST_SIDE, reach + (-0.7 if s[2] else -0.5))
		out.append({"id": s[0], "x": p.x, "y": p.y, "span": 2, "edge": true})
	return out

## The best free ground of a region: open tiles of one kind near its middle, off the roads and the water.
static func _ground(size: int, cell: int, n: int, region: int, want: int, regions: PackedInt32Array, terrain: PackedInt32Array, flags: PackedByteArray, taken: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var score := -INF
	var x0 := (region % n) * cell
	var y0 := (region / n) * cell
	for y in range(maxi(y0 - 4, SPAN), mini(y0 + cell + 4, size - SPAN)):
		for x in range(maxi(x0 - 4, SPAN), mini(x0 + cell + 4, size - SPAN)):
			if regions[y * size + x] != region:
				continue
			var good := 0
			var free := true
			for dy in range(-2, 2):
				for dx in range(-2, 2):
					var i := (y + dy) * size + x + dx
					if (flags[i] & LandPlan.CLEAR) != 0 or taken.has(i):
						free = false
						break
					# The peak rises from the mountains; everything else stands clear of them, or a rock face would hide it.
					if want == LandPlan.MOUNTAIN:
						good += 1 if terrain[i] == want else 0
					elif terrain[i] == LandPlan.MOUNTAIN:
						free = false
						break
					elif terrain[i] == want:
						good += 1
				if not free:
					break
			if not free:
				continue
			# Nothing high in front of it.
			if want != LandPlan.MOUNTAIN and (terrain[(y + 3) * size + x + 3] == LandPlan.MOUNTAIN or terrain[(y + 2) * size + x + 3] == LandPlan.MOUNTAIN or terrain[(y + 3) * size + x + 2] == LandPlan.MOUNTAIN):
				continue
			var middle := Vector2(x0 + cell * 0.5, y0 + cell * 0.5).distance_to(Vector2(x, y))
			var s := good * 3.0 - middle
			if s > score:
				score = s
				best = Vector2i(x, y)
	return best

## The tile indices a sight stands on (none for one outside the map).
static func tiles(s: Dictionary, size: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s["edge"]:
		return out
	for dy in range(-2, 2):
		for dx in range(-2, 2):
			var x := int(s["x"]) + dx
			var y := int(s["y"]) + dy
			if x >= 0 and y >= 0 and x < size and y < size:
				out.append(y * size + x)
	return out

## The sights nothing stands on now.
static func shown(sights: Array, occupied: Dictionary, size: int) -> Array:
	return sights.filter(func(s: Dictionary) -> bool:
		for i in tiles(s, size):
			if occupied.has(i):
				return false
		return true)

## The sight on a tile, or {}.
static func at(sights: Array, x: int, y: int, size: int) -> Dictionary:
	for s: Dictionary in sights:
		if tiles(s, size).has(y * size + x) and x >= 0 and y >= 0 and x < size:
			return s
	return {}

static func title(id: String) -> String:
	return Loc.t("sight.%s.name" % id, {}, LandLook.FIRST)

static func about(id: String) -> String:
	return Loc.t("sight.%s.desc" % id, {}, LandLook.FIRST)
