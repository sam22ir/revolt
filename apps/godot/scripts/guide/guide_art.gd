class_name GuideArt
extends RefCounted
## The guided opening's pictures (art/guide, made by tools/blender/camp_render.py guide): a piece's footprint centre and size in
## its own px come from data/guide-art.json. Pieces stand on the camp's ground: their world size is their px over the scale
## the manifest gives, so they grow and shrink with the base layer like the buildings do.

const DATA_PATH := "res://data/guide-art.json"
const DIR := "res://art/guide/"
## The life sheets the camp already draws: the defenders and the settlers reuse them.
const LIFE_DIR := "res://art/camp/life/"
const LIFE_CELL := Vector2(168.0, 168.0)
const LIFE_FOOT := Vector2(84.0, 138.0)
const WAY_TOWARDS := 6
const WAY_AWAY := 2
const WAY_RIGHT := 0

static var _data: Dictionary = {}

static func _all() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data

## Our px per world unit: a world unit is one painting px, and the pictures are this many px per painting px.
static func px_per_world() -> float:
	return float(_all()["px_per_painting_px"])

## A piece standing with its footprint centre at the world point.
static func piece(name: String, world: Vector2) -> Sprite2D:
	var entry: Dictionary = _all()[name]
	var s := Sprite2D.new()
	s.texture = load(DIR + name + ".webp")
	s.centered = true
	var c := Vector2(float(entry["centre"][0]), float(entry["centre"][1]))
	s.offset = s.texture.get_size() * 0.5 - c
	s.scale = Vector2.ONE / px_per_world()
	s.position = world
	return s

## The world rect `piece` covers when it stands with its footprint centre at the world point (the same placement, as a rect).
static func piece_rect(name: String, world: Vector2) -> Rect2:
	var entry: Dictionary = _all()[name]
	var c := Vector2(float(entry["centre"][0]), float(entry["centre"][1]))
	var size := Vector2(float(entry["size"][0]), float(entry["size"][1]))
	return Rect2(world - c / px_per_world(), size / px_per_world())

## The texture of a piece (for a picture drawn as a rect rather than a Sprite2D).
static func texture(name: String) -> Texture2D:
	return load(DIR + name + ".webp")

## A camp still (sacks, crates, a chest), painted by the same pipeline as the camp: its foot (the ground under it) is STILL_FOOT
## of the way down the picture, as CampLife places it, so it stands on the world point.
const STILL_DIR := "res://art/camp/still/"
const STILL_FOOT := 0.8

static func still(name: String, world: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(STILL_DIR + name + ".webp")
	s.centered = true
	var size := s.texture.get_size()
	s.offset = Vector2(0, size.y * (0.5 - STILL_FOOT))
	s.scale = Vector2.ONE / px_per_world()
	s.position = world
	return s

## A figure from a sheet: `cell` is the frame's rect in the sheet, its feet stand on the world point.
static func figure(sheet: Texture2D, cell_rect: Rect2, foot: Vector2, world: Vector2) -> Sprite2D:
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	frame.region = cell_rect
	var s := Sprite2D.new()
	s.texture = frame
	s.centered = true
	s.offset = cell_rect.size * 0.5 - foot
	# The camp's own walkers' scale (CampLife.FIGURE_SCALE), so the soldiers are the size of the camp's people.
	s.scale = Vector2.ONE * CampLife.FIGURE_SCALE
	s.position = world
	return s

## One cell of a sheet laid out like the camp's life sheets: a row per step, a column per direction.
static func cell_of(way: int, step: int, cell: Vector2) -> Rect2:
	return Rect2(Vector2(way, step) * cell, cell)

static func life_sheet(kind: String) -> Texture2D:
	return load(LIFE_DIR + kind + ".webp")

