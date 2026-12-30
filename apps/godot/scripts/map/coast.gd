class_name Coast
extends RefCounted
## The shape of the sea's edge: how far the land reaches out past the map's two upper edges and its right one, so the coast has capes and bays instead of
## a ruler's line. Looks only: the map's own tiles all stay land. The ground shader draws the same line (coast_out in
## shaders/map_ground.gdshader); boats, the lighthouse and the harbour ask here.

## The most the land reaches out, in tiles.
const MOST := 5.2
## The three waves of a coast: how many radians a tile, and how strong.
const WAVES: Array = [[0.105, 1.0], [0.27, 0.62], [0.63, 0.26]]
const MIDDLE := 1.3
const SWING := 2.0
## The size of the map shown now (WorldMap). The sea is past its sides 0 (y below 0), 1 (x below 0) and 3 (past the last x); past the last y
## lies the desert.
static var size := 0
const SIDES: Array[int] = [0, 1, 3]
## How far the waves of side 3 are shifted from those of side 1.
const LOWER_SHIFT := 2.1

## The six phases for a map: the first three for the edge along x (y below 0), the others for the edge along y.
static func phases(seed: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 6:
		out.append(GroundMath.hash01(seed % 9973, i, 401) * TAU)
	return out

## How far the land goes out at `along` tiles from the map's top corner. 
static func out(along: float, side: int, p: PackedFloat32Array) -> float:
	var v := 0.0
	for i in 3:
		v += float(WAVES[i][1]) * sin(along * float(WAVES[i][0]) + p[(0 if side == 0 else 3) + i] + (LOWER_SHIFT if side == 3 else 0.0))
	# Both ends of side 0 are corners with sea round them.
	var ends := smoothstep(2.0, 14.0, size - along) if side == 0 and size > 0 else 1.0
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
	return Vector2(size + off, along)
