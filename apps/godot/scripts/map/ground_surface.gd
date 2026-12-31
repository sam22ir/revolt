class_name GroundSurface
extends Node2D
## The land itself, over the map and the sea and desert past its edges (shaders/map_ground.gdshaderinc), from the two fields of GroundField
## and the painted grounds and rock (art/world, from tools/blender/world_land.py).
##
## Working out a pixel of the land takes some thirty looks at pictures, too many for a phone to do for the whole screen on every frame. So the
## land is painted once into tiles (GroundTiles) at exactly the size it is seen at, a tile or two a frame and a little ahead of the camera, and
## each frame draws the tiles with what moves on them: water, clouds, dust and mist. What has no tile yet is worked out in place, as before
## there were tiles, so nothing is ever missing or wrong. A new zoom, or a change of the land, gets a new sheet of tiles; the old one stays,
## scaled, until the new one is whole, then fades out over it.

const FULL: Shader = preload("res://shaders/map_ground.gdshader")
const BAKE: Shader = preload("res://shaders/map_ground_bake.gdshader")
const LIVE: Shader = preload("res://shaders/map_ground_live.gdshader")
## Tiles past the map's edge that are drawn: as far as the camera can ever see.
const BEYOND := 340.0
## Tiles painted in one frame: ahead of the camera, for what is in view, and for what a zoom out uncovers.
const AHEAD := 1
const IN_VIEW := 2
const UNCOVERED := 4
## How far past the view tiles are painted ahead, and kept, in tiles.
const MARGIN := 0.5
const KEEP := 1.5
## While the zoom moves, a new sheet waits until its scale is this far from the shown one's, or for the zoom to rest (seconds).
const DRIFT := 1.22
const DRIFT_FAR := 0.2
const REST_S := 0.09
const FADE_S := 0.14

## One sheet: the tiles painted for one scale and one state of the land.
class Sheet:
	extends RefCounted
	var scale := 1.0
	var side := 1.0
	var far := 0.0
	var version := 0
	## Vector2i -> SubViewport.
	var tiles := {}

## Draws tiles, or bare pieces of the land, given as [rect, texture or null].
class Layer:
	extends Node2D
	var pieces: Array = []
	func show_pieces(to: Array) -> void:
		if to.is_empty() and pieces.is_empty():
			return
		pieces = to
		queue_redraw()
	func _draw() -> void:
		for p: Array in pieces:
			if p[1] == null:
				draw_rect(p[0], Color.WHITE)
			else:
				draw_texture_rect(p[1], p[0], false)

## Off in tests that compare with the land worked out in place.
static var tiled := true

var _size := 0
var _full := ShaderMaterial.new()
var _bake := ShaderMaterial.new()
var _live := ShaderMaterial.new()
var _features: ImageTexture
var _far := 0.0
## Counts the changes of the land itself (roads filled in, a region freed): tiles of an older one are painted again.
var _version := 0
var _shown: Sheet
var _coming: Sheet
var _fading: Sheet
var _faded := 0.0
var _free: Array[SubViewport] = []
var _last_scale := 0.0
var _rested := 0.0
var _place := Layer.new()
var _under := Layer.new()
var _tiles := Layer.new()
var _over := Layer.new()

func _ready() -> void:
	# After the camera has moved.
	process_priority = 1000
	_full.shader = FULL
	_bake.shader = BAKE
	_live.shader = LIVE
	_put("grounds", load("res://art/world/grounds.webp"))
	_put("cliff_tex", load("res://art/world/cliff.webp"))
	_put("noise_tex", load("res://art/world/noise.png"))
	_put("hills_from", GroundField.HILLS)
	_place.material = _full
	for layer: Layer in [_place, _under, _tiles, _over]:
		if layer != _place:
			layer.material = _live
			layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(layer)

func _put(parameter: String, value: Variant) -> void:
	for m: ShaderMaterial in [_full, _bake, _live]:
		m.set_shader_parameter(parameter, value)

func _notification(what: int) -> void:
	# A phone may take the painted tiles away while the game sleeps.
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_version += 1

## A newer picture of the features (the same size), while the roads and rivers are still being drawn in.
func update_features(features: Image) -> void:
	if _features != null:
		_features.update(features)
		_version += 1

## `land` and `features` are GroundField's pictures, `lands` LandField's.
func setup(size: int, land: Image, features: Image, lands: Image) -> void:
	_size = size
	_put("map_size", float(size))
	_put("land", ImageTexture.create_from_image(land))
	_put("lands", ImageTexture.create_from_image(lands))
	_features = ImageTexture.create_from_image(features)
	_put("feature", _features)
	_version += 1

