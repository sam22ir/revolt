class_name GuideArt
extends RefCounted
## The guided opening's pictures: the camp's own stills and people, standing on world points of the camp.

const WAY_TOWARDS := 6
const WAY_AWAY := 2
const WAY_RIGHT := 0
## The stills are this many px per world unit here, so a pile reads at phone size.
const PX_PER_WORLD := 1.5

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
	s.scale = Vector2.ONE / PX_PER_WORLD
	s.position = world
	return s

## How high a still stands over its foot, in world units (before any scale of its own).
static func still_height(name: String) -> float:
	return (load(STILL_DIR + name + ".webp") as Texture2D).get_height() * STILL_FOOT / PX_PER_WORLD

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
