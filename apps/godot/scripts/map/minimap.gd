class_name Minimap
extends Control
## A small painting of the whole country in its own orientation, between the sea and the desert (MapPicture): region borders with the
## liberated ones lit, targets, camps, alliance HQs and the player's base, and an outline of what the camera shows. Never mirrored in Arabic,
## since the map does not flip either. A tap jumps the camera to the tile under it.

signal jump(tile: Vector2i)

## Width in mockup px; the diamond is half as tall.
const WIDTH := 150.0
const HELD := Color("c3ad62")
## Held land is a little duller; a liberated region is bright, inside a gold border.
## The land is shown quieter than it is, washed in the colour of who holds it.
const HELD_WASH := Color("c98a63")
const FREE_WASH := Color("6fa557")
const PAPER_WASH := Color("e3cfa2")
const LIBERATED := Color("f2c14a")
const BORDER := Color("3a2a1e")
const SEA := Color("2f7384")
const SEA_FAR := Color("1f5468")
const DESERT := Color("dfae6c")
const DESERT_FAR := Color("c18f55")
const COAST := Color("f0e2bd")
const PAPER := Color("f4ead6")
const NPC_STRONG := Color("c02418")
const OTHER_BASE := Color("a7b6c2")
const ALLY := Color("2f9e8f")
const HQ_OTHER := Color("6a55a8")

var _snap: Dictionary = {}
var _regions := PackedInt32Array()
var _base_key := ""
var _texture: ImageTexture
## The camera's view as four tile points (fractional), or empty.
var _view: Array = []
var _sight := Control.new()

func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	custom_minimum_size = Vector2(HudTheme.px(WIDTH), HudTheme.px(WIDTH) / 2.0)
	tooltip_text = ""
	_sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sight.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sight.draw.connect(_draw_sight)
	add_child(_sight)

func width_px() -> float:
	return custom_minimum_size.x

## New map data: rebakes the regions only when the map or the liberated set changed. `regions` is the region id per tile
## (WorldMap.region_grid); empty computes it here, which is slower. `picture` is the land, one px a tile (WorldMap.land_picture).
func set_snapshot(snap: Dictionary, now_ms: int, regions := PackedInt32Array(), picture: Image = null) -> void:
	_snap = snap
	if snap.is_empty():
		return
	var seed := int(snap["terrainSeed"])
	var size := int(snap["size"])
	var held := Balance.liberated_regions(snap.get("liberations", []), now_ms).keys()
	held.sort()
	var key := "%s|%d|%d|%s|%s" % [snap.get("map", ""), seed, size, held, picture != null]
	if key != _base_key:
		_base_key = key
		_bake(seed, size, held, regions, picture)
	queue_redraw()

## Where the camera looks, as the four corners of the free band in tile coordinates.
func set_view(corners: Array) -> void:
	_view = corners
	_sight.queue_redraw()

## Texels per tile of the baked picture: enough for a thin border line once it is drawn as a diamond.
const TEXELS := 4

