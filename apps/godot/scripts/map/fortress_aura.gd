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
var under := false
var _now := 0.0
var _view := Rect2()
var _zoom := 1.0
var _glow: GradientTexture2D
var _drawn := false
## How many fortresses the last drawing had (tests).
var drawn := 0

func setup(m: WorldMap, below: bool) -> void:
	map = m
	under = below
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.4, Color(1, 1, 1, 0.45))
	_glow = GradientTexture2D.new()
	_glow.gradient = fade
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 64
	_glow.height = 64

## How hard the light beats now, 0 to 1: two quick beats and a rest.
static func beat(now_ms: float) -> float:
	var t := fposmod(now_ms / 2600.0, 1.0)
	return maxf(exp(-pow((t - 0.12) * 15.0, 2.0)), 0.7 * exp(-pow((t - 0.32) * 13.0, 2.0)))

func tick(now_ms: float, view: Rect2, view_zoom: float) -> void:
	_now = now_ms
	_view = view.grow(REACH + 60.0)
	_zoom = view_zoom
	var any := not seen().is_empty()
	if any or _drawn:
		_drawn = any
		queue_redraw()

## The fortresses in view, as world points.
func seen() -> PackedVector2Array:
	var out := PackedVector2Array()
	if map == null or map.snapshot.is_empty() or CampArt.modern or WarMap.is_far(_zoom):
		return out
	for n: Dictionary in map.snapshot.get("npcs", []):
		if String(n["kind"]) == "fortified_line":
			var at := Iso.tile_center(int(n["x"]), int(n["y"]))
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
	draw_texture_rect(_glow, Rect2(at - size * 0.5, size), false, color)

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
	# Cracks in the ground that glow with the beat.
	for i in 11:
		var a := TAU * (i + GroundMath.hash01(i, 5, 71) * 0.7) / 11.0
		var from := Vector2(cos(a), sin(a) * 0.5) * 205.0
		var way := Vector2(cos(a), sin(a) * 0.5)
		var side := Vector2(-way.y, way.x)
		var pts := PackedVector2Array([at + from])
		for j in 3:
			pts.append(at + from + way * 26.0 * (j + 1) + side * (GroundMath.hash01(i, j, 72) - 0.5) * 26.0)
		draw_polyline(pts, Color(0.12, 0.03, 0.03, 0.8), 5.0)
		draw_polyline(pts, Color(1.0, 0.42, 0.14, 0.45 + 0.45 * b), 2.0)

func _air(at: Vector2) -> void:
	var t := _now / 1000.0
	var b := beat(_now)
	var crown := at + CROWN
	# A tall black smoke leans over the land behind the crown's fire.
	Puffs.draw(self, crown + Vector2(4.0, -34.0), t * 0.55, 1.5, 0.2, 9, Color(0.13, 0.09, 0.11), 0.72, 190.0, 64.0, 1.6)
	var flick := 0.88 + 0.12 * sin(t * 9.0) * sin(t * 5.3)
	_light(crown, Vector2(330.0, 270.0) * (0.92 + 0.12 * b), Color(1.0, 0.30, 0.08, 0.34 * flick + 0.14 * b))
	_light(crown + Vector2(0.0, -4.0), Vector2(120.0, 112.0) * flick, Color(1.0, 0.72, 0.30, 0.72))
	_flames(crown + Vector2(0.0, 6.0), 25.0, t, 0.0)
	for i in FIRES.size():
		_light(at + FIRES[i], Vector2(70.0, 60.0) * flick, Color(1.0, 0.48, 0.14, 0.55))
		_flames(at + FIRES[i] + Vector2(0.0, 3.0), 8.0, t, 1.7 * (i + 1))
	for i in EMBERS:
		var seed := GroundMath.hash01(i, 3, 61)
		var f := fposmod(t * (0.16 + 0.10 * seed) + seed * 7.0, 1.0)
		var x := (GroundMath.hash01(i, 4, 62) - 0.5) * 90.0 + sin(t * 1.7 + i) * 12.0 * f + 44.0 * f * f
		var p := crown + Vector2(x, -150.0 * f)
		draw_circle(p, 2.6 * (1.0 - 0.6 * f), Color(EMBER, 0.95 * (1.0 - f) * minf(1.0, f * 8.0)))
	for i in RAVENS:
		_raven(crown, t, i)

## A fire of three tongues, one in the other.
func _flames(foot: Vector2, wide: float, t: float, seed: float) -> void:
	# Small shapes far from the origin lose their exactness and cannot be filled: they are drawn about their own foot.
	draw_set_transform(foot)
	for part: Array in [[1.0, Color(0.93, 0.33, 0.09, 0.95)], [0.68, Color(1.0, 0.63, 0.18, 0.97)], [0.36, Color(1.0, 0.93, 0.66)]]:
		var k: float = part[0]
		for j in 3:
			var x := (j - 1) * wide * 0.52 * k
			var high := wide * k * ((2.1 if j == 1 else 1.35) + 0.35 * sin(t * 8.0 + j * 2.1 + seed) + 0.2 * sin(t * 13.0 + j + seed))
			var lean := wide * 0.24 * sin(t * 4.6 + j + seed)
			# The body and the tip apart: a hard lean would fold them into a shape that cannot be filled.
			var left := Vector2(x - wide * 0.34 * k, -high * 0.42)
			var right := Vector2(x + wide * 0.34 * k, -high * 0.42)
			draw_colored_polygon(PackedVector2Array([Vector2(x - wide * 0.42 * k, 0.0), left, right, Vector2(x + wide * 0.42 * k, 0.0)]), part[1])
			draw_colored_polygon(PackedVector2Array([left, Vector2(x + lean, -high), right]), part[1])
	draw_set_transform(Vector2.ZERO)

## Ravens wheel round the crown, each on its own ring; the far half of the ring is behind the tower and drawn paler.
func _raven(crown: Vector2, t: float, i: int) -> void:
	var a := t * (0.42 + 0.09 * (i % 3)) * (1.0 if i % 2 == 0 else -1.0) + i * 1.7
	var r := 92.0 + 24.0 * (i % 4)
	var p := crown + Vector2(cos(a) * r, sin(a) * r * 0.36 - 26.0 - 15.0 * (i % 3))
	var dir := 1.0 if (sin(a) < 0.0) == (i % 2 == 0) else -1.0
	var flap := sin(t * 9.0 + i * 2.0) if fposmod(t * 0.3 + i * 0.37, 1.0) > 0.4 else 0.25
	var s := 8.5 + 1.5 * (i % 3)
	var c := Color(0.08, 0.06, 0.08, 0.95 if sin(a) > 0.0 else 0.7)
	var wings := PackedVector2Array()
	for x: Array in [[-1.65, 0.1, -0.15], [-0.8, 0.0, -0.55], [0.0, 0.0, 0.0], [0.8, 0.0, -0.55], [1.65, 0.1, -0.15]]:
		wings.append(p + Vector2(float(x[0]), float(x[1]) + float(x[2]) * flap) * s)
	draw_polyline(wings, c, s * 0.34, true)
	draw_line(p - Vector2(dir * s * 0.75, -s * 0.1), p + Vector2(dir * s * 0.65, 0.0), c, s * 0.42, true)
