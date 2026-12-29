class_name MapLife
extends Node2D
## Draws MapLifeModel over the ground: walkers on the roads, a sentry and the smoke of a fire at each colonial post, and a flag in the wind over
## each freed region. Only what the camera sees is drawn, and the figures stay away when the map is zoomed far out.

const FIGURE_SCALE := 0.36
## Below this zoom a figure would be a speck: only the flags are drawn.
const NEAREST_ZOOM := 0.42
const POLE := Color("5a3d22")
const GREEN := Color("2f7d4a")
const WHITE_CLOTH := Color("f4efe2")
const RED := Color("c4322d")
const GOLD_CLOTH := Color("d9a93a")
const SMOKE := Color(0.62, 0.58, 0.52, 0.5)

var map: WorldMap
var _now := 0.0
var _zoom := 1.0
var _view := Rect2()
var _lengths := PackedFloat32Array()
## The roads again as points STEP tiles apart, in world px: where a walker is takes one look, however long the road.
const STEP := 0.5
var _even: Array[PackedVector2Array] = []
var _centres := {}
## How many figures the last drawing had (tests).
var drawn := 0

func setup(m: WorldMap) -> void:
	map = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func set_roads(roads: Array) -> void:
	_lengths = PackedFloat32Array()
	_even = []
	for road: Array in roads:
		var pts := PackedVector2Array()
		for t: Vector2i in road:
			pts.append(Vector2(t) + Vector2(0.5, 0.5))
		if pts.size() < 2:
			continue
		pts = RoutePath.chaikin(pts, 2)
		_lengths.append(RoutePath.length(pts))
		_even.append(even(pts, STEP))

## `pts` (tiles) as world points `step` tiles apart along the way.
static func even(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left := 0.0
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		while left <= d and d > 0.0:
			var p := pts[i].lerp(pts[i + 1], left / d)
			out.append(Iso.tile_to_world(p.x, p.y))
			left += step
		left -= d
	return out

## Where `along` tiles down road `r` is, in world px.
func _on_road(r: int, along: float) -> Vector2:
	var pts := _even[r]
	var i := clampf(along / STEP, 0.0, pts.size() - 1.001)
	return pts[int(i)].lerp(pts[int(i) + 1], i - floorf(i))

func set_free(regions: PackedInt32Array, size: int, liberated: Dictionary) -> void:
	_centres = MapLifeModel.centres(regions, size, liberated)
	queue_redraw()

func tick(now_ms: float, view: Rect2, view_zoom: float) -> void:
	_now = now_ms
	_view = view
	_zoom = view_zoom
	queue_redraw()

func _draw() -> void:
	drawn = 0
	if map == null or map.snapshot.is_empty() or not _view.has_area():
		return
	var seen := _view.grow(80.0)
	if _zoom >= NEAREST_ZOOM:
		_draw_posts(seen)
		_draw_roads(seen)
	_draw_flags(_view.grow(260.0))

func _draw_roads(seen: Rect2) -> void:
	for g: Dictionary in MapLifeModel.groups(_lengths, _now):
		var road := int(g["road"])
		if _even[road].size() < 3:
			continue
		var length := _lengths[road]
		var at := _on_road(road, float(g["f"]) * length)
		if not seen.has_point(at):
			continue
		var army: bool = int(g["kind"]) < 0
		if army:
			var lead := Iso.world_to_tile(at)
			if map.liberated.has(map.region_at_tile(int(lead.x), int(lead.y))):
				continue
		for w: Array in (MapLifeModel.ARMY if army else MapLifeModel.PEOPLE[g["kind"]]):
			var along := float(g["f"]) * length + float(w[1]) * (1.0 if g["back"] else -1.0)
			if along < 0.0 or along > length:
				continue
			var way := (_on_road(road, along + 0.6) - _on_road(road, along - 0.6)) * (-1.0 if g["back"] else 1.0)
			_figure(String(w[0]), _on_road(road, along), way, 1.0)

func _draw_posts(seen: Rect2) -> void:
	for n: Dictionary in map.snapshot["npcs"]:
		var at := Iso.tile_center(int(n["x"]), int(n["y"]))
		if not seen.has_point(at):
			continue
		var seed := fposmod(int(n["x"]) * 0.37 + int(n["y"]) * 0.61, 1.0)
		var kind := String(n["kind"])
		if kind != "convoy":
			Puffs.draw(self, at + Vector2(9.0, -10.0), _now / 1000.0, 0.5, seed, 4, SMOKE, 0.8, 90.0, 20.0, 1.1)
		for i in (2 if kind in ["fortified_line", "garrison"] else 1):
			var s := MapLifeModel.sentry(seed + i * 0.5, _now)
			_figure("legion", at + (s["offset"] as Vector2), s["heading"], 0.92)

func _figure(kind: String, at: Vector2, heading: Vector2, size: float) -> void:
	if not FigureLibrary.has(kind) or heading.length() < 0.001:
		return
	drawn += 1
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 11.0, Color(0.1, 0.06, 0.03, 0.28))
	draw_set_transform(Vector2.ZERO)
	var way := CampLife.way(heading.normalized())
	draw_texture_rect_region(FigureLibrary.texture(kind, "walk"), FigureLibrary.rect(kind, "walk", at, FIGURE_SCALE * size), FigureLibrary.region(kind, "walk", way, FigureLibrary.frame_at(kind, "walk", int(_now + at.x))))

