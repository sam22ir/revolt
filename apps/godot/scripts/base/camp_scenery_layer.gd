class_name CampSceneryLayer
extends Node2D
## Draws what CampScenery says over the camp's painted ground: the boats, the mill's sails, the boat that comes and goes. A land without
## pictures of its own for them (the first land, the modern town) has none.

## The mill's plain picture turns about its middle.
var _mill: Texture2D
var _mill_at := Vector2.ZERO
var _mill_side := 0.0
var _boats: Array = []
var _ferry: Texture2D
var _sheet := {}
var _land := ""
var _now_ms := 0

## Loads what the camp of `CampArt.home` has.
func lay() -> void:
	_land = CampArt.home
	_boats.clear()
	_mill = null
	_ferry = null
	if CampArt.modern:
		return
	for n in CampArt.boats().size():
		var entry: Dictionary = CampArt.boats()[n]
		_boats.append({"picture": CampArt.scenery("boat_%d" % n), "rect": entry["rect"], "at": entry["at"]})
	_sheet = CampArt.ferry()
	if not _sheet.is_empty():
		_ferry = CampArt.scenery("ferry")
	var mill := CampArt.mill()
	if not mill.is_empty():
		_mill = CampArt.scenery("mill")
		_mill_at = mill["hub"]
		_mill_side = mill["side"]

func show_time(now_ms: int) -> void:
	_now_ms = now_ms
	if not _boats.is_empty() or _mill != null or _ferry != null:
		queue_redraw()

func _draw() -> void:
	var list := []
	for n in _boats.size():
		list.append([(_boats[n]["at"] as Vector2).y, n])
	var under_way := CampScenery.ferry(_now_ms, _land) if _ferry != null else {}
	if not under_way.is_empty():
		list.append([(under_way["at"] as Vector2).y, -1])
	list.sort()
	for item: Array in list:
		if int(item[1]) >= 0:
			var boat: Dictionary = _boats[item[1]]
			var now := CampScenery.bob(item[1], _now_ms)
			draw_set_transform((boat["at"] as Vector2) + Vector2(0.0, now["lift"]), now["roll"])
			draw_texture_rect(boat["picture"], Rect2((boat["rect"] as Rect2).position - (boat["at"] as Vector2), (boat["rect"] as Rect2).size), false)
			continue
		var cell: Vector2 = _sheet["cell"]
		var heading := CampScenery.heading_of(under_way["heading"], _sheet["headings"])
		var at: Vector2 = under_way["at"]
		draw_set_transform(at + Vector2(0.0, float(CampScenery.bob(9, _now_ms)["lift"]) * 0.6))
		_wake(under_way)
		var k := FigureLibrary.SCALE / float(_sheet["scale"])
		draw_texture_rect_region(_ferry, Rect2(-(_sheet["foot"] as Vector2) * k, cell * k), Rect2(Vector2(heading % int(_sheet["cols"]), heading / int(_sheet["cols"])) * cell, cell))
	if _mill != null:
		draw_set_transform_matrix(Transform2D(0.0, _mill_at) * CampScenery.turned(CampScenery.mill_angle(_now_ms)))
		draw_texture_rect(_mill, Rect2(Vector2.ONE * -_mill_side * 0.5, Vector2.ONE * _mill_side), false)
	draw_set_transform(Vector2.ZERO)

## Two lines of foam that open behind a boat under way.
func _wake(under_way: Dictionary) -> void:
	var before := CampScenery.ferry(_now_ms - 900, _land)
	if before.is_empty() or (before["at"] as Vector2).distance_to(under_way["at"]) < 2.0:
		return
	var back := -Vector2.from_angle(float(under_way["heading"]))
	for side: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		for i in 7:
			var t := i / 6.0
			var p := back.rotated(side * 0.34 * t) * (16.0 + 40.0 * t)
			line.append(Vector2(p.x, -p.y * 0.5) + Vector2(0.0, 3.0))
		draw_polyline_colors(line, PackedColorArray(range(7).map(func(i: int) -> Color: return Color(0.90, 0.97, 0.96, 0.5 * (1.0 - i / 6.0)))), 1.6, true)
