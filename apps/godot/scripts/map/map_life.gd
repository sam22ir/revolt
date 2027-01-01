class_name MapLife
extends Node2D
## Draws MapLifeModel over the ground: walkers on the roads, a sentry and the smoke of a fire at each colonial post, and a flag in the wind over
## each freed region. Only what the camera sees is drawn, and the figures stay away when the map is zoomed far out.

const FIGURE_SCALE := 0.36
## Below this zoom a figure would be a speck: only the flags are drawn.
const NEAREST_ZOOM := 0.42
## The top of a freed fortress's tower, from the middle of its ground (tools/blender/world_fortress.py).
const ROOF := Vector2(0.0, -156.0)
const SMOKE := Color(0.62, 0.58, 0.52, 0.5)
const SHADE := Color(0.1, 0.06, 0.03, 0.28)

var map: WorldMap
var _beat := MapBeat.new(0.0)
var _now := 0.0
var _zoom := 1.0
var _view := Rect2()
var _lengths := PackedFloat32Array()
## The roads again as points STEP tiles apart, in world px: where a walker is takes one look, however long the road.
const STEP := 0.5
var _even: Array[PackedVector2Array] = []
var _centres := {}
## How dark it is, 0 to 1 (set before tick).
var _night := 0.0
## Figures still to draw: [texture, where, its frame's place in the texture].
var _waiting: Array = []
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

func tick(now_ms: float, view: Rect2, view_zoom: float, night := 0.0) -> void:
	_now = now_ms
	_night = night
	_view = view
	_zoom = view_zoom
	if _beat.due(now_ms, view, view_zoom):
		queue_redraw()

func _draw() -> void:
	drawn = 0
	if map == null or map.snapshot.is_empty() or not _view.has_area():
		return
	var seen := _view.grow(80.0)
	if _zoom >= NEAREST_ZOOM:
		for part: Callable in [_draw_posts, _draw_roads, _draw_camps, _draw_builders]:
			part.call(seen)
			_draw_waiting()
		_draw_lantern_raid(seen)
	# Far out the chart has its own flags (WarMap).
	if not WarMap.is_far(_zoom):
		_draw_flags(_view.grow(260.0))

## The figures of a part come after its smoke, flags and shades, so each of the two reaches the graphics card in one go.
func _draw_waiting() -> void:
	for f: Array in _waiting:
		draw_texture_rect_region(f[0], f[1], f[2])
	_waiting.clear()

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
	for v: Dictionary in map.villages():
		var at := MapGround.centre("village", v)
		if seen.has_point(at):
			Puffs.draw(self, at + Vector2(-20.0, -40.0), _now / 1000.0, 0.45, fposmod(int(v["x"]) * 0.41, 1.0), 4, SMOKE, 0.7, 90.0, 24.0, 0.9)
	var ally: Variant = map.own_alliance()
	for b: Dictionary in map.snapshot["bases"]:
		var at := MapGround.centre("base", b)
		if not seen.has_point(at):
			continue
		var seed := fposmod(int(b["x"]) * 0.23 + int(b["y"]) * 0.57, 1.0)
		Puffs.draw(self, at + Vector2(2.0, 8.0), _now / 1000.0, 0.45, seed, 4, SMOKE, 0.7, 110.0, 22.0, 0.9)
		if b["mine"]:
			FlagCloth.draw(self, at + Vector2(50.0, 33.0) * (0.56 if b.has("tents") else 1.0), 0.34 if b.has("tents") else 0.52, _now, 0.0, null, 190.0)
		else:
			MapSheet.flag(get_canvas_item(), at + Vector2(50.0, 33.0) * (0.56 if b.has("tents") else 1.0), 0.22 if b.has("tents") else 0.30, _now + seed * 900.0, MapOverlay.BASE_ALLY if ally != null and b.get("alliance") == ally else MapOverlay.BASE_OTHER)

	for c: Dictionary in NeighbourModel.camps(map.snapshot):
		var at := Iso.tile_to_world(int(c["x"]) + 1.0, int(c["y"]) + 1.0)
		if not seen.has_point(at):
			continue
		var seed := fposmod(int(c["x"]) * 0.23 + int(c["y"]) * 0.57, 1.0)
		if float(c.get("hurtUntil", 0.0)) > _now:
			# Raiders got in: it burns low for a while.
			Puffs.draw(self, at + Vector2(-22.0, -10.0), _now / 1000.0, 0.9, seed, 7, Puffs.BURNING, 0.9, 130.0, 30.0, 1.5)
			Puffs.draw(self, at + Vector2(26.0, 4.0), _now / 1000.0, 0.7, seed + 0.4, 5, Puffs.BURNING, 0.8, 110.0, 24.0, 1.3)
		else:
			Puffs.draw(self, at + Vector2(2.0, 8.0), _now / 1000.0, 0.45, seed, 4, SMOKE, 0.7, 110.0, 22.0, 0.9)
		MapSheet.flag(get_canvas_item(), at + Vector2(50.0, 33.0), 0.36, _now + seed * 900.0, NeighbourModel.color(int(c["ally"])))
		if _night < 0.5:
			var s := MapLifeModel.sentry(seed, _now)
			var offset := (s["offset"] as Vector2) * 1.9
			if offset.y > 0.0:
				_figure("guard", at + offset, s["heading"], 0.9)

