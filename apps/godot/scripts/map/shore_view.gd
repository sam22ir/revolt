class_name ShoreView
extends Node2D
## What stands and sails past the map's edges (Shores): the desert's palms and rocks as one batch, and fishing boats that ride the sea.

## How far a boat sails to and fro, in tiles, and how long that takes.
const REACH := 1.6
const PERIOD := 46.0

var _size := 0
var _art: WorldArt
var _desert := PropLayer.new()
var _boats: Array = []
var _sails := Node2D.new()
var _view := Rect2()

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sails.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sails.draw.connect(_draw_boats)
	add_child(_sails)
	add_child(_desert)

func setup(size: int, art: WorldArt) -> void:
	_size = size
	_art = art
	_desert.build(size, Shores.desert_props(size), art, {})
	_boats = Shores.boats(size)
	_sails.queue_redraw()

func prop_layer() -> PropLayer:
	return _desert

func set_props_visible(shown: bool) -> void:
	visible = shown

## The camera's view (world px): boats are drawn again only while one is in it.
func set_view(view: Rect2) -> void:
	_view = view.grow(80.0)

func _process(_delta: float) -> void:
	if visible and boats_in(_view) > 0:
		_sails.queue_redraw()

func boats_in(rect: Rect2) -> int:
	var n := 0
	for b: Dictionary in _boats:
		if rect.has_point(Iso.tile_to_world(b["at"].x, b["at"].y)):
			n += 1
	return n

func _draw_boats() -> void:
	if _art == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for b: Dictionary in _boats:
		var swing := sin(now * TAU / PERIOD + float(b["phase"]))
		var t: Vector2 = b["at"] + b["along"] * REACH * swing
		var p := Iso.tile_to_world(t.x, t.y)
		if _view.has_area() and not _view.has_point(p):
			continue
		var f: Dictionary = _art.atlas["frames"][_art.frame_of("boat", b["pick"])]
		var bob := sin(now * 1.3 + float(b["phase"]) * 3.0)
		_sails.draw_set_transform(p + Vector2(0.0, bob * 1.4), bob * 0.03, Vector2.ONE * _art.scale)
		_sails.draw_texture_rect_region(_art.atlas["texture"], Rect2(-float(f["ax"]), -float(f["ay"]), f["w"], f["h"]), Rect2(f["x"], f["y"], f["w"], f["h"]))
	_sails.draw_set_transform(Vector2.ZERO)
