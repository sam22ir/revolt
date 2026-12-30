class_name ShoreView
extends Node2D
## What stands and sails past the map's edges (Shores): the desert's palms and rocks as one batch, and fishing boats that ride the sea.

## How far a boat sails to and fro, in tiles, and how long that takes.
const REACH := 1.6
const PERIOD := 46.0

var _size := 0
var _art: WorldArt
var _desert := PropLayer.new()
var _coast := PropLayer.new()
var _caravans: Array = []
var _walkers := Node2D.new()
var _boats: Array = []
var _sails := Node2D.new()
var _view := Rect2()

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sails.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sails.draw.connect(_draw_boats)
	add_child(_sails)
	add_child(_coast)
	_walkers.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_walkers.draw.connect(_draw_caravans)
	add_child(_desert)
	add_child(_walkers)

func setup(size: int, art: WorldArt, phases: PackedFloat32Array, sights: Array) -> void:
	_size = size
	_art = art
	_desert.build(size, Shores.desert_props(size), art, {})
	_coast.build(size, Shores.coast_props(size, phases, sights), art, {})
	_boats = Shores.boats(size, phases)
	_caravans = Shores.caravans(size)
	_sails.queue_redraw()

func prop_layer() -> PropLayer:
	return _desert

func set_props_visible(shown: bool) -> void:
	visible = shown

## The camera's view (world px): boats are drawn again only while one is in it.
func set_view(view: Rect2) -> void:
	_view = view.grow(80.0)

func _process(_delta: float) -> void:
	if not visible:
		return
	if boats_in(_view) > 0:
		_sails.queue_redraw()
	_walkers.queue_redraw()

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
		var f: Dictionary = _art.atlas["frames"][_art.frame_of("boat", b["pick"], b["land"])]
		var bob := sin(now * 1.3 + float(b["phase"]) * 3.0)
		_sails.draw_set_transform(p + Vector2(0.0, bob * 1.4), bob * 0.03, Vector2.ONE * _art.scale)
		_sails.draw_texture_rect_region(_art.atlas["texture"], Rect2(-float(f["ax"]), -float(f["ay"]), f["w"], f["h"]), Rect2(f["x"], f["y"], f["w"], f["h"]))
	_sails.draw_set_transform(Vector2.ZERO)

## A caravan's pace, in tiles a second, and how many pictures its step has.
const PACE := 0.34
const STEP_FRAMES := 4

## Where a caravan is at `now` seconds: {at (tiles), fade}. It walks one way, coming out of the haze and going into it.
static func caravan_at(c: Dictionary, now: float) -> Dictionary:
	var long := float(c["long"])
	var gone := fposmod(now * PACE + float(c["phase"]) * long, long)
	return {"at": c["at"] + c["along"] * gone, "fade": smoothstep(0.0, 1.6, minf(gone, long - gone))}

func _draw_caravans() -> void:
	if _art == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for c: Dictionary in _caravans:
		var where := caravan_at(c, now)
		var p := Iso.tile_to_world(where["at"].x, where["at"].y)
		if not _view.grow(140.0).has_point(p):
			continue
		var f: Dictionary = _art.atlas["frames"][_art.frames_of("caravan")[int(now * 5.0 + float(c["phase"]) * 9.0) % STEP_FRAMES]]
		# The picture walks along +x of the grid, down to the right; along +y it is its mirror.
		_walkers.draw_set_transform(p, 0.0, Vector2((1.0 if c["along"].x > 0.0 else -1.0), 1.0) * _art.scale * 1.2)
		_walkers.draw_texture_rect_region(_art.atlas["texture"], Rect2(-float(f["ax"]), -float(f["ay"]), f["w"], f["h"]), Rect2(f["x"], f["y"], f["w"], f["h"]), Color(1, 1, 1, where["fade"]))
	_walkers.draw_set_transform(Vector2.ZERO)
