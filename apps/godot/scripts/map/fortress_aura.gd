class_name FortressAura
extends Node2D
## The dread round a region's fortress while the army holds it: scorched ground under a slow red light that beats like a heart, rings that
## run out over the land, the fire in its iron crown, embers and a tall black smoke, and ravens that never settle. Two of these are drawn:
## `under` the places (the light on the ground, added to it) and over them. Only for the fortresses the camera sees.

## From the middle of the fortress's ground, in map px (tools/blender/world_fortress.py): the fire in the crown, and the smaller fires.
const CROWN := Vector2(0.0, -147.0)
const FIRES: Array[Vector2] = [Vector2(-87.0, -66.0), Vector2(87.0, -30.0), Vector2(-36.0, -5.0)]
const REACH := 330.0
const RED := Color(0.95, 0.16, 0.07)
const EMBER := Color(1.0, 0.55, 0.18)
const RING_MS := 5200.0
const EMBERS := 14
const RAVENS := 6

var map: WorldMap
var _beat := MapBeat.new(0.0)
## Every fortress of the snapshot `_all_of`, as world points.
var _all := PackedVector2Array()
var _all_of := {}
## The cracks round a fortress, from its middle: pairs of points.
static var _cracks := PackedVector2Array()
var under := false
var _now := 0.0
var _view := Rect2()
var _zoom := 1.0
var _drawn := false
## How many fortresses the last drawing had (tests).
var drawn := 0

func setup(m: WorldMap, below: bool) -> void:
	map = m
	_beat = MapBeat.new(0.0 if below else 0.5)
	under = below
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

## How hard the light beats now, 0 to 1: two quick beats and a rest.
static func beat(now_ms: float) -> float:
	var t := fposmod(now_ms / 2600.0, 1.0)
	return maxf(exp(-pow((t - 0.12) * 15.0, 2.0)), 0.7 * exp(-pow((t - 0.32) * 13.0, 2.0)))

func tick(now_ms: float, view: Rect2, view_zoom: float) -> void:
	_now = now_ms
	_view = view.grow(REACH + 60.0)
	_zoom = view_zoom
	if not _beat.due(now_ms, view, view_zoom):
		return
	var any := not seen().is_empty()
	if any or _drawn:
		_drawn = any
		queue_redraw()

## The fortresses in view, as world points.
func seen() -> PackedVector2Array:
	var out := PackedVector2Array()
	if map == null or map.snapshot.is_empty() or CampArt.modern or WarMap.is_far(_zoom):
		return out
	if not is_same(_all_of, map.snapshot):
		_all_of = map.snapshot
		_all = PackedVector2Array()
		for n: Dictionary in map.snapshot.get("npcs", []):
			if String(n["kind"]) == "fortified_line":
				_all.append(Iso.tile_center(int(n["x"]), int(n["y"])))
	for at in _all:
		if _view.has_point(at):
			out.append(at)
	return out

func _draw() -> void:
	drawn = 0
	for at in seen():
		drawn += 1
		if under:
			_ground(at)
		else:
			_air(at)

func _light(at: Vector2, size: Vector2, color: Color) -> void:
	MapSheet.draw(get_canvas_item(), MapSheet.LIFE, "dread", Rect2(at - size * 0.5, size), color)

func _ground(at: Vector2) -> void:
	var b := beat(_now)
	# The land goes dark first, then burns.
	_light(at, Vector2(REACH * 2.5, REACH * 1.35), Color(0.10, 0.02, 0.03, 0.72))
	_light(at, Vector2(REACH * 2.3, REACH * 1.22) * (1.0 + 0.05 * b), Color(RED, 0.40 + 0.26 * b))
	for i in 3:
		var f := fposmod(_now / RING_MS + i / 3.0, 1.0)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, lerpf(170.0, REACH * 1.12, f), 0.0, TAU, 56, Color(1.0, 0.30, 0.14, 0.55 * (1.0 - f) * minf(1.0, f * 6.0)), lerpf(9.0, 3.0, f), true)
		draw_set_transform(Vector2.ZERO)
	# Cracks in the ground that glow with the beat: all of them in two strokes.
	draw_set_transform(at)
	draw_multiline(cracks(), Color(0.12, 0.03, 0.03, 0.8), 5.0)
	draw_multiline(cracks(), Color(1.0, 0.42, 0.14, 0.45 + 0.45 * b), 2.0)
	draw_set_transform(Vector2.ZERO)

