class_name AllianceSpotModel
extends RefCounted
## Where an alliance building may stand: the client's copy of the rules' checkBuildingSpot (packages/rules alliance-territory.ts),
## checked against golden fixtures (data/alliance-fixtures.json, spot_checks). The server decides and checks again; this only tells
## the map which tiles to light up and what a refused tap means. Sets are Dictionaries keyed by "x,y" (the rules' tileKey).

const REASON_OK := ""

## The key of a tile in a set: "x,y".
static func key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]

## The reason a building centre at (x, y) is refused, or "" when it may stand there: "off_map", "tile_taken" or "not_connected".
## A tile is connected when it is inside the territory or touches it (any of the eight neighbours).
## `span` squares across: every one of them must be free, and the alliance's or beside it.
static func check(x: int, y: int, size: int, territory: Dictionary, blocked: Dictionary, span := 1) -> String:
	for dy in span:
		for dx in span:
			var no := _check_tile(x + dx, y + dy, size, territory, blocked)
			if no != REASON_OK:
				return no
	return REASON_OK

static func _check_tile(x: int, y: int, size: int, territory: Dictionary, blocked: Dictionary) -> String:
	if x < 0 or y < 0 or x >= size or y >= size:
		return "off_map"
	if blocked.has(key(x, y)):
		return "tile_taken"
	if not _touches(x, y, territory):
		return "not_connected"
	return REASON_OK

static func _touches(x: int, y: int, territory: Dictionary) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if territory.has(key(x + dx, y + dy)):
				return true
	return false

## Every tile a building may stand on: the territory's tiles and the tiles around them that pass check(). Sorted by row, then column.
static func valid_tiles(size: int, territory: Dictionary, blocked: Dictionary, span := 1) -> Array[Vector2i]:
	var seen := {}
	var out: Array[Vector2i] = []
	for k: String in territory:
		var parts := k.split(",")
		var tx := int(parts[0])
		var ty := int(parts[1])
		for dy in range(-span, 2):
			for dx in range(-span, 2):
				var x := tx + dx
				var y := ty + dy
				var kk := key(x, y)
				if seen.has(kk):
					continue
				seen[kk] = true
				if check(x, y, size, territory, blocked, span) == REASON_OK:
					out.append(Vector2i(x, y))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out

## Every square the places of `valid` stand on, each once: what the map lights up.
static func lit_squares(valid: Array[Vector2i], span: int) -> Array[Vector2i]:
	var seen := {}
	for t: Vector2i in valid:
		for dy in span:
			for dx in span:
				seen[t + Vector2i(dx, dy)] = true
	var out: Array[Vector2i] = []
	out.assign(seen.keys())
	return out

## The squares of the territory, and those beside it, that hold no building: mountains and water.
static func rough_ground(territory: Dictionary, size: int, seed: int, flags: PackedByteArray, reach := 2) -> Dictionary:
	var out := {}
	var seen := {}
	for k: String in territory:
		var parts := k.split(",")
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var t := Vector2i(int(parts[0]) + dx, int(parts[1]) + dy)
				if seen.has(t) or t.x < 0 or t.y < 0 or t.x >= size or t.y >= size:
					continue
				seen[t] = true
				if MapMath.terrain_at(seed, t.x, t.y) == "mountain" or (not flags.is_empty() and not MapMath.dry_ground(flags, size, t.x, t.y, 1, 0)):
					out[key(t.x, t.y)] = true
	return out

## A set of keys from a list of tiles.
static func tile_set(tiles: Array) -> Dictionary:
	var out := {}
	for t: Variant in tiles:
		if t is Vector2i:
			out[key(t.x, t.y)] = true
	return out

## The tiles the map already holds, which a building spot may not take: every HQ, target, resource site, village, sight and camp, each on its own squares (MapGround), with the ground close round it,
## and the alliance's own build spots; `building` is what is being placed, and lanterns keep further from each other. Other alliances' territory is not known here; the server refuses those spots.
static func blocked_set(snapshot: Dictionary, builds: Array, building := "", sights: Array = []) -> Dictionary:
	var out := {}
	var near := int(Balance.data().get("allianceBuildClearance", 1))
	for s: Dictionary in sights:
		if not s["edge"]:
			_keep_clear(out, Rect2i(int(s["x"]) - Sights.SPAN / 2, int(s["y"]) - Sights.SPAN / 2, Sights.SPAN, Sights.SPAN), near)
	for pair: Array in [["npc", snapshot.get("npcs", [])], ["village", snapshot.get("villages", [])], ["site", SitesModel.sites(snapshot)], ["base", snapshot.get("bases", [])], ["neighbour", NeighbourModel.camps(snapshot)]]:
		for p: Variant in pair[1]:
			if p is Dictionary and p.has("x") and p.has("y"):
				_keep_clear(out, MapGround.of(pair[0], p), near)
	for h: Variant in snapshot.get("hqs", []):
		if h is Dictionary:
			_keep_clear(out, AllianceBuildingsModel.hq_ground(_tile(h)), near)
	for b: Variant in builds + others_of(snapshot):
		if b is Dictionary:
			var id := String(b.get("building", ""))
			var both := AllianceBuildingsModel.is_lantern(building) and AllianceBuildingsModel.is_lantern(id)
			_keep_clear(out, AllianceBuildingsModel.ground_of(id, _tile(b)), int((Balance.data()["lantern"] as Dictionary)["spacing"]) - 1 if both else int(Balance.data().get("allianceBuildSpacing", 1)))
	return out

## The buildings of other alliances on the map.
static func others_of(snapshot: Dictionary) -> Array:
	return (snapshot["allied"] as Array).filter(func(b: Variant) -> bool: return b is Dictionary and not b.get("mine", false)) if snapshot.get("allied") is Array else []

static func _tile(p: Dictionary) -> Vector2i:
	return Vector2i(int(p.get("x", -1)), int(p.get("y", -1)))

## Takes some squares and `near` more all round them.
static func _keep_clear(out: Dictionary, ground: Rect2i, near: int) -> void:
	var wide := ground.grow(near)
	for y in range(wide.position.y, wide.end.y):
		for x in range(wide.position.x, wide.end.x):
			out[key(x, y)] = true
