class_name GuideArt
extends RefCounted
## The guided opening's pictures (art/guide, made by tools/blender/camp_render.py guide): a piece's footprint centre and size in
## its own px come from data/guide-art.json. Pieces stand on the camp's ground: their world size is their px over the scale
## the manifest gives, so they grow and shrink with the base layer like the buildings do.

const DATA_PATH := "res://data/guide-art.json"
const DIR := "res://art/guide/"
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

## How high a still stands over its foot, in world units (before any scale of its own).
static func still_height(name: String) -> float:
	return (load(STILL_DIR + name + ".webp") as Texture2D).get_height() * STILL_FOOT / px_per_world()

## One of the camp's people (FigureLibrary) standing with its feet on the world point, on the first frame of a clip.
static func figure(kind: String, clip: String, way: int, world: Vector2) -> Sprite2D:
	var region := FigureLibrary.region(kind, clip, way, 0)
	var frame := AtlasTexture.new()
	frame.atlas = FigureLibrary.texture(kind, clip)
	frame.region = region
	var s := Sprite2D.new()
	s.texture = frame
	s.centered = true
	s.offset = region.size * 0.5 - (FigureLibrary.clip(kind, clip)["foot"] as Vector2)
	# The camp's own walkers' scale, so the soldiers are the size of the camp's people.
	s.scale = Vector2.ONE * FigureLibrary.SCALE
	s.position = world
	return s
