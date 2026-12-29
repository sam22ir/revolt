class_name MapLights
extends Node2D
## The lamps of the map after dark: a warm pool of light over every camp, village, hall and post the camera sees. Nothing by day.

const WARM := Color(1.0, 0.66, 0.30)
## Below this much night nothing is lit.
const FROM := 0.15

var map: WorldMap
var _night := 0.0
var _view := Rect2()
var _now := 0.0
var _glow: GradientTexture2D
## How many lamps the last drawing had (tests).
var drawn := 0

func setup(m: WorldMap) -> void:
	map = m
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.35, Color(1, 1, 1, 0.42))
	_glow = GradientTexture2D.new()
	_glow.gradient = fade
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 64
	_glow.height = 64
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add

## `night` is 0 by day, 1 at night (CampDay.light).
func tick(now_ms: float, view: Rect2, night: float) -> void:
	var was := _night
	_now = now_ms
	_view = view.grow(160.0)
	_night = night
	if night >= FROM or was >= FROM:
		queue_redraw()

func _draw() -> void:
	drawn = 0
	if map == null or map.snapshot.is_empty() or _night < FROM:
		return
	var snap := map.snapshot
	for b: Dictionary in snap["bases"]:
		_lamp(Iso.tile_to_world(float(b["x"]) + 1.0, float(b["y"]) + 1.0), 230.0, 0.62)
	for v: Dictionary in VillageModel.villages(snap):
		_lamp(Iso.tile_center(int(v["x"]), int(v["y"])), 170.0, 0.52)
	for h: Dictionary in snap["hqs"]:
		_lamp(Iso.tile_center(int(h["x"]), int(h["y"])), 180.0, 0.55)
	for n: Dictionary in snap["npcs"]:
		_lamp(Iso.tile_center(int(n["x"]), int(n["y"])), 110.0, 0.36)

func _lamp(at: Vector2, wide: float, strength: float) -> void:
	if not _view.has_point(at):
		return
	drawn += 1
	var flicker := 1.0 + 0.06 * sin(_now / 170.0 + at.x) * sin(_now / 410.0 + at.y)
	var size := Vector2(wide, wide * 0.62) * flicker
	draw_texture_rect(_glow, Rect2(at - size * 0.5 - Vector2(0.0, 8.0), size), false, Color(WARM, strength * _night))
