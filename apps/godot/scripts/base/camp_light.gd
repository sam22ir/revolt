class_name CampLight
extends Node2D
## The light of the hour over the camp's picture (CampDay): morning and evening colours, and at night the dark with the lanterns, the fire and the
## windows of the buildings that stand. Two quads over the camp, drawn only when there is something to change, so the day costs nothing.

const LANTERN_REACH := 62.0
const FIRE_REACH := 120.0
const WINDOW_REACH := 46.0
## The mask is this much smaller than the camp: lamplight has no edges.
const MASK_SCALE := 0.25
## The light reaches this far above the camp, over the land that shows behind the top bar (CampPicture).
const ABOVE := 320.0

var _dark := Sprite2D.new()
var _glow := Sprite2D.new()
var _made_for := ""

func _init() -> void:
	visible = false
	for part: Sprite2D in [_dark, _glow]:
		part.centered = false
		part.scale = Vector2.ONE / MASK_SCALE
		part.position.y = -ABOVE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var m := ShaderMaterial.new()
		m.shader = load("res://visuals/parts/night.gdshader" if part == _dark else "res://visuals/parts/glow.gdshader")
		part.material = m
		add_child(part)

## The light at `now_ms`; -1 for the plain painted day (the first minutes, the modern town).
func show_time(now_ms: int, levels: Dictionary = {}, summary: Dictionary = {}, rain := 0.0) -> void:
	var light := CampDay.light(now_ms) if now_ms >= 0 else {"tint": Color.WHITE, "night": 0.0}
	var tint: Color = (light["tint"] as Color) * Color.WHITE.lerp(CampWeather.CLOUDED, rain)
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

## Where the lamps are: the lanterns, the fire, and for each building that stands a window on each front wall and the lamps it has gained. A
## lantern a building stands in front of gives no light: it would shine through the roof.
static func lamps(levels: Dictionary, summary: Dictionary) -> Array:
	var out := []
	var walls := []
	for id: String in summary.get("built", []):
		walls.append(CampArt.outline(id, CampArt.look_for(int(levels.get(id, 1)))))
	for p in CampPlaces.spots("lanterns"):
		if not walls.any(func(wall: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, wall)):
			out.append([p, LANTERN_REACH])
	if (summary.get("built", []) as Array).has("farm"):
		out.append([CampPlaces.spot("fire") - Vector2(0, 10), FIRE_REACH])
	for id: String in summary.get("built", []):
		var line := CampArt.base(id, CampArt.look_for(int(levels.get(id, 1))))
		for side: Vector2 in [line[0], line[2]]:
			out.append([line[1].lerp(side, 0.5) - Vector2(0, 20), WINDOW_REACH])
		for p: Vector2 in CampArt.grown(id, int(levels.get(id, 1)))["lamps"]:
			out.append([p, LANTERN_REACH])
	return out

func _make_mask(levels: Dictionary, summary: Dictionary) -> void:
	var key := "%s|%s|%s" % [CampArt.home, summary.get("built", []), levels]
	if key == _made_for:
		return
	_made_for = key
	var size := Vector2i((CampLayout.world() + Vector2(0.0, ABOVE)) * MASK_SCALE)
	var mask := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	mask.fill(Color.BLACK)
	var discs := {}
	for lamp: Array in lamps(levels, summary):
		var reach := roundi(float(lamp[1]) * MASK_SCALE)
		if not discs.has(reach):
			discs[reach] = _disc(reach)
		var disc: Image = discs[reach]
		mask.blend_rect(disc, Rect2i(Vector2i.ZERO, disc.get_size()), Vector2i(((lamp[0] as Vector2) + Vector2(0.0, ABOVE)) * MASK_SCALE) - disc.get_size() / 2)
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