## The regions in tile space (TEXELS per tile, one rectangle per tile and per border), drawn as the diamond by _draw's transform.
func _bake(seed: int, size: int, liberated: Array, regions: PackedInt32Array, picture: Image = null) -> void:
	if regions.size() == size * size:
		_regions = regions
	else:
		var cell := int(Balance.data()["map"]["regionCell"])
		_regions.resize(size * size)
		for y in size:
			for x in size:
				_regions[y * size + x] = MapMath.region_at(seed, x, y, size, cell)
	var image := Image.create_empty(size * TEXELS, size * TEXELS, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var id := _regions[y * size + x]
			var land := (picture.get_pixel(x, y) if picture != null else HELD).lerp(PAPER_WASH, 0.20)
			image.fill_rect(Rect2i(x * TEXELS, y * TEXELS, TEXELS, TEXELS), land.lerp(FREE_WASH if liberated.has(id) else HELD_WASH, 0.55 if liberated.has(id) else 0.30))
	for y in size:
		for x in size:
			var id := _regions[y * size + x]
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var nx := x + step.x
				var ny := y + step.y
				if nx >= size or ny >= size:
					continue
				var other := _regions[ny * size + nx]
				if other == id:
					continue
				var free := liberated.has(id) or liberated.has(other)
				var c := LIBERATED if free else BORDER
				if not free:
					# A thin line: the land under it still shows.
					c = image.get_pixel(nx * TEXELS, ny * TEXELS).lerp(BORDER, 0.82)
				if step.x == 1:
					image.fill_rect(Rect2i(nx * TEXELS - 1, y * TEXELS, 2, TEXELS), c)
				else:
					image.fill_rect(Rect2i(x * TEXELS, ny * TEXELS - 1, TEXELS, 2), c)
	_texture = ImageTexture.create_from_image(image)

func _draw() -> void:
	if _texture == null or _snap.is_empty():
		return
	var w := width_px()
	var size := int(_snap["size"])
	# The sea past the two upper edges and the lower right one, the desert under the lower left one.
	var top := PackedColorArray([SEA_FAR, SEA_FAR, SEA, SEA])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, w / 4.0), Vector2(0.0, w / 4.0)]), top)
	draw_polygon(PackedVector2Array([Vector2(0.0, w / 4.0), Vector2(w / 2.0, w / 4.0), Vector2(w / 2.0, w / 2.0), Vector2(0.0, w / 2.0)]), PackedColorArray([DESERT, DESERT, DESERT_FAR, DESERT_FAR]))
	draw_polygon(PackedVector2Array([Vector2(w / 2.0, w / 4.0), Vector2(w, w / 4.0), Vector2(w, w / 2.0), Vector2(w / 2.0, w / 2.0)]), PackedColorArray([SEA, SEA, SEA_FAR, SEA_FAR]))
	# Tile space to the diamond: x grows down-right, y down-left, the top corner at the middle of the top edge.
	draw_set_transform_matrix(Transform2D(Vector2(w / (2.0 * size), w / (4.0 * size)), Vector2(-w / (2.0 * size), w / (4.0 * size)), Vector2(w / 2.0, 0.0)))
	draw_texture_rect(_texture, Rect2(0, 0, size, size), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_polyline(PackedVector2Array([Vector2(0.0, w / 4.0), Vector2(w / 2.0, 0.0), Vector2(w, w / 4.0), Vector2(w / 2.0, w / 2.0)]), COAST, HudTheme.px(1.0), true)
	var frame := Rect2(0.0, 0.0, w, w / 2.0)
	draw_rect(frame, Color(0.15, 0.1, 0.07, 0.95), false, HudTheme.px(3.0))
	draw_rect(frame, HudTheme.BRASS, false, HudTheme.px(1.2))
	var at := func(x: int, y: int) -> Vector2: return MinimapMath.tile_to_minimap(size, x + 0.5, y + 0.5, w)
	# Dots shrink on a bigger map, so hundreds of targets do not cover it.
	var r := w / 132.0 * 0.75 * clampf(sqrt(64.0 / maxf(size, 1)), 0.5, 1.0)
	# Only the great forts: hundreds of posts would cover the land they stand on, and every region has its stronghold.
	for n: Dictionary in _snap.get("npcs", []):
		var wide := WarMap.fort_px(n)
		if wide <= 0.0 or String(n["kind"]) != "garrison":
			continue
		var p: Vector2 = at.call(int(n["x"]), int(n["y"]))
		var half := (2.7 if String(n["kind"]) == "garrison" and wide > 30.0 else 1.9) * w / 132.0
		var keep := PackedVector2Array([p + Vector2(-half, half * 0.8), p + Vector2(-half, -half * 0.7), p + Vector2(-half * 0.34, -half * 0.25), p + Vector2(0.0, -half * 1.1), p + Vector2(half * 0.34, -half * 0.25), p + Vector2(half, -half * 0.7), p + Vector2(half, half * 0.8)])
		draw_colored_polygon(keep, NPC_STRONG)
		keep.append(keep[0])
		draw_polyline(keep, Color(0.12, 0.05, 0.03, 0.9), 0.55 * w / 132.0, true)
	var mine: Dictionary = {}
	for b: Dictionary in _snap.get("bases", []):
		if b.get("mine", false):
			mine = b
	for c: Dictionary in NeighbourModel.camps(_snap):
		draw_circle(at.call(int(c["x"]), int(c["y"])), 1.7 * r, NeighbourModel.color(int(c["ally"])))
	for b: Dictionary in _snap.get("bases", []):
		if b.get("mine", false):
			continue
		var ally: bool = not mine.is_empty() and b.get("alliance") != null and b.get("alliance") == mine.get("alliance")
		draw_circle(at.call(int(b["x"]), int(b["y"])), (2.2 if ally else 2.0) * r, ALLY if ally else OTHER_BASE)
	for q: Dictionary in _snap.get("hqs", []):
		var p: Vector2 = at.call(int(q["x"]), int(q["y"]))
		draw_rect(Rect2(p - Vector2.ONE * 1.6 * r, Vector2.ONE * 3.2 * r), ALLY if q.get("mine", false) else HQ_OTHER)
	if not mine.is_empty():
		var p: Vector2 = at.call(int(mine["x"]), int(mine["y"]))
		# The player's own camp: a flag that is found at a glance, whatever the map's size.
		var own := w / 132.0
		draw_circle(p, 3.4 * own, Color(PAPER, 0.95))
		draw_arc(p, 3.4 * own, 0.0, TAU, 18, BORDER, 0.8 * own, true)
		FlagCloth.speck(self, p, 5.4 * own)
## The free band of the screen, in a node of its own: it moves with the camera, and the rest need not be drawn again for it.
func _draw_sight() -> void:
	var w := width_px()
	var size := int(_snap.get("size", 0))
	if _view.size() == 4 and size > 0 and _texture != null:
		var pts := PackedVector2Array()
		for c: Vector2 in _view:
			pts.append(MinimapMath.tile_to_minimap(size, c.x, c.y, w))
		pts.append(pts[0])
		_sight.draw_polyline(pts, Color(BORDER, 0.8), HudTheme.px(2.4), true)
		_sight.draw_polyline(pts, PAPER, HudTheme.px(1.3), true)

func _gui_input(event: InputEvent) -> void:
	# A touch arrives as an emulated mouse press too (the project default), so only the press is read.
	var press: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not press or _snap.is_empty():
		return
	var t := MinimapMath.minimap_to_tile(int(_snap["size"]), event.position, width_px())
	accept_event()
	if t.x >= 0:
		jump.emit(t)