static func cracks() -> PackedVector2Array:
	if _cracks.is_empty():
		for i in 11:
			var a := TAU * (i + GroundMath.hash01(i, 5, 71) * 0.7) / 11.0
			var way := Vector2(cos(a), sin(a) * 0.5)
			var side := Vector2(-way.y, way.x)
			var last := way * 205.0
			for j in 3:
				var next := way * (205.0 + 26.0 * (j + 1)) + side * (GroundMath.hash01(i, j, 72) - 0.5) * 26.0
				_cracks.append(last)
				_cracks.append(next)
				last = next
	return _cracks

func _air(at: Vector2) -> void:
	var t := _now / 1000.0
	var b := beat(_now)
	var crown := at + CROWN
	# A tall black smoke leans over the land behind the crown's fire.
	Puffs.draw(self, crown + Vector2(4.0, -34.0), t * 0.55, 1.5, 0.2, 9, Color(0.13, 0.09, 0.11), 0.72, 190.0, 64.0, 1.6)
	var flick := 0.88 + 0.12 * sin(t * 9.0) * sin(t * 5.3)
	_light(crown, Vector2(330.0, 270.0) * (0.92 + 0.12 * b), Color(1.0, 0.30, 0.08, 0.34 * flick + 0.14 * b))
	_light(crown + Vector2(0.0, -4.0), Vector2(120.0, 112.0) * flick, Color(1.0, 0.72, 0.30, 0.72))
	MapSheet.fire(get_canvas_item(), crown + Vector2(0.0, 6.0), 25.0, _now)
	for i in FIRES.size():
		_light(at + FIRES[i], Vector2(70.0, 60.0) * flick, Color(1.0, 0.48, 0.14, 0.55))
		MapSheet.fire(get_canvas_item(), at + FIRES[i] + Vector2(0.0, 3.0), 8.0, _now, 370.0 * (i + 1))
	for i in EMBERS:
		var seed := GroundMath.hash01(i, 3, 61)
		var f := fposmod(t * (0.16 + 0.10 * seed) + seed * 7.0, 1.0)
		var x := (GroundMath.hash01(i, 4, 62) - 0.5) * 90.0 + sin(t * 1.7 + i) * 12.0 * f + 44.0 * f * f
		var p := crown + Vector2(x, -150.0 * f)
		MapSheet.disc(get_canvas_item(), MapSheet.LIFE, p, 2.6 * (1.0 - 0.6 * f), Color(EMBER, 0.95 * (1.0 - f) * minf(1.0, f * 8.0)))
	for i in RAVENS:
		_raven(crown, t, i)

## Ravens wheel round the crown, each on its own ring; the far half of the ring is behind the tower and drawn paler.
func _raven(crown: Vector2, t: float, i: int) -> void:
	var a := t * (0.42 + 0.09 * (i % 3)) * (1.0 if i % 2 == 0 else -1.0) + i * 1.7
	var r := 92.0 + 24.0 * (i % 4)
	var p := crown + Vector2(cos(a) * r, sin(a) * r * 0.36 - 26.0 - 15.0 * (i % 3))
	var dir := 1.0 if (sin(a) < 0.0) == (i % 2 == 0) else -1.0
	var flap := sin(t * 9.0 + i * 2.0) if fposmod(t * 0.3 + i * 0.37, 1.0) > 0.4 else 0.25
	var s := 8.5 + 1.5 * (i % 3)
	var frame := clampi(roundi((flap + 1.0) * 0.5 * (MapSheet.RAVENS - 1)), 0, MapSheet.RAVENS - 1)
	# A negative width turns the picture round.
	MapSheet.draw(get_canvas_item(), MapSheet.LIFE, "raven_%d" % frame, Rect2(p - Vector2(1.95, 1.0) * s, Vector2(3.9 * dir, 2.0) * s), Color(1.0, 1.0, 1.0, 0.95 if sin(a) > 0.0 else 0.7))
