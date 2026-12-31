class_name MapSheet
extends RefCounted
## The two shared pictures the world map is drawn from over its ground (tools/map_sheet.py): `places` with every place, its discs, plates and
## letters, and `life` with smoke, fire, flags, birds and light. What comes one after the other from the same picture reaches the graphics
## card as one order, however much it is; a circle, a polygon or a picture of its own in between costs one each, and a phone has few to
## spend. So the map's layers draw with these. `on` is a canvas item's RID (CanvasItem.get_canvas_item), so what stands on the map can have
## items of its own without a node for each (MapOverlay).

const PLACES := "places"
const LIFE := "life"
const DATA_PATH := "res://data/map-sheet.json"
## Frames of the fire and of a cloth in the wind, and how long each takes to come round, in ms.
const FRAMES := 32
const FIRE_MS := 1600.0
const CLOTH_MS := TAU * 260.0
const RAVENS := 9
const STORKS := 13
## A plate's height and the width of its caps, in world px; its picture has PLATE_PX px for one and a middle PLATE_MIDDLE wide.
const PLATE_HIGH := 26.0
const PLATE_CAP := 13.0
const PLATE_MIDDLE := 4.0
const PLATE_PX := 4.0
## A disc's picture is this much wider than the disc: it has a clear rim.
const DISC_RIM_PLACES := 256.0 / 252.0
const DISC_RIM_LIFE := 128.0 / 124.0

