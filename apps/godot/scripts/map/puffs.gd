class_name Puffs
extends RefCounted
## Rising puffs of smoke or dust drawn into any canvas item (apps/client scene/world/ambient-layer.ts): a few puffs per source,
## each rising, swelling and fading over PUFF_S seconds, offset by the source's seed so neighbours never pulse together.
## Display time only, never game time: it is decoration.

const PUFF_S := 3.2
const SMOKE := Color("8f877d")
const DUST := Color("c8b28a")
## Thicker smoke, from something burning.
const BURNING := Color("5e554c")

## `at`: the source in the canvas's coordinates; `k`: world px per screen px wanted (puffs keep their screen size);
## `strength` 0..1 scales the opacity; `rise` is how high a puff climbs in world px at k = 1.
static func draw(canvas: CanvasItem, at: Vector2, t_s: float, k: float, seed: float, count: int, color: Color, strength := 1.0, rise := 86.0, drift := 18.0, puff := 1.0) -> void:
	for i in count:
		var phase := fposmod(t_s / PUFF_S + float(i) / count + seed, 1.0)
		var r := (7.0 + phase * 16.0) * k * puff
		var a := 0.75 * (1.0 - phase) * minf(1.0, phase * 6.0) * strength
		var p := at + Vector2(sin(phase * 4.0 + i + seed * 6.0) * 7.0 * k + phase * drift * k, -phase * rise * k)
		var side := r * 2.7
		MapSheet.draw(canvas.get_canvas_item(), MapSheet.LIFE, "cloud", Rect2(p - Vector2(side, side) * 0.5, Vector2(side, side)), Color(color, a))

static var _cloud: ImageTexture

## A puff's picture: a lump of a few round heads, lit from the upper left and soft at the edge. White, to be tinted. Made once.
static func cloud() -> ImageTexture:
	if _cloud != null:
		return _cloud
	const SIDE := 64
	const HEADS: Array = [[0.50, 0.52, 0.28], [0.34, 0.56, 0.20], [0.66, 0.58, 0.20], [0.42, 0.37, 0.20], [0.60, 0.36, 0.19]]
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var at := Vector2((x + 0.5) / SIDE, (y + 0.5) / SIDE)
			var inside := 0.0
			var light := 0.0
			for h: Array in HEADS:
				var d := at.distance_to(Vector2(h[0], h[1])) / float(h[2])
				var here := 1.0 - smoothstep(0.62, 1.12, d)
				if here > inside:
					inside = here
					# Each head is a ball: brighter towards the light.
					light = clampf(0.86 - (at.x - float(h[0]) + (at.y - float(h[1])) * 1.4) / float(h[2]) * 0.22, 0.6, 1.0)
			image.set_pixel(x, y, Color(light, light, light, inside))
	image.generate_mipmaps()
	_cloud = ImageTexture.create_from_image(image)
	return _cloud
