class_name Shores
extends RefCounted
## The country's borders, as pure geometry: the sea past the map's two upper edges and its right one, the desert past the last row (Coast.SIDES). The ground shader
## draws both; here is where the boats sail and where the desert's palms and rocks stand. Nothing outside the map can be reached.

## How far out things stand in the desert, in tiles, and how near the edge they begin.
const DEEP := 13
const CLEAR := 2
## A boat every so many tiles of coast, and how far out they sail.
const BOAT_EVERY := 9
const BOAT_NEAR := 2.6
const BOAT_FAR := 7.0

## The corners (top, right, bottom, left) of the map's outline `out` tiles outside its edge.
static func outline(size: int, out: float) -> PackedVector2Array:
	return Iso.footprint(-out, -out, size + out * 2.0, size + out * 2.0)

## How far outside a tile is (0 inside).
static func distance(x: int, y: int, size: int) -> int:
	return maxi(maxi(-x, x - size + 1), maxi(maxi(-y, y - size + 1), 0))

## Palms, crags and thorny things in the desert, as LandPlan's props: few, in loose groups, thinning out.
static func desert_props(size: int) -> Array:
	var out: Array = []
	for y in range(size, size + DEEP):
		for x in range(0, size):
			var d := distance(x, y, size)
			if d < CLEAR:
				continue
			var near := GroundMath.hash01(int(x / 6.0), int(y / 6.0), 171)
			var r := GroundMath.hash01(x, y, 172)
			if near > 0.5 or r > 0.22:
				continue
			var kind := GroundMath.hash01(x, y, 173)
			var group := "khaima" if r < 0.012 and near > 0.1 else ("palms" if near < 0.1 else ("rocks" if kind < 0.4 else ("crag" if kind < 0.6 else "tuft")))
			out.append({
				"i": -1, "at": Vector2(x + GroundMath.hash01(x, y, 174), y + GroundMath.hash01(x, y, 175)), "group": group,
				"pick": GroundMath.hash01(x, y, 176), "scale": 0.8 + 0.3 * GroundMath.hash01(x, y, 177), "flip": kind < 0.5, "lift": 0.0,
			})
	return out

static func _land(at: Vector2) -> String:
	return LandLook.at(floori(at.x), floori(at.y))

## The boats: {at: tile coordinates, along: the way they sail (tiles), pick, phase}.
static func boats(size: int, phases := PackedFloat32Array()) -> Array:
	var out: Array = []
	for side: int in Coast.SIDES:
		for n in int(size / float(BOAT_EVERY)):
			var salt := 180 + side * 10
			if GroundMath.hash01(n, side, salt) < 0.3:
				continue
			var along := (n + GroundMath.hash01(n, side, salt + 1)) * BOAT_EVERY
			# Outside the capes it sails past.
			var land := Coast.clear(along, side, phases, 3.4) if phases.size() == 6 else 0.0
			var off := -land - lerpf(BOAT_NEAR, BOAT_FAR, GroundMath.hash01(n, side, salt + 2))
			out.append({
				"at": Coast.point(along, side, -off), "along": Vector2(1, 0) if side == 0 else Vector2(0, 1),
				"land": _land(Coast.point(along, side, 0.0)), "pick": GroundMath.hash01(n, side, salt + 3), "phase": GroundMath.hash01(n, side, salt + 4) * TAU,
			})
	return out

## What grows on the land that reaches out past the sea's edges: pines and rocks on the capes, a few palms and bushes behind the beaches.
## Nothing stands near a sight of the coast.
static func coast_props(size: int, phases: PackedFloat32Array, sights: Array) -> Array:
	var out: Array = []
	for side: int in Coast.SIDES:
		for n in range(8, size * 2 - 4):
			var along := n * 0.5
			var reach := Coast.out(along, side, phases)
			for row in 5:
				var off := row * 1.0 + 0.5 + GroundMath.hash01(n, row, 190 + side) * 0.5
				if off > reach - 0.9:
					break
				var at := Coast.point(along + GroundMath.hash01(n, row, 192 + side) - 0.5, side, off)
				var r := GroundMath.hash01(n, row, 194 + side)
				var edge := reach - off
				var group := ""
				if edge < 1.8 and reach > 2.6:
					group = "rocks" if r < 0.30 else ("crag" if r < 0.42 else ("bush" if r < 0.55 else ""))
				elif reach > 2.6:
					group = "pine" if r < 0.30 else ("pines" if r < 0.40 else ("bush" if r < 0.55 else ("tuft" if r < 0.7 else "")))
				else:
					group = "bush" if r < 0.12 else ("palm" if r < 0.16 else ("tuft" if r < 0.4 else ""))
				if group == "" or sights.any(func(s: Dictionary) -> bool: return s["edge"] and Vector2(s["x"], s["y"]).distance_to(at) < 1.9):
					continue
				out.append({"i": -1, "at": at, "land": _land(at), "group": group, "pick": GroundMath.hash01(n, row, 196), "scale": 0.8 + 0.3 * GroundMath.hash01(n, row, 197), "flip": r * 100.0 - floorf(r * 100.0) < 0.5, "lift": 0.0})
	return out

## The caravans of the desert: {at (their middle road's start, tiles), along, long (tiles), phase, pace}. They walk past the map's last row, down the screen.
static func caravans(size: int) -> Array:
	var out: Array = []
	var n := maxi(1, size / 48)
	for i in n:
		var off := size + 2.6 + GroundMath.hash01(i, 0, 210) * 4.0
		var from := (i + 0.15 + GroundMath.hash01(i, 0, 211) * 0.3) * size / float(n)
		var long := minf(16.0 + GroundMath.hash01(i, 0, 212) * 10.0, size - from)
		out.append({"at": Vector2(from, off), "along": Vector2(1, 0), "long": long, "phase": GroundMath.hash01(i, 0, 213)})
	return out
