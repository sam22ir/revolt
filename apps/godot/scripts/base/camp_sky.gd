class_name CampSky
extends Node2D
## What is in the air over the camp: the birds with their shades, and the rain. Under the hour's light, so both darken at night. The rain is two
## bundles of lines in all, however hard it falls.

const DROPS := 300
const SPLASHES := 70
## World units a second, and how far a drop is seen to fall.
const FALL := 620.0
const LONG := 26.0
const SLANT := -0.16
const DROP := Color(0.88, 0.94, 0.98, 0.62)
const SPLASH := Color(0.90, 0.96, 0.98, 0.5)
## The rain starts this far above the camp, over the land behind the top bar.
const ABOVE := 320.0

var _now_ms := 0
var _birds: Array = []
var _rain := 0.0
var _puff: Texture2D

func _init(puff: Texture2D = null) -> void:
	_puff = puff

func show_time(now_ms: int, land: String, rain: float, night: float) -> void:
	var was := not _birds.is_empty() or _rain > 0.0
	_now_ms = now_ms
	_rain = rain
	_birds = CampScenery.birds(now_ms, land, night, rain) if FigureLibrary.has("bird") else []
	if was or not _birds.is_empty() or _rain > 0.0:
		queue_redraw()

func bird_count() -> int:
	return _birds.size()

func _draw() -> void:
	for b: Dictionary in _birds:
		var at: Vector2 = b["at"]
		draw_texture_rect(_puff, Rect2(at - Vector2(9, 4), Vector2(18, 8)), false, Color(0.12, 0.09, 0.06, 0.26))
	for b: Dictionary in _birds:
		var up: Vector2 = (b["at"] as Vector2) - Vector2(0.0, CampScenery.FLIGHT)
		var frame := FigureLibrary.frame_at("bird", "walk", _now_ms, int(float(b["phase"]) * 10.0))
		draw_texture_rect_region(FigureLibrary.texture("bird", "walk"), FigureLibrary.rect("bird", "walk", up), FigureLibrary.region("bird", "walk", b["way"], frame))
	if _rain <= 0.0:
		return
	var size := CampLayout.world()
	var high := size.y + ABOVE
	var t := fposmod(_now_ms / 1000.0, 3600.0)
	var lines := PackedVector2Array()
	for i in int(DROPS * _rain):
		var fallen := t * FALL * (0.86 + 0.28 * GroundMath.hash01(i, 3, 931)) + GroundMath.hash01(i, 5, 932) * high
		var y := fposmod(fallen, high) - ABOVE
		# Another place each time round, so no drop falls in the same track.
		var x := GroundMath.hash01(i, int(fallen / high), 933) * (size.x + 200.0) - 40.0 + y * SLANT
		var from := Vector2(x, y)
		lines.append(from)
		lines.append(from + Vector2(SLANT, 1.0) * LONG)
	if lines.size() >= 2:
		draw_multiline(lines, DROP, 1.5)
	# Where they land: a small ring that opens and is gone.
	var rings := PackedVector2Array()
	for i in int(SPLASHES * _rain):
		var beat := t * 1.9 + GroundMath.hash01(i, 7, 934)
		var open := fposmod(beat, 1.0)
		var at := Vector2(GroundMath.hash01(i, int(beat), 935) * size.x, GroundMath.hash01(i, int(beat), 936) * size.y)
		var r := 1.5 + open * 5.0
		if open > 0.6:
			continue
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			rings.append(at + Vector2(cos(a), sin(a) * 0.5) * r)
			rings.append(at + Vector2(cos(a + 0.9), sin(a + 0.9) * 0.5) * r)
	if rings.size() >= 2:
		draw_multiline(rings, SPLASH, 1.1)