## What the coast and the far view need: the map's seed and the points its regions grew from (Country.sites).
func set_country(seed: int, sites: PackedVector2Array, cell: int) -> void:
	var p := Coast.phases(seed)
	_put("coast_x", Vector3(p[0], p[1], p[2]))
	_put("coast_y", Vector3(p[3], p[4], p[5]))
	var n := roundi(sqrt(sites.size()))
	var px := PackedFloat32Array()
	for s: Vector2 in sites:
		px.append_array([s.x, s.y])
	_put("region_sites", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGF, px.to_byte_array())))
	_put("region_n", float(n))
	_put("region_cell", float(cell))
	_version += 1

## How much the map is the chart of the whole country (0 to 1), and how much mist lies.
func set_far(share: float) -> void:
	_far = share

func set_mist(amount: float) -> void:
	_full.set_shader_parameter("mist", amount)
	_live.set_shader_parameter("mist", amount)

## The regions (id per tile) and which are liberated.
func set_regions(size: int, regions: PackedInt32Array, liberated: Dictionary) -> void:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 2)
	for i in size * size:
		bytes[i * 2] = regions[i] % 256
		bytes[i * 2 + 1] = 255 if liberated.has(regions[i]) else 0
	_put("regions", ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RG8, bytes)))
	_version += 1

func _process(delta: float) -> void:
	if _size <= 0 or not is_visible_in_tree():
		return
	var to_screen := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var view := to_screen.affine_inverse() * Rect2(Vector2.ZERO, Vector2(_screen()))
	show_view(view, to_screen.get_scale().x, delta)

## The size of the picture this is drawn into, in its own pixels.
func _screen() -> Vector2i:
	var v := get_viewport()
	return (v as Window).size if v is Window else (v as SubViewport).size

## Draws the land for `view` (world px), where a world px is `scale` device pixels.
func show_view(view: Rect2, scale: float, delta: float) -> void:
	_rested = _rested + delta if absf(scale / maxf(_last_scale, 0.0001) - 1.0) < 0.0005 else 0.0
	_last_scale = scale
	if tiled and _stands(view, scale):
		return
	if not tiled:
		_done = false
		_full.set_shader_parameter("far", _far)
		_place.show_pieces([[view, null]])
		return
	if _shown == null:
		_shown = _new_sheet(scale)
	_plan(scale)
	_paint(view)
	if _coming != null and _is_whole(_coming, view):
		_drop(_fading)
		_fading = _shown
		_faded = 0.0
		_shown = _coming
		_coming = null
	if _fading != null:
		_faded += delta
		if _faded >= FADE_S:
			_drop(_fading)
			_fading = null
	_full.set_shader_parameter("far", _shown.far)
	_live.set_shader_parameter("far", _shown.far)
	_lay(view, scale)
	_done = is_settled() and _is_whole(_shown, view.grow(_shown.side * MARGIN))
	_done_cells = _cells(view)

var _done := false
var _done_cells: Array = []

## The cells the view and the edge kept ahead of it touch.
func _cells(view: Rect2) -> Array:
	var side := _shown.side
	var far := view.grow(side * MARGIN)
	return [Vector2i((view.position / side).floor()), Vector2i((view.end / side).ceil()), Vector2i((far.position / side).floor()), Vector2i((far.end / side).ceil())]

## Whether the last frame's drawing still holds: all painted, nothing changed, and the view over the same tiles.
func _stands(view: Rect2, scale: float) -> bool:
	return _done and _shown.version == _version and absf(_far - _shown.far) < 0.004 and GroundTiles.drift(scale, _shown.scale) < 1.0005 and _cells(view) == _done_cells

func _new_sheet(scale: float) -> Sheet:
	var s := Sheet.new()
	s.scale = scale
	s.side = GroundTiles.side_of(scale)
	s.far = _far
	s.version = _version
	return s

## Begins a new sheet when the shown one no longer fits.
func _plan(scale: float) -> void:
	if _coming != null:
		# A fast pinch left it behind.
		if _coming.scale / scale > 1.35 or scale / _coming.scale > 1.7:
			_drop(_coming)
			_coming = null
		else:
			return
	var same := GroundTiles.drift(scale, _shown.scale) < 1.0005 and absf(_far - _shown.far) < 0.004
	if same and _shown.version == _version:
		return
	if same or _rested >= REST_S or GroundTiles.drift(scale, _shown.scale) > DRIFT or absf(_far - _shown.far) > DRIFT_FAR:
		_coming = _new_sheet(scale)

