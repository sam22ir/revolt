class_name GuideArt
extends RefCounted
## The guided opening's people: the camp's own figures, standing on world points of the camp.

const WAY_TOWARDS := 6
const WAY_AWAY := 2
const WAY_RIGHT := 0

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