## The lantern the army is coming for: rings of red run out from it to where a victory still helps, and the time it has left.
func _draw_lantern_raid(seen: Rect2) -> void:
	var raid := map.lantern_raid
	if raid.is_empty() or float(raid["at"]) <= _now:
		return
	var at := Iso.tile_center(int(raid["x"]), int(raid["y"]))
	var far := float((Balance.data()["lantern"] as Dictionary)["watchRadius"]) * Iso.TILE_W * 0.7
	if not seen.grow(far).has_point(at):
		return
	var held: bool = raid["held"]
	var colour := Color("8fc25a") if held else Color("e2553d")
	for i in (1 if held else 3):
		var t := fposmod(_now / 3600.0 + i / 3.0, 1.0) if not held else 1.0
		draw_polyline(_ring(at, lerpf(60.0, far, t)), Color(colour, (1.0 - t) * 0.75 if not held else 0.5), 5.0, true)
	draw_polyline(_ring(at, far), Color(colour, 0.35), 3.0, true)
	var icon := HudIcon.load_texture("alarm")
	if icon != null and not held:
		var hop := absf(sin(_now / 260.0)) * 7.0
		draw_texture_rect(icon, Rect2(at + Vector2(-19.0, -138.0 - hop), Vector2.ONE * 38.0), false)

static func _ring(at: Vector2, wide: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 49:
		out.append(at + Vector2(cos(TAU * i / 48.0), sin(TAU * i / 48.0) * 0.5) * wide)
	return out

## Workers at the buildings of the player's alliance that are being built, and a bar of how far they are once all of them are there.
func _draw_builders(seen: Rect2) -> void:
	for b: Dictionary in map.snapshot.get("ally", []):
		if String(b.get("status", "")) != AllianceBuildingsModel.STATUS_BUILDING or int(b.get("workers", 0)) <= 0:
			continue
		var at := AllianceBuildingsModel.centre_of(b)
		if not seen.has_point(at):
			continue
		var busy := AllianceBuildingsModel.finish_at(b) > 0.0
		for w: Array in BUILDERS:
			var spot: Vector2 = at + w[0]
			_worker(spot, int(w[1]), busy, int(w[2]))
			if busy:
				Puffs.draw(self, spot + Vector2(8.0, -4.0), _now / 1000.0, 0.5, float(w[2]) / 1000.0, 2, Puffs.DUST, 0.45, 26.0, 8.0, 0.8)
		if busy:
			var bar := Rect2(at + Vector2(-34.0, -74.0), Vector2(68.0, 9.0))
			draw_rect(bar.grow(2.0), Color(0.08, 0.05, 0.03, 0.9))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * AllianceBuildingsModel.work_share(b, _now), bar.size.y)), Color("9cc24a"))

## Where they stand round a site, the way each faces, and how far their work is out of step.
const BUILDERS: Array = [[Vector2(-36.0, 14.0), 1, 0], [Vector2(34.0, 16.0), 3, 370], [Vector2(-2.0, 32.0), 6, 760]]

## A worker at the site: at it, or standing with the tool raised while others are awaited.
func _worker(at: Vector2, way: int, busy: bool, late: int) -> void:
	if not FigureLibrary.has("worker"):
		return
	drawn += 1
	MapSheet.disc(get_canvas_item(), MapSheet.LIFE, at, 11.0, SHADE, 0.5)
	_waiting.append([FigureLibrary.texture("worker", "work"), FigureLibrary.rect("worker", "work", at, FIGURE_SCALE), FigureLibrary.region("worker", "work", way, FigureLibrary.frame_at("worker", "work", int(_now) + late) if busy else 0)])