func _draw_flags(seen: Rect2) -> void:
	for id: int in _centres:
		var tile: Vector2 = _centres[id]
		var foot := Iso.tile_to_world(tile.x, tile.y)
		if not seen.has_point(foot):
			continue
		var danger := false
		var until := MapLifeModel.held_until(map.snapshot["liberations"], id, _now)
		if until >= 0.0:
			danger = until - _now < MapLifeModel.DANGER_MS
		# A flag keeps a size the eye finds, however far the map is zoomed out.
		_draw_flag(foot, clampf(0.85 / _zoom, 1.0, 3.2), danger)

## Green and white with the red crescent and star; over a country that is not Algeria, plain gold. In danger it hangs at half height.
func _draw_flag(foot: Vector2, k: float, danger: bool) -> void:
	var tall := 150.0 * k
	var top := foot - Vector2(0.0, tall)
	draw_set_transform(foot, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 16.0 * k, Color(0.1, 0.06, 0.03, 0.3))
	draw_set_transform(Vector2.ZERO)
	draw_line(foot, top, Color("241508"), 9.0 * k, true)
	draw_line(foot, top, POLE.lightened(0.18), 5.0 * k, true)
	draw_circle(top, 5.5 * k, GOLD_CLOTH)
	var wide := 96.0 * k
	var high := 60.0 * k
	var from := top + Vector2(2.0 * k, 6.0 * k + (tall * 0.42 if danger else 0.0))
	const STEPS := 12
	var algeria := Loc.background_id in ["", "algeria"]
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var wave := sin(u * 6.5 - _now / 260.0) * 7.0 * u * k
		upper.append(from + Vector2(u * wide, wave))
		lower.append(from + Vector2(u * wide, wave + high))
	for i in STEPS:
		var u := float(i) / STEPS
		var cloth := (GREEN if u < 0.5 else WHITE_CLOTH) if algeria else GOLD_CLOTH
		var light := 1.0 + 0.16 * cos(u * 6.5 - _now / 260.0)
		draw_colored_polygon(PackedVector2Array([upper[i], upper[i + 1], lower[i + 1], lower[i]]), Color(cloth.r * light, cloth.g * light, cloth.b * light))
	var edge := upper.duplicate()
	var under := lower.duplicate()
	under.reverse()
	edge.append_array(under)
	edge.append(upper[0])
	draw_polyline(edge, Color("241508"), 2.4 * k, true)
	if algeria:
		var mid := (upper[STEPS / 2] + lower[STEPS / 2]) * 0.5
		draw_arc(mid, 13.0 * k, 0.75, TAU - 0.75, 22, RED, 5.0 * k, true)
		var star := PackedVector2Array()
		for i in 10:
			star.append(mid + Vector2(8.0 * k, 0.0) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (8.0 if i % 2 == 0 else 3.4) * k)
		draw_colored_polygon(star, RED)