static var _data := {}
static var _textures := {}
## {sheet: {name: Rect2}}
static var _spots := {}
static var _pieces := {}
## {text: [[code, x], ...]} at one px of letter height, and null for a text with a letter the sheet lacks.
static var _texts := {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		for sheet: String in _data["sheets"]:
			_spots[sheet] = {}
			for name: String in _data["sheets"][sheet]:
				var r: Array = _data["sheets"][sheet][name]
				_spots[sheet][name] = Rect2(r[0], r[1], r[2], r[3])
	return _data

static func texture(sheet: String) -> Texture2D:
	if not _textures.has(sheet):
		_textures[sheet] = load("res://art/world/%s.webp" % sheet)
	return _textures[sheet]

static var _rids := {}

static func _rid(sheet: String) -> RID:
	if not _rids.has(sheet):
		_rids[sheet] = texture(sheet).get_rid()
	return _rids[sheet]

static func has(sheet: String, name: String) -> bool:
	data()
	return (_spots[sheet] as Dictionary).has(name)

static func region(sheet: String, name: String) -> Rect2:
	data()
	return _spots[sheet][name]

## A place's picture by itself, for whoever wants a texture.
static func piece(name: String) -> AtlasTexture:
	if not _pieces.has(name):
		var t := AtlasTexture.new()
		t.atlas = texture(PLACES)
		t.region = region(PLACES, name)
		_pieces[name] = t
	return _pieces[name]

static func draw(on: RID, sheet: String, name: String, rect: Rect2, color := Color.WHITE) -> void:
	if _data.is_empty():
		data()
	RenderingServer.canvas_item_add_texture_rect_region(on, rect, _rid(sheet), _spots[sheet][name], color)

## A filled circle, or an oval with `flat` below 1; a ring with the `picture` "ring" (`places` has it).
static func disc(on: RID, sheet: String, at: Vector2, radius: float, color: Color, flat := 1.0, picture := "disc") -> void:
	var half := Vector2(radius, radius * flat) * (DISC_RIM_PLACES if sheet == PLACES else DISC_RIM_LIFE)
	draw(on, sheet, picture, Rect2(at - half, half * 2.0), color)

## A name plate `wide` world px across, its upper edge's middle at `top`: a rim in `color` round a dark ground.
static func plate(on: RID, top: Vector2, wide: float, color: Color, ground: Color) -> void:
	for part: Array in [["plate_fill", ground], ["plate_ring", color]]:
		var from := region(PLACES, part[0])
		var x := top.x - wide * 0.5
		var cap := PLATE_CAP * PLATE_PX
		var middle := wide - PLATE_CAP * 2.0
		for slice: Array in [[0.0, cap, x, PLATE_CAP], [cap, PLATE_MIDDLE * PLATE_PX, x + PLATE_CAP, middle], [cap + PLATE_MIDDLE * PLATE_PX, cap, x + PLATE_CAP + middle, PLATE_CAP]]:
			RenderingServer.canvas_item_add_texture_rect_region(on, Rect2(slice[2], top.y, slice[3], PLATE_HIGH), _rid(PLACES), Rect2(from.position + Vector2(slice[0], 0.0), Vector2(slice[1], from.size.y)), part[1])

## Writes `text` with the middle of its line at `at`, in the letters of the sheet; false when it has one the sheet lacks (an Arabic name).
static func write(on: RID, font: Font, text: String, at: Vector2, size: float, color: Color) -> bool:
	if not _texts.has(text):
		_texts[text] = _laid(font, text)
	if _texts[text] == null:
		return false
	var line: Array = _texts[text]
	var k := size / float(data()["glyphPx"])
	var from := at - Vector2(float(line[0]) * k * 0.5, 0.0)
	var sheet := _rid(PLACES)
	for g: Array in line[1]:
		var spot: Rect2 = g[0]
		RenderingServer.canvas_item_add_texture_rect_region(on, Rect2(from + (g[1] as Vector2) * k, spot.size * k), sheet, spot, color)
	return true

## [how wide, [[its spot, where from the line's start], ...]] in the px of the sheet's letters, or null.
static func _laid(font: Font, text: String) -> Variant:
	var px := int(data()["glyphPx"])
	var out: Array = []
	for i in text.length():
		var code := text.unicode_at(i)
		if code == 32:
			continue
		var name := "glyph_%d" % code
		if not has(PLACES, name):
			return null
		var off: Array = data()["glyphs"][str(code)]
		out.append([region(PLACES, name), Vector2(font.get_string_size(text.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + float(off[0]), float(off[1]))])
	return [font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, out]

## A fire `wide` world px across at its foot (FortressAura), `late` ms out of step with the others.
static func fire(on: RID, foot: Vector2, wide: float, now_ms: float, late := 0.0) -> void:
	var k := wide / 25.0
	var frame := int(fposmod(now_ms + late, FIRE_MS) / FIRE_MS * FRAMES) % FRAMES
	draw(on, LIFE, "fire_%d" % frame, Rect2(foot - Vector2(30.0, 70.0) * k, Vector2(60.0, 72.0) * k))

## A plain flag on its pole (FlagCloth.draw, with a pole of 190).
static func flag(on: RID, foot: Vector2, k: float, now_ms: float, color: Color) -> void:
	draw(on, LIFE, "pole", Rect2(foot - Vector2(18.0, 198.0) * k, Vector2(36.0, 208.0) * k))
	var frame := int(fposmod(now_ms, CLOTH_MS) / CLOTH_MS * FRAMES) % FRAMES
	var lit := Color(color.r * 1.16, color.g * 1.16, color.b * 1.16, color.a)
	draw(on, LIFE, "cloth_%d" % frame, Rect2(foot + Vector2(2.0 - 2.0, 6.0 - 190.0 - 9.0) * k, Vector2(100.0, 78.0) * k), lit)

## A beam of light on the ground from `at`: `along` to its far end's middle, `across` from there to its edge.
static func beam(on: RID, at: Vector2, along: Vector2, across: Vector2, color: Color) -> void:
	RenderingServer.canvas_item_add_set_transform(on, Transform2D(along, across, at))
	draw(on, LIFE, "beam", Rect2(0.0, -1.0, 1.0, 2.0), color)
	RenderingServer.canvas_item_add_set_transform(on, Transform2D.IDENTITY)
