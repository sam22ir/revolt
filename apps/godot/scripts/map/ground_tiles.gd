class_name GroundTiles
extends RefCounted
## The arithmetic of the map's painted tiles (GroundSurface): square pieces of the land, TILE device pixels wide, on a grid that starts at
## the world's origin. `side` is a tile's width in world px: it depends on the zoom, so each zoom has a grid of its own.

const TILE := 512

## A tile's width in world px when a world px is `scale` device pixels.
static func side_of(scale: float) -> float:
	return TILE / maxf(scale, 0.0001)

static func rect_of(cell: Vector2i, side: float) -> Rect2:
	return Rect2(Vector2(cell) * side, Vector2(side, side))

## The cells that `view` (world px) touches, the ones nearest to its middle first.
static func cells_in(view: Rect2, side: float) -> Array[Vector2i]:
	var from := Vector2i((view.position / side).floor())
	var to := Vector2i((view.end / side).ceil())
	var out: Array[Vector2i] = []
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			out.append(Vector2i(x, y))
	var middle := view.get_center() / side - Vector2(0.5, 0.5)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(middle) < Vector2(b).distance_squared_to(middle))
	return out

## How far two scales are apart, 1 when they are the same, never below it.
static func drift(a: float, b: float) -> float:
	return maxf(a / maxf(b, 0.0001), b / maxf(a, 0.0001))