func _draw_posts(seen: Rect2) -> void:
	for n: Dictionary in map.snapshot["npcs"]:
		var at := MapGround.centre("npc", n)
		if not seen.has_point(at):
			continue
		var seed := fposmod(int(n["x"]) * 0.37 + int(n["y"]) * 0.61, 1.0)
		var kind := String(n["kind"])
		if kind == "fortified_line" and not CampArt.modern:
			_draw_rounds(at, seed, 3.9, 4)
			continue
		if kind != "convoy" and MapArt.tier(int(n["level"])) == 1:
			Puffs.draw(self, at + Vector2(9.0, -10.0), _now / 1000.0, 0.5, seed, 4, SMOKE, 0.8, 90.0, 20.0, 1.1)
		# The round goes about the post, however large it is.
		var wide := maxf(1.0, MapArt.rect(MapArt.npc_piece(kind, int(n["level"])), Vector2.ZERO).size.x / 118.0) if MapArt.has(MapArt.npc_piece(kind, int(n["level"]))) else 1.0
		_draw_rounds(at, seed, wide, (2 if kind in ["fortified_line", "garrison"] else 1) + MapArt.tier(int(n["level"])) - 1)
		if n.get("camp") != null and float(n.get("until", 0.0)) > _now:
			_draw_alarm(at + Vector2(0.0, -MapArt.rect(MapArt.npc_piece(kind, int(n["level"])), Vector2.ZERO).size.y * 0.62 - 26.0))

## `count` sentries on their rounds about a post `wide` times the size of the smallest.
func _draw_rounds(at: Vector2, seed: float, wide: float, count: int) -> void:
	for i in count:
		var s := MapLifeModel.sentry(seed + float(i) / maxi(count, 2), _now)
		var offset := (s["offset"] as Vector2) * wide
		var heading: Vector2 = s["heading"]
		# Behind the walls they would seem to walk on the roofs: they go back along the front instead.
		if offset.y < 0.0:
			offset.y = -offset.y
			heading.y = -heading.y
		_figure("legion", at + offset, heading, 0.92)

## The call for help over raiders: a red drop that leaps, with rings running out from it.
func _draw_alarm(at: Vector2) -> void:
	var t := _now / 1000.0
	var p := at - Vector2(0.0, absf(sin(t * 3.4)) * 9.0)
	for i in 2:
		var f := fposmod(t * 0.8 + i * 0.5, 1.0)
		draw_arc(p, 17.0 + 24.0 * f, 0.0, TAU, 28, Color(MapOverlay.NPC_HOSTILE, 0.8 * (1.0 - f)), 3.0, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-9.0, 12.0), p + Vector2(9.0, 12.0), p + Vector2(0.0, 27.0)]), MapOverlay.NPC_HOSTILE)
	draw_circle(p, 17.0, Color("fff3d6"))
	draw_circle(p, 14.5, MapOverlay.NPC_HOSTILE)
	draw_line(p + Vector2(0.0, -8.5), p + Vector2(0.0, 2.0), Color.WHITE, 4.6, true)
	draw_circle(p + Vector2(0.0, 7.6), 2.7, Color.WHITE)

func _figure(kind: String, at: Vector2, heading: Vector2, size: float) -> void:
	if not FigureLibrary.has(kind) or heading.length() < 0.001:
		return
	drawn += 1
	MapSheet.disc(get_canvas_item(), MapSheet.LIFE, at, 11.0, SHADE, 0.5)
	var way := CampLife.way(heading.normalized())
	var card := FigureLibrary.card(kind, "walk")
	var cell: Vector2 = card["cell"]
	var frame := posmod(floori((_now + at.x) / 1000.0 * float(card["fps"])), int(card["frames"]))
	var k := FIGURE_SCALE * size
	_waiting.append([card["texture"], Rect2(at - (card["foot"] as Vector2) * k, cell * k), Rect2(Vector2(card["columns"][posmod(way, FigureLibrary.WAYS)], frame) * cell, cell)])

## A flag over each freed region: on the roof of its fortress where the server says where that stands, else in the region's middle. The
## country's own, or the colours of the neighbours who hold it.
func _draw_flags(seen: Rect2) -> void:
	for l: Dictionary in map.snapshot["liberations"]:
		var id := int(l["region"])
		if l.get("until") != null or not _centres.has(id):
			continue
		var tile: Vector2 = _centres[id]
		var foot := Iso.tile_to_world(tile.x, tile.y)
		var on_roof := l.get("at") is Dictionary and not CampArt.modern
		if on_roof:
			foot = Iso.tile_center(int(l["at"]["x"]), int(l["at"]["y"])) + ROOF
		if not seen.has_point(foot):
			continue
		var danger := false
		var until := MapLifeModel.held_until(map.snapshot["liberations"], id, _now)
		if until >= 0.0:
			danger = until - _now < MapLifeModel.DANGER_MS
		# A flag keeps a size the eye finds, however far the map is zoomed out.
		var plain: Variant = NeighbourModel.color(int(l["ally"])) if l.get("ally") != null else null
		FlagCloth.draw(self, foot, 0.85 if on_roof else clampf(0.85 / _zoom, 1.0, 3.2), _now, 1.0 if danger else 0.0, plain)
