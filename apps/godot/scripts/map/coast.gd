class_name Coast
extends RefCounted
## The shape of the sea's edge: how far the land reaches out past the map's two upper edges, so the coast has capes and bays instead of
## a ruler's line. Looks only: the map's own tiles all stay land. The ground shader draws the same line (coast_out in
## shaders/map_ground.gdshader); boats, the lighthouse and the harbour ask here.

## The most the land reaches out, in tiles.
const MOST := 5.2
## The three waves of a coast: how many radians a tile, and how strong.
const WAVES: Array = [[0.105, 1.0], [0.27, 0.62], [0.63, 0.26]]
const MIDDLE := 1.3
const SWING := 2.0
## The size of a land with the sea on every side, or 0. Set with the map (WorldMap): sides 2 and 3 are then the edges past the last y and x.
static var ring := 0
## How far the lower edges' waves are shifted from the upper ones'.
const LOWER_SHIFT := 2.1

## The six phases for a map: the first three for the edge along x (y below 0), the others for the edge along y.
static func phases(seed: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 6:
		out.append(GroundMath.hash01(seed % 9973, i, 401) * TAU)
	return out

## How far the land goes out at `along` tiles from the map's top corner. `side` 0 is the edge along x, 1 the edge along y, 2 and 3 the lower ones (ring).
static func out(along: float, side: int, p: PackedFloat32Array) -> float:
	var v := 0.0
	for i in 3:
		v += float(WAVES[i][1]) * sin(along * float(WAVES[i][0]) + p[(side % 2) * 3 + i] + (LOWER_SHIFT if side > 1 else 0.0))
	var ends := smoothstep(2.0, 14.0, ring - along) if ring > 0 else 1.0
	return clampf(MIDDLE + SWING * v, 0.0, MOST) * smoothstep(2.0, 14.0, along) * ends

## The farthest the land goes out within `reach` tiles of `along`: a boat stays outside it.
static func clear(along: float, side: int, p: PackedFloat32Array, reach: float) -> float:
	var most := 0.0
	for k in 5:
		most = maxf(most, out(along + (k - 2) * 0.5 * reach, side, p))
	return most

## Where between `from` and `to` tiles along the coast the land goes farthest out (a cape) or least (a bay).
static func best(side: int, p: PackedFloat32Array, from: float, to: float, cape: bool) -> float:
	var at := from
	var score := -INF
	var t := from
	while t <= to:
		var v := out(t, side, p) * (1.0 if cape else -1.0)
		if v > score:
			score = v
			at = t
		t += 0.5
	return at

## A point `off` tiles outside the edge, in tile coordinates.
static func point(along: float, side: int, off: float) -> Vector2:
	match side:
		0:
			return Vector2(along, -off)
		1:
			return Vector2(-off, along)
		2:
			return Vector2(along, ring + off)
	return Vector2(ring + off, along)

## How many edges the sea is on.
static func sides() -> int:
	return 4 if ring > 0 else 2
