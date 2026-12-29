class_name Shores
extends RefCounted
## The country's borders, as pure geometry: the sea past the map's two upper edges, the desert past the two lower ones. The ground shader
## draws both; here is where the boats sail and where the desert's palms and rocks stand. Nothing outside the map can be reached.

## How far out things stand in the desert, in tiles, and how near the edge they begin.
const DEEP := 13
const CLEAR := 2
## A boat every so many tiles of coast, and how far out they sail.
const BOAT_EVERY := 9
const BOAT_NEAR := 3.2
const BOAT_FAR := 7.5

## The corners (top, right, bottom, left) of the map's outline `out` tiles outside its edge.
static func outline(size: int, out: float) -> PackedVector2Array:
	return Iso.footprint(-out, -out, size + out * 2.0, size + out * 2.0)

## How far outside a tile is (0 inside).
static func distance(x: int, y: int, size: int) -> int:
	return maxi(maxi(-x, x - size + 1), maxi(maxi(-y, y - size + 1), 0))

## Palms, crags and thorny things in the desert, as LandPlan's props: few, in loose groups, thinning out.
static func desert_props(size: int) -> Array:
	var out: Array = []
	for y in range(0, size + DEEP):
		for x in range(0, size + DEEP):
			var d := distance(x, y, size)
			if d < CLEAR:
				continue
			var near := GroundMath.hash01(int(x / 6.0), int(y / 6.0), 171)
			var r := GroundMath.hash01(x, y, 172)
			if near > 0.5 or r > 0.22:
				continue
			var kind := GroundMath.hash01(x, y, 173)
			var group := "palms" if near < 0.1 else ("rocks" if kind < 0.4 else ("crag" if kind < 0.6 else "tuft"))
			out.append({
				"i": -1, "at": Vector2(x + GroundMath.hash01(x, y, 174), y + GroundMath.hash01(x, y, 175)), "group": group,
				"pick": GroundMath.hash01(x, y, 176), "scale": 0.8 + 0.3 * GroundMath.hash01(x, y, 177), "flip": kind < 0.5, "lift": 0.0,
			})
	return out

## The boats: {at: tile coordinates, along: the way they sail (tiles), pick, phase}.
static func boats(size: int) -> Array:
	var out: Array = []
	for side in 2:
		for n in int(size / float(BOAT_EVERY)):
			var salt := 180 + side * 10
			if GroundMath.hash01(n, side, salt) < 0.3:
				continue
			var along := (n + GroundMath.hash01(n, side, salt + 1)) * BOAT_EVERY
			var off := -lerpf(BOAT_NEAR, BOAT_FAR, GroundMath.hash01(n, side, salt + 2))
			out.append({
				"at": Vector2(along, off) if side == 0 else Vector2(off, along), "along": Vector2(1, 0) if side == 0 else Vector2(0, 1),
				"pick": GroundMath.hash01(n, side, salt + 3), "phase": GroundMath.hash01(n, side, salt + 4) * TAU,
			})
	return out
