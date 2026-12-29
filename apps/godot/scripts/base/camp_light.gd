class_name CampLight
extends Node2D
## The light of the hour over the camp's picture (CampDay): morning and evening colours, and at night the dark with the lanterns, the fire and the
## windows of the buildings that stand. Two quads over the camp, drawn only when there is something to change, so the day costs nothing.

## The lanterns in the painting (tools/blender/camp_dress.py), in world units.
const LANTERNS: Array[Vector2] = [
	Vector2(286, 216), Vector2(426, 207), Vector2(156, 201), Vector2(571, 253), Vector2(326, 446), Vector2(456, 481), Vector2(171, 486), Vector2(379, 397),
	Vector2(266, 817), Vector2(456, 718), Vector2(651, 565), Vector2(126, 691), Vector2(416, 1011), Vector2(536, 1046), Vector2(706, 1011),
]
const LANTERN_REACH := 62.0
const FIRE_REACH := 120.0
const WINDOW_REACH := 46.0
## The mask is this much smaller than the camp: lamplight has no edges.
const MASK_SCALE := 0.25

var _dark := Sprite2D.new()
var _glow := Sprite2D.new()
var _made_for := ""

func _init() -> void:
	visible = false
	for part: Sprite2D in [_dark, _glow]:
		part.centered = false
		part.scale = Vector2.ONE / MASK_SCALE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var m := ShaderMaterial.new()
		m.shader = load("res://visuals/parts/night.gdshader" if part == _dark else "res://visuals/parts/glow.gdshader")
		part.material = m
		add_child(part)

## The light at `now_ms`; -1 for the plain painted day (the first minutes, the modern town).
func show_time(now_ms: int, levels: Dictionary = {}, summary: Dictionary = {}) -> void:
	var light := CampDay.light(now_ms) if now_ms >= 0 else {"tint": Color.WHITE, "night": 0.0}
	var tint: Color = light["tint"]
	var night := float(light["night"])
	visible = tint != Color.WHITE or night > 0.0
	if not visible:
		return
	_make_mask(levels, summary)
	var seconds := fposmod(now_ms / 1000.0, 600.0)
	for part: Sprite2D in [_dark, _glow]:
		var m := part.material as ShaderMaterial
		m.set_shader_parameter("lit", night)
		m.set_shader_parameter("seconds", seconds)
	(_dark.material as ShaderMaterial).set_shader_parameter("tint", tint)
	_glow.visible = night > 0.02

## Where the lamps are: the lanterns, the fire, and a window on each front wall of a building that stands.
static func lamps(levels: Dictionary, summary: Dictionary) -> Array:
	var out := []
	for p in LANTERNS:
		out.append([p, LANTERN_REACH])
	if (summary.get("built", []) as Array).has("farm"):
		out.append([CampLayout.FIRE - Vector2(0, 10), FIRE_REACH])
	for id: String in summary.get("built", []):
		var line := CampArt.base(id, CampArt.look_for(int(levels.get(id, 1))))
		for side: Vector2 in [line[0], line[2]]:
			out.append([line[1].lerp(side, 0.5) - Vector2(0, 20), WINDOW_REACH])
	return out

func _make_mask(levels: Dictionary, summary: Dictionary) -> void:
	var key := "%s|%s" % [summary.get("built", []), summary.get("looks", {})]
	if key == _made_for:
		return
	_made_for = key
	var size := Vector2i(CampLayout.world() * MASK_SCALE)
	var mask := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	mask.fill(Color.BLACK)
	var discs := {}
	for lamp: Array in lamps(levels, summary):
		var reach := roundi(float(lamp[1]) * MASK_SCALE)
		if not discs.has(reach):
			discs[reach] = _disc(reach)
		var disc: Image = discs[reach]
		mask.blend_rect(disc, Rect2i(Vector2i.ZERO, disc.get_size()), Vector2i((lamp[0] as Vector2) * MASK_SCALE) - disc.get_size() / 2)
	var tex := ImageTexture.create_from_image(mask)
	_dark.texture = tex
	_glow.texture = tex

## Light falling off to nothing at `reach`; the ground is seen from 30 degrees up, so it is half as tall as it is wide, and a little more.
static func _disc(reach: int) -> Image:
	var img := Image.create(reach * 2, roundi(reach * 1.4), false, Image.FORMAT_RGBA8)
	var centre := Vector2(img.get_size()) * 0.5
	for y in img.get_height():
		for x in img.get_width():
			var d := ((Vector2(x + 0.5, y + 0.5) - centre) / centre).length()
			var v := pow(clampf(1.0 - d, 0.0, 1.0), 1.4)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	return img
