class_name MapLife
extends Node2D
## Draws MapLifeModel over the ground: walkers on the roads, a sentry and the smoke of a fire at each colonial post, and a flag in the wind over
## each freed region. Only what the camera sees is drawn, and the figures stay away when the map is zoomed far out.

const FIGURE_SCALE := 0.36
## Below this zoom a figure would be a speck: only the flags are drawn.
const NEAREST_ZOOM := 0.42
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
		_draw_camps(seen)
	# Far out the chart has its own flags (WarMap).
	if not WarMap.is_far(_zoom):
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

## Smoke from the fires of the camps and villages, and a flag at every camp's gate: the country's own over the player's, taller than the rest,
## a plain cloth in green for allies and in grey for others.
func _draw_camps(seen: Rect2) -> void:
	for v: Dictionary in VillageModel.villages(map.snapshot):
		var at := Iso.tile_center(int(v["x"]), int(v["y"]))
		if seen.has_point(at):
			Puffs.draw(self, at + Vector2(-20.0, -40.0), _now / 1000.0, 0.45, fposmod(int(v["x"]) * 0.41, 1.0), 4, SMOKE, 0.7, 90.0, 24.0, 0.9)
	var ally: Variant = map.own_alliance()
	for b: Dictionary in map.snapshot["bases"]:
		var at := Iso.tile_to_world(int(b["x"]) + 1.0, int(b["y"]) + 1.0)
		if not seen.has_point(at):
			continue
		var seed := fposmod(int(b["x"]) * 0.23 + int(b["y"]) * 0.57, 1.0)
		Puffs.draw(self, at + Vector2(2.0, 8.0), _now / 1000.0, 0.45, seed, 4, SMOKE, 0.7, 110.0, 22.0, 0.9)
		if b["mine"]:
			FlagCloth.draw(self, at + Vector2(50.0, 33.0), 0.52, _now, 0.0, null, 190.0)
		else:
			FlagCloth.draw(self, at + Vector2(50.0, 33.0), 0.30, _now + seed * 900.0, 0.0, MapOverlay.BASE_ALLY if ally != null and b.get("alliance") == ally else MapOverlay.BASE_OTHER, 190.0)

func _draw_posts(seen: Rect2) -> void:
	for n: Dictionary in map.snapshot["npcs"]:
		var at := Iso.tile_center(int(n["x"]), int(n["y"]))
		if not seen.has_point(at):
			continue
		var seed := fposmod(int(n["x"]) * 0.37 + int(n["y"]) * 0.61, 1.0)
		var kind := String(n["kind"])
		if kind != "convoy" and MapArt.tier(int(n["level"])) == 1:
			Puffs.draw(self, at + Vector2(9.0, -10.0), _now / 1000.0, 0.5, seed, 4, SMOKE, 0.8, 90.0, 20.0, 1.1)
		# The round goes about the post, however large it is.
		var wide := maxf(1.0, MapArt.rect(MapArt.npc_piece(kind, int(n["level"])), Vector2.ZERO).size.x / 118.0) if MapArt.has(MapArt.npc_piece(kind, int(n["level"]))) else 1.0
		for i in (2 if kind in ["fortified_line", "garrison"] else 1) + MapArt.tier(int(n["level"])) - 1:
			var s := MapLifeModel.sentry(seed + i * 0.5, _now)
			var offset := (s["offset"] as Vector2) * wide
			var heading: Vector2 = s["heading"]
			# Behind the walls they would seem to walk on the roofs: they go back along the front instead.
			if offset.y < 0.0:
				offset.y = -offset.y
				heading.y = -heading.y
			_figure("legion", at + offset, heading, 0.92)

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
		FlagCloth.draw(self, foot, clampf(0.85 / _zoom, 1.0, 3.2), _now, 1.0 if danger else 0.0)
