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
static func check(x: int, y: int, size: int, territory: Dictionary, blocked: Dictionary) -> String:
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
static func valid_tiles(size: int, territory: Dictionary, blocked: Dictionary) -> Array[Vector2i]:
	var seen := {}
	var out: Array[Vector2i] = []
	for k: String in territory:
		var parts := k.split(",")
		var tx := int(parts[0])
		var ty := int(parts[1])
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var x := tx + dx
				var y := ty + dy
				var kk := key(x, y)
				if seen.has(kk):
					continue
				seen[kk] = true
				if check(x, y, size, territory, blocked) == REASON_OK:
					out.append(Vector2i(x, y))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out

## A set of keys from a list of tiles.
static func tile_set(tiles: Array) -> Dictionary:
	var out := {}
	for t: Variant in tiles:
		if t is Vector2i:
			out[key(t.x, t.y)] = true
	return out

## The tiles the map already holds, which a building spot may not take: every HQ, NPC, resource site, village and camp with the ground close round it,
## and the alliance's own build spots; `building` is what is being placed, and lanterns keep further from each other. Other alliances' territory is not known here; the server refuses those spots.
static func blocked_set(snapshot: Dictionary, builds: Array, building := "") -> Dictionary:
	var out := {}
	var near := int(Balance.data().get("allianceBuildClearance", 0)) + 1
	for list: Array in [snapshot.get("hqs", []), snapshot.get("npcs", []), snapshot.get("villages", []), SitesModel.sites(snapshot)]:
		for p: Variant in list:
			if p is Dictionary:
				_keep_clear(out, p, near)
	for b: Variant in (snapshot.get("bases", []) as Array) + NeighbourModel.camps(snapshot):
		if b is Dictionary:
			_keep_clear(out, b, near, MapOverlay.BASE_SPAN)
	for b: Variant in builds:
		if b is Dictionary:
			var both := AllianceBuildingsModel.is_lantern(building) and AllianceBuildingsModel.is_lantern(String(b.get("building", "")))
			_keep_clear(out, b, int((Balance.data()["lantern"] as Dictionary)["spacing"]) if both else int(Balance.data().get("allianceBuildSpacing", 1)))
	return out

## A hall or a building stands on more than its own tile: the next one leaves room (`allianceBuildSpacing`, the rules' BUILD_SPACING).
static func _keep_clear(out: Dictionary, at: Dictionary, spacing := int(Balance.data().get("allianceBuildSpacing", 1)), span := 1) -> void:
	var near := spacing - 1
	for dy in range(-near, span + near):
		for dx in range(-near, span + near):
			out[key(int(at.get("x", -1)) + dx, int(at.get("y", -1)) + dy)] = true
