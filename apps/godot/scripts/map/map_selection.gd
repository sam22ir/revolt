class_name MapSelection
extends Node2D
## What is selected on the map, marked round its whole ground: a soft light on the land, a thin line and four bright corners that breathe.
## As wide as the squares it stands on, with the lines between them, one square for empty land. Drawn anew each frame only while something is
## selected.

const LIGHT := Color(1.0, 0.95, 0.72)
const INK := Color("2b2219")
## How much of each side a corner takes.
const CORNER := 0.24

var map: WorldMap
## The half width drawn last, in world px, and round where (tests).
var half := 0.0
var centre := Vector2.ZERO
var _was := Vector2i(-1, -1)
var _place := {}
var _place_for := {}
var _since := 0.0

func setup(m: WorldMap) -> void:
	map = m

func _process(delta: float) -> void:
	var tile := map.overlay().selected if map != null and map.size > 0 else Vector2i(-1, -1)
	if tile != _was:
		_was = tile
		_since = 0.0
		_place_for = {}
		queue_redraw()
	elif tile.x >= 0:
		_since += delta
		queue_redraw()

func _draw() -> void:
	if _was.x < 0 or map == null or map.snapshot.is_empty():
		return
	# Looked up when the tile or the snapshot changes, not every frame.
	if not is_same(_place_for, map.snapshot):
		_place_for = map.snapshot
		_place = MapPlaces.named(map.places(), _was)
	var place := _place
	centre = place["centre"] if not place.is_empty() else Iso.tile_center(_was.x, _was.y)
	var span := MapPlaces.ground(place).size.x if not place.is_empty() else 1
	half = Iso.TILE_W * 0.5 * span
	# It closes in on the thing as it is picked, then breathes.
	var land := 1.0 + 0.35 * pow(1.0 - minf(_since / 0.22, 1.0), 2.0)
	var breath := 1.0 + 0.025 * sin(_since * 4.2)
	var r := half * 1.04 * land * breath
	var pts := diamond(centre, r)
	var glow := 0.10 + 0.05 * sin(_since * 4.2)
	draw_colored_polygon(pts, Color(LIGHT, glow))
	draw_colored_polygon(diamond(centre, r * 0.9), Color(LIGHT, glow * 0.4))
	var inside := MapGround.lines(span)
	for i in inside.size():
		inside[i] = centre + inside[i] * (r / half)
	if inside.size() > 1:
		draw_multiline(inside, Color(LIGHT, 0.38), 1.5)
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, Color(INK, 0.45), 5.0, true)
	draw_polyline(ring, Color(LIGHT, 0.55), 2.0, true)
	var thick := clampf(half / 22.0, 4.0, 8.0)
	for i in 4:
		var c := pts[i]
		var arm := PackedVector2Array([c.lerp(pts[(i + 3) % 4], CORNER), c, c.lerp(pts[(i + 1) % 4], CORNER)])
		draw_polyline(arm, Color(INK, 0.9), thick + 4.0, true)
		draw_polyline(arm, LIGHT, thick, true)

## The diamond of ground `half_wide` to each side of `at`: top, right, bottom, left.
static func diamond(at: Vector2, half_wide: float) -> PackedVector2Array:
	var high := half_wide * Iso.TILE_H / Iso.TILE_W
	return PackedVector2Array([at + Vector2(0.0, -high), at + Vector2(half_wide, 0.0), at + Vector2(0.0, high), at + Vector2(-half_wide, 0.0)])
