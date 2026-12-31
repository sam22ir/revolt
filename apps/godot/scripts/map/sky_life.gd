class_name SkyLife
extends Node2D
## What moves in the air over the map: small flocks of birds by day, with their shadows on the ground. Everything follows from the place and
## the time; only what the camera sees is drawn.

## A flock belongs to a square of sky this wide and flies over it, over and over.
const CELL := 1500.0
## Of the squares, how many have a flock.
const SHARE := 0.62
const SPEED := 74.0
const HEIGHT := 150.0

var _beat := MapBeat.new(0.5)
var _now := 0.0
var _view := Rect2()
var _day := 1.0
var _zoom := 1.0
## How many birds the last drawing had (tests).
var drawn := 0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func tick(now_ms: float, view: Rect2, night: float, zoom: float) -> void:
	_now = now_ms
	_view = view.grow(260.0)
	_day = 1.0 - smoothstep(0.1, 0.5, night)
	_zoom = zoom
	if _beat.due(now_ms, view, zoom):
		queue_redraw()

## The flock of the square (cx, cy) at `now_ms`: {at, heading, birds}, or {} when it has none.
static func flock(cx: int, cy: int, now_ms: float) -> Dictionary:
	if GroundMath.hash01(cx, cy, 501) > SHARE:
		return {}
	var turn := (GroundMath.hash01(cx, cy, 502) - 0.5) * 1.1 + (PI if GroundMath.hash01(cx, cy, 503) < 0.5 else 0.0)
	var heading := Vector2.from_angle(turn)
	var far := CELL * 1.5
	var gone := fposmod(now_ms / 1000.0 * SPEED + GroundMath.hash01(cx, cy, 504) * far, far) - far * 0.5
	var middle := Vector2((cx + 0.5) * CELL, (cy + 0.5) * CELL * 0.7)
	return {"at": middle + heading * gone, "heading": heading, "birds": 4 + int(GroundMath.hash01(cx, cy, 505) * 5.0), "fade": 1.0 - smoothstep(0.38, 0.5, absf(gone) / far)}

func _draw() -> void:
	drawn = 0
	if not _view.has_area() or _day <= 0.01 or _zoom < 0.4:
		return
	for cy in range(floori(_view.position.y / (CELL * 0.7)) - 1, floori(_view.end.y / (CELL * 0.7)) + 2):
		for cx in range(floori(_view.position.x / CELL) - 1, floori(_view.end.x / CELL) + 2):
			var f := flock(cx, cy, _now)
			if f.is_empty() or not _view.has_point(f["at"]):
				continue
			var fade: float = f["fade"] * _day
			var heading: Vector2 = f["heading"]
			var side := heading.orthogonal()
			for i in int(f["birds"]):
				var row := (i + 1) / 2
				var hand := 1.0 if i % 2 == 0 else -1.0
				var at: Vector2 = f["at"] - heading * row * 25.0 + side * hand * row * 17.0 + Vector2(sin(_now / 900.0 + i * 2.0), cos(_now / 1100.0 + i)) * 4.0
				_bird(at, _now / 1000.0 * 7.5 + i * 1.3, fade)
				drawn += 1

## A stork from above and behind: two wings that beat, white with dark tips, and a shadow on the land below.
func _bird(at: Vector2, beat: float, fade: float) -> void:
	# They glide between beats.
	var lift := sin(beat) * 6.0 * smoothstep(-0.2, 0.5, sin(beat * 0.13))
	var up := at - Vector2(0.0, HEIGHT)
	var frame := clampi(roundi((lift + 6.0) / 12.0 * (MapSheet.STORKS - 1)), 0, MapSheet.STORKS - 1)
	MapSheet.draw(get_canvas_item(), MapSheet.LIFE, "stork_%d" % frame, Rect2(up - Vector2(19.0, 10.0), Vector2(38.0, 20.0)), Color(1.0, 1.0, 1.0, fade))
	MapSheet.draw(get_canvas_item(), MapSheet.LIFE, "stork_shade", Rect2(at + Vector2(70.0, 26.0) - Vector2(16.0, 5.0), Vector2(32.0, 10.0)), Color(1.0, 1.0, 1.0, 0.16 * fade))