## Paints the tiles of this frame.
func _paint(view: Rect2) -> void:
	var sheet := _shown if _coming == null else _coming
	_bake.set_shader_parameter("far", sheet.far)
	var left := IN_VIEW
	if _coming != null:
		# First what no tile covers.
		var bare := _bare(_shown, view)
		if not bare.is_empty():
			left = UNCOVERED
			for cell in GroundTiles.cells_in(view, sheet.side):
				if left > 0 and not sheet.tiles.has(cell) and _touches(GroundTiles.rect_of(cell, sheet.side), bare):
					_paint_tile(sheet, cell)
					left -= 1
			left = mini(left, IN_VIEW)
	for cell in GroundTiles.cells_in(view, sheet.side):
		if left > 0 and not sheet.tiles.has(cell):
			_paint_tile(sheet, cell)
			left -= 1
	if _coming != null or left < IN_VIEW:
		return
	# Nothing was missing: go a little ahead of the camera, and let go of what is far behind it.
	var ahead := AHEAD
	for cell in GroundTiles.cells_in(view.grow(sheet.side * MARGIN), sheet.side):
		if ahead > 0 and not sheet.tiles.has(cell):
			_paint_tile(sheet, cell)
			ahead -= 1
	var kept := view.grow(sheet.side * KEEP)
	for cell: Vector2i in sheet.tiles.keys():
		if not kept.intersects(GroundTiles.rect_of(cell, sheet.side)):
			_let_go(sheet.tiles[cell])
			sheet.tiles.erase(cell)

func _touches(rect: Rect2, others: Array[Rect2]) -> bool:
	for o in others:
		if rect.intersects(o):
			return true
	return false

## The parts of `view` that `sheet` has no tile for.
func _bare(sheet: Sheet, view: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for cell in GroundTiles.cells_in(view, sheet.side):
		if not sheet.tiles.has(cell):
			out.append(GroundTiles.rect_of(cell, sheet.side))
	return out

func _is_whole(sheet: Sheet, view: Rect2) -> bool:
	for cell in GroundTiles.cells_in(view, sheet.side):
		if not sheet.tiles.has(cell):
			return false
	return true

func _paint_tile(sheet: Sheet, cell: Vector2i) -> void:
	var v: SubViewport = _free.pop_back() if not _free.is_empty() else _new_tile()
	var rect := GroundTiles.rect_of(cell, sheet.side)
	v.canvas_transform = Transform2D(0.0, Vector2(sheet.scale, sheet.scale), 0.0, -Vector2(cell) * GroundTiles.TILE)
	(v.get_child(0) as Layer).show_pieces([[rect, null]])
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	sheet.tiles[cell] = v

func _new_tile() -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(GroundTiles.TILE, GroundTiles.TILE)
	v.disable_3d = true
	v.transparent_bg = true
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var piece := Layer.new()
	piece.material = _bake
	v.add_child(piece)
	add_child(v)
	return v

func _let_go(v: SubViewport) -> void:
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_free.append(v)

func _drop(sheet: Sheet) -> void:
	if sheet == null:
		return
	for v: SubViewport in sheet.tiles.values():
		_let_go(v)
	sheet.tiles.clear()

## Lays the sheets over each other: the bare land, the coming sheet, the shown one, and the one that fades out.
func _lay(view: Rect2, scale: float) -> void:
	var bare: Array = []
	var under: Array = []
	if _coming == null:
		for r in _bare(_shown, view):
			bare.append([r, null])
	else:
		for r in _bare(_shown, view):
			for cell in GroundTiles.cells_in(r.intersection(view), _coming.side):
				var part := GroundTiles.rect_of(cell, _coming.side)
				if _coming.tiles.has(cell):
					var piece := [part, (_coming.tiles[cell] as SubViewport).get_texture()]
					if not under.has(piece):
						under.append(piece)
				else:
					bare.append([part.intersection(r), null])
	_place.show_pieces(bare)
	_under.show_pieces(under)
	_tiles.show_pieces(_pieces(_shown, view))
	_over.show_pieces(_pieces(_fading, view) if _fading != null else [])
	_over.modulate.a = 1.0 - clampf(_faded / FADE_S, 0.0, 1.0)
	# At its own size a tile's pixels are the screen's, one for one: no smoothing between them.
	_tiles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if GroundTiles.drift(scale, _shown.scale) < 1.0005 else CanvasItem.TEXTURE_FILTER_LINEAR

func _pieces(sheet: Sheet, view: Rect2) -> Array:
	var out: Array = []
	for cell in GroundTiles.cells_in(view, sheet.side):
		if sheet.tiles.has(cell):
			out.append([GroundTiles.rect_of(cell, sheet.side), (sheet.tiles[cell] as SubViewport).get_texture()])
	return out

## Whether the view is all painted at its own size, with nothing under way (tests and tools).
func is_settled() -> bool:
	return _shown != null and _coming == null and _fading == null and _shown.version == _version and _place.pieces.is_empty() and GroundTiles.drift(_last_scale, _shown.scale) < 1.0005

func tile_count() -> int:
	return get_child_count() - 4
