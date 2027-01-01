class_name MarchMarkers
extends Node2D
## The marching columns on the map: footprints behind each and dots ahead of it, the band itself (its leader, a flag, fighters, mules)
## walking the way it is going, and a fight marker at the target for a few seconds after arrival (scene/world/march-layer.ts). The positions come from
## MarchesModel for the time the caller gives, so nothing here ticks; it redraws only while there are marches to show. Columns keep
## a thumb's worth of screen size (a 30 CSS px disc), however far the map is zoomed.

const ROUTE_MINE := Color(0.88, 0.69, 0.25, 0.75)
const ROUTE_OTHER := Color(0.96, 0.92, 0.84, 0.35)
const MEDALLION_MINE := Color("e0b040")
const MEDALLION_OTHER := Color(0.96, 0.92, 0.84, 0.7)
const MEDALLION_RETURN := Color("9fb0d0")
const INK := Color("2b2a24")
const CHOSEN := Color("ffd866")
## A column's order: who walks where, [figure, how far behind the leader, how far to the side], in disc widths. The leader goes ahead, the
## flag behind them, then the fighters two by two, and the mules with the loads. A column of n is the first n of COLUMN_JOINS.
const COLUMN_SLOTS := {
	"lead": ["leader", 0.0, 0.0], "flag": ["guard", 0.72, 0.0], "a1": ["pack", 1.18, -0.24], "a2": ["guard", 1.24, 0.26], "b1": ["guard", 1.72, -0.24], "b2": ["pack", 1.78, 0.26],
	"c1": ["pack", 2.26, -0.24], "c2": ["guard", 2.32, 0.26], "mule": ["mule", 3.0, 0.0], "mule2": ["mule", 3.85, 0.1], "last": ["guard", 4.5, 0.0],
}
const COLUMN_JOINS: Array[String] = ["lead", "flag", "mule", "a1", "a2", "b1", "b2", "last", "mule2", "c1", "c2"]
const FIGURE_DISCS := 1.75
## Where a rally's fighters stand in the yard of their camp until it leaves: [figure, tiles from the camp's own tile]. More troops, more of them.
const YARD: Array = [["guard", 1.3, 1.3], ["guard", 1.02, 1.42], ["guard", 1.52, 1.12], ["sitting", 1.2, 1.62], ["guard", 1.58, 1.46], ["sitting", 0.86, 1.18]]
## Their size against those on the road at the map's usual zoom: they belong to the camp, and grow and shrink with it.
const YARD_SCALE := 0.62
## The sheet px that FIGURE_DISCS discs stand for.
const FIGURE_PX := 168.0
const BATTLE := Color("d0573a")
## The medallion's width on screen, in CSS pixels.
const MEDALLION_PX := 30.0

## How long smoke rises from a colonial post the player's column beat, after the fight, in ms.
const SMOKE_MS := 75000.0
## Most figures in one column, and the troops each extra one stands for.
const MAX_FIGURES := 11
const TROOPS_PER_FIGURE := 22
## How long after it began a fight of the player's can be watched by tapping its sign on the map, in ms.
const WATCH_MS := 45000.0
## How long our flag stands over a post we beat.
const FLAG_MS := 32000.0

var map: WorldMap
var _now := 0.0
var _zoom := 1.0
var _drawn := false
## The way each march walks, by march id (RoutePath), and which snapshot list it was made for.
var _paths := {}
var _paths_for: Array = []
## Every column of the snapshot: the players', then the neighbours' (each with its `ally`).
var _marches: Array = []
var _snap_for := {}
## Columns the server's map does not know: fighters lent to a friend, workers for the alliance's buildings (MarchesModel.off_the_map).
var _extra: Array = []
var _view := Rect2()
## The player's own marches from the base state, by id: {"figures": int, "result": "victory"|"defeat"|"", "troops": {id: int}}.
var _own := {}
var _faces := {}
## Kept while they show, like the faces.
var _icons := {}
## The player's march whose card is open ("" for none): its column stands in a ring of light and its road is bright.
var chosen := ""
## The targets the columns go to, as they stood before they were beaten: the server takes a beaten post off the map at once.
var _posts := {}
## How many times it drew (tests use it).
var draw_count := 0

## Figures in a column for this many troops: 3 for a small band, one more per TROOPS_PER_FIGURE, at most MAX_FIGURES.
static func figures_for(troops: int) -> int:
	return clampi(3 + troops / TROOPS_PER_FIGURE, 3, MAX_FIGURES)

## The player's own marches as the base state has them (troops and, after the fight, the result); others' columns stay small.
func set_own(marches: Array) -> void:
	_own = {}
	for m: Variant in marches:
		if not m is Dictionary or not m.has("id"):
			continue
		var total := 0
		for v: Variant in (m.get("troops", {}) as Dictionary).values():
			total += int(v)
		var result := ""
		if m.get("outcome") is Dictionary:
			result = String(m["outcome"].get("result", ""))
		_own[String(m["id"])] = {"figures": figures_for(total), "result": result, "troops": m.get("troops", {}), "lead": lead_of(m)}

## Gives the columns the server's map does not know. The same list again changes nothing.
func set_extra(marches: Array) -> void:
	if marches == _extra:
		return
	_extra = marches
	_snap_for = {}

func extra() -> Array:
	return _extra

## The hero who leads a march, or "".
static func lead_of(m: Dictionary) -> String:
	var heroes: Variant = m.get("heroes")
	return String(heroes.get("lead", "")) if heroes is Dictionary and heroes.get("lead") != null else ""

## The way out of a camp: a route that begins inside its wall begins at its gate instead (the corner nearest the viewer) and goes round
## the wall when it must. `from` is the camp's own tile.
static func from_gate(path: PackedVector2Array, from: Vector2i) -> PackedVector2Array:
	var wall := Rect2(Vector2(from) - Vector2(0.15, 0.15), Vector2(2.3, 2.3))
	var i := 0
	while i < path.size() - 1 and wall.has_point(path[i]):
		i += 1
	if i == 0 or wall.has_point(path[i]):
		return path
	var gate := Vector2(from) + Vector2(2.12, 2.12)
	var out := PackedVector2Array([gate])
	var next := path[i]
	# Behind the camp: round the corner on that side first.
	if next.x < wall.end.x - 0.1 and next.y < wall.end.y - 0.1:
		var right := next.x - from.x > next.y - from.y
		out.append(Vector2(wall.end.x + 0.35, wall.end.y - 0.5) if right else Vector2(wall.end.x - 0.5, wall.end.y + 0.35))
		out.append(Vector2(wall.end.x + 0.35, wall.position.y - 0.1) if right else Vector2(wall.position.x - 0.1, wall.end.y + 0.35))
	out.append_array(path.slice(i))
	return RoutePath.chaikin(out, 1)

func _path(m: Dictionary) -> PackedVector2Array:
	var id := String(m.get("id", ""))
	if _paths.has(id):
		return _paths[id]
	var p := RoutePath.route(map.route_grid(), Vector2i(int(m["from"]["x"]), int(m["from"]["y"])), Vector2i(int(m["to"]["x"]), int(m["to"]["y"])))
	if map.base_at(Vector2i(int(m["from"]["x"]), int(m["from"]["y"]))):
		p = from_gate(p, Vector2i(int(m["from"]["x"]), int(m["from"]["y"])))
	p = to_edge(p, map.ground_at(Vector2i(int(m["to"]["x"]), int(m["to"]["y"]))))
	if id != "":
		_paths[id] = p
	return p

## The way to something larger than a square ends where its squares begin: a column halts before the walls, not among the roofs.
static func to_edge(path: PackedVector2Array, squares: Rect2i) -> PackedVector2Array:
	if squares.size.x <= 1 or path.size() < 2:
		return path
	var wall := Rect2(squares).grow(0.12)
	var i := path.size() - 1
	while i >= 0 and wall.has_point(path[i]):
		i -= 1
	if i < 0 or i == path.size() - 1:
		return path
	var out := path[i]
	var in_ := path[i + 1]
	for k in 7:
		var half := (out + in_) * 0.5
		if wall.has_point(half):
			in_ = half
		else:
			out = half
	var cut := path.slice(0, i + 1)
	cut.append(out)
	return cut

func setup(m: WorldMap) -> void:
	map = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

## The time and zoom to draw at. Cheap when there is nothing to show: it redraws once to clear, then not at all.
func tick(now_ms: float, view_zoom: float, view := Rect2()) -> void:
	_now = now_ms
	_view = view
	_zoom = maxf(view_zoom, 0.0001)
	_gather()
	var any := not _marches.is_empty() or (map != null and not _raided().is_empty())
	if any and _marches != _paths_for:
		# A new list: forget the ways of marches that are gone.
		_paths_for = _marches
		var keep := {}
		for m: Variant in _paths_for:
			if m is Dictionary and _paths.has(String(m.get("id", ""))):
				keep[String(m["id"])] = _paths[String(m["id"])]
		_paths = keep
	if any or _drawn:
		_drawn = any
		queue_redraw()

## The columns of the snapshot now, gathered once for each snapshot.
func _gather() -> void:
	if map == null or map.snapshot.is_empty():
		_marches = []
	elif not is_same(_snap_for, map.snapshot):
		_snap_for = map.snapshot
		_marches = ((map.snapshot["marches"] as Array) + NeighbourModel.marches(map.snapshot) + _extra).map(_known_as_help)
		var posts := {}
		for m: Variant in _marches:
			if _well_formed(m):
				var tile := Vector2i(int(m["to"]["x"]), int(m["to"]["y"]))
				var npc := _post_at(tile)
				if not npc.is_empty() or _posts.has(tile):
					posts[tile] = npc if not npc.is_empty() else _posts[tile]
		_posts = posts

## The target that stands on a tile now, or {}.
func _post_at(tile: Vector2i) -> Dictionary:
	for n: Variant in map.snapshot.get("npcs", []):
		if n is Dictionary and int(n.get("x", -1)) == tile.x and int(n.get("y", -1)) == tile.y:
			return n
	return {}

## Help on its way to a village, where the server did not say so (an older one): nothing else goes to a village.
func _known_as_help(m: Variant) -> Variant:
	if not _well_formed(m) or MarchesModel.stays(m) or MarchesModel.turned(m):
		return m
	for v: Dictionary in map.villages():
		if int(v["x"]) == int(m["to"]["x"]) and int(v["y"]) == int(m["to"]["y"]):
			return (m as Dictionary).merged({"aid": String(v["need"])})
	return m

## The neighbours under attack now, as [the raiders' tile, the camp] pairs.
func _raided() -> Array:
	if map.snapshot.is_empty():
		return []
	return NeighbourModel.calls(map.snapshot, Vector2i.ZERO, _now)

## A march with its two ends and its three times; anything else on the wire is skipped, not drawn.
static func _well_formed(m: Variant) -> bool:
	if not m is Dictionary:
		return false
	for end: String in ["from", "to"]:
		if not m.get(end) is Dictionary or not WireCheck.is_num(m[end].get("x")) or not WireCheck.is_num(m[end].get("y")):
			return false
	for key: String in ["departAt", "arriveAt", "returnAt"]:
		if not WireCheck.is_num(m.get(key)):
			return false
	return true

func _draw() -> void:
	if map == null or map.snapshot.is_empty():
		return
	draw_count += 1
	_gather()
	# On the chart of the country a band is a small mark: its leader and flag.
	var far := WarMap.is_far(_zoom)
	var radius := MEDALLION_PX / _zoom * (0.36 if far else 0.5)
	var k := maxf(1.0, 1.0 / _zoom)
	var t_s := _now / 1000.0
	for c: Dictionary in _raided():
		# Raiders at a neighbour's gate: the fight goes on until someone comes.
		var foe := MapGround.centre("npc", c["npc"])
		var gate := Iso.tile_to_world(int(c["camp"]["x"]) + 1.0, int(c["camp"]["y"]) + 1.0)
		var there := foe.lerp(gate, 0.42)
		if not far and (not _view.has_area() or _view.grow(120.0).has_point(there)):
			MapFight.draw(self, there, fposmod(_now, 2.0e6), signf(foe.x - gate.x) if foe.x != gate.x else 1.0, minf(k, 1.4), _figure_px(minf(k, 1.4)), 0.0, 4, 4, -1, true)
	# Where a fight or an unloading shows. Several columns of one rally arrive together: one fight.
	var fought := {}
	for m: Variant in _marches:
		if not _well_formed(m):
			continue
		if m.has("ally") and _view.has_area() and not _view.intersects(_reach_of(m)):
			continue
		var own: Dictionary = _own.get(MarchesModel.own_id(m), {}) if m.get("mine") == true else {}
		var target := MapGround.middle(map.ground_at(Vector2i(int(m["to"]["x"]), int(m["to"]["y"]))))
		var since := _now - float(m["arriveAt"])
		# Smoke over a colonial post the player's column beat, dying away (GDD §6: fire on colonial targets only).
		if own.get("result", "") == "victory" and not MarchesModel.stays(m) and not MarchesModel.turned(m) and since >= MapFight.DECIDED and since < SMOKE_MS:
			var seed := fposmod(float(m["to"]["x"]) * 0.37 + float(m["to"]["y"]) * 0.11, 1.0)
			Puffs.draw(self, target + Vector2(-6.0 * k, -26.0 * k), t_s, k, seed, 7, Puffs.BURNING, minf(1.0, 1.4 * (1.0 - since / SMOKE_MS)), 150.0, 26.0, 1.7)
			# Our flag over it for a while.
			if not far and since < FLAG_MS:
				FlagCloth.draw(self, target + Vector2(0, 8) * k, 0.42 * k, _now, 1.0 - smoothstep(400.0, 1000.0, since - MapFight.DECIDED) * (1.0 - smoothstep(FLAG_MS - 900.0, FLAG_MS, since)))
		if MarchesModel.waits(m, _now):
			# A rally that gathers: nobody is on the road yet.
			if not far:
				_draw_waiting(m, own)
			continue
		var pos := MarchesModel.seen(m, _now)
		if far and MarchesModel.battle_flash(m, _now):
			BattleFx.star(self, target, (8.0 + 3.0 * sin(since / 70.0)) * k, since / 200.0, 1.0)
		if not far and since >= 0.0 and MarchesModel.battle_flash(m, _now) and not fought.has(target):
			fought[target] = true
			_draw_fight(m, own, target, since, k, _figure_px(k))
		elif not far and MarchesModel.is_aid(m) and since >= 0.0 and pos["leg"] == "at_site":
			var bring := HudIcon.load_texture(String(VillageModel.NEED_ICONS.get(MarchesModel.need_of(m), "lend_hand"))) as Texture2D
			_icons[MarchesModel.need_of(m)] = bring
			fought[target] = true
			MapFight.draw_help(self, target, since, _now < MarchesModel.leave_at(m), k, _figure_px(k), bring)
		# Done, fighting, or a harvest waiting at its site: nothing to draw on the road (the site marker shows it).
		if pos["leg"] == "done" or pos["leg"] == "at_site":
			continue
		var path := _path(m)
		var mine := bool(m.get("mine", false))
		var outbound: bool = pos["leg"] == "outbound"
		var f := float(pos["f"]) if outbound else 1.0 - float(pos["f"])
		var lit := mine and chosen != "" and chosen == MarchesModel.own_id(m)
		_draw_route(path, f, outbound, CHOSEN if lit else ROUTE_MINE if mine else (Color(NeighbourModel.color(int(m["ally"])), 0.5) if m.has("ally") else ROUTE_OTHER), k)
		var tile := RoutePath.point_at(path, f)
		var at := Iso.tile_to_world(tile.x, tile.y)
		var color := (MEDALLION_MINE if mine else MEDALLION_OTHER) if outbound else MEDALLION_RETURN
		if lit:
			_draw_light(at, radius)
		if CampArt.modern:
			_draw_disc(at, radius, color)
		var way := RoutePath.heading_at(path, f) * (1.0 if outbound else -1.0)
		var heading := Iso.tile_to_world(way.x, way.y) - Iso.tile_to_world(0.0, 0.0)
		if heading.length() > 0.001 and not CampArt.modern:
			if m.has("ally"):
				own = {"figures": mini(figures_for(int(m.get("troops", 0))), 7), "cloth": NeighbourModel.color(int(m["ally"]))}
			_draw_band(path, f, outbound, radius, mine, own)
		elif heading.length() > 0.001:
			var walkers := MarchColumn.walkers(own.get("troops", {}), int(own.get("figures", 2)))
			_draw_column(at, radius, heading.normalized(), walkers, MarchColumn.tint(mine, CampArt.modern))
	if not far:
		_draw_watch(k)
	if fought.is_empty() and _raided().is_empty():
		MapFight.release()

## World units per px of the column's sheets, at the size a column has.
func _figure_px(k: float) -> float:
	return MEDALLION_PX * k * FIGURE_DISCS / FIGURE_PX

## The figures of a rally that waits in its camp, and where each stands in the world: the nearer ones last.
static func waiting(m: Dictionary, figures: int) -> Array:
	var out: Array = []
	for who: Array in YARD.slice(0, clampi(figures, 2, YARD.size())):
		out.append([who[0], Iso.tile_to_world(float(m["from"]["x"]) + float(who[1]), float(m["from"]["y"]) + float(who[2]))])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y < b[1].y)
	return out

## A rally that gathers: its fighters stand and sit in the yard of their own camp until it is time to leave.
func _draw_waiting(m: Dictionary, own: Dictionary) -> void:
	var scale_ := MEDALLION_PX * FIGURE_DISCS / FIGURE_PX * YARD_SCALE
	for who: Array in waiting(m, int(own.get("figures", 4))):
		var at: Vector2 = who[1]
		var kind := String(who[0])
		MapSheet.disc(get_canvas_item(), MapSheet.LIFE, at, 6.4 * YARD_SCALE, Color(0.1, 0.06, 0.03, 0.34), 0.5)
		draw_texture_rect_region(FigureLibrary.texture(kind, "idle"), FigureLibrary.rect(kind, "idle", at, scale_), FigureLibrary.region(kind, "idle", 0, FigureLibrary.frame_at(kind, "idle", _now, roundi(at.x))))

## The ring of light round the chosen column, breathing slowly.
func _draw_light(at: Vector2, radius: float) -> void:
	var r := radius * (2.5 + 0.18 * sin(_now / 260.0))
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, r, Color(CHOSEN, 0.24))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, INK, radius * 0.3)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, CHOSEN, radius * 0.17)
	draw_set_transform(Vector2.ZERO)

## The player's march whose column is under `world`, or "": its figures, those who walk behind, or the leader's face over them. A thumb's
## worth of room round each, however far the map is zoomed.
func pick(world: Vector2) -> String:
	var k := maxf(1.0, 1.0 / _zoom)
	var reach := MEDALLION_PX / _zoom * 0.75
	var best := ""
	var nearest := reach
	for m: Variant in _marches:
		if not _well_formed(m) or m.get("mine") != true or MarchesModel.waits(m, _now):
			continue
		var pos := MarchesModel.seen(m, _now)
		if not pos["leg"] in ["outbound", "returning"]:
			continue
		var outbound: bool = pos["leg"] == "outbound"
		var path := _path(m)
		var f := float(pos["f"]) if outbound else 1.0 - float(pos["f"])
		var tile := RoutePath.point_at(path, f)
		var at := Iso.tile_to_world(tile.x, tile.y)
		var way := RoutePath.heading_at(path, f) * (1.0 if outbound else -1.0)
		var back := -(Iso.tile_to_world(way.x, way.y) - Iso.tile_to_world(0.0, 0.0)).normalized() * MEDALLION_PX / _zoom
		for spot: Vector2 in [at, at + back, at + back * 2.0, at - Vector2(0.0, 27.0 * k), at - Vector2(0.0, 54.0 * k)]:
			var d := spot.distance_to(world)
			if d < nearest:
				nearest = d
				best = MarchesModel.own_id(m)
	return best

## The box a column can be in, with room for its way round.
static func _reach_of(m: Dictionary) -> Rect2:
	var a := Iso.tile_center(int(m["from"]["x"]), int(m["from"]["y"]))
	return Rect2(a, Vector2.ZERO).expand(Iso.tile_center(int(m["to"]["x"]), int(m["to"]["y"]))).grow(260.0)

## The route on the ground: footprints where the column has walked, and a dotted line where it is still to go. Each is one batch of short lines.
func _draw_route(path: PackedVector2Array, f: float, outbound: bool, color: Color, k: float) -> void:
	var prints := PackedVector2Array()
	var dots := PackedVector2Array()
	var total := 0.0
	var pts := PackedVector2Array()
	for q: Vector2 in path:
		pts.append(Iso.tile_to_world(q.x, q.y))
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var walked := total * f
	var step := 9.0 * k
	var gone := 0.0
	var next := step
	var n := 0
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		if d <= 0.0:
			continue
		var dir := (pts[i + 1] - pts[i]) / d
		var side := Vector2(-dir.y, dir.x * 0.6)
		while next <= gone + d:
			var p := pts[i] + dir * (next - gone)
			var behind := next < walked if outbound else next > walked
			if behind:
				var foot := p + side * (3.4 * k if n % 2 == 0 else -3.4 * k)
				prints.append(foot - dir * 2.1 * k)
				prints.append(foot + dir * 2.1 * k)
			elif n % 2 == 0:
				dots.append(p - dir * 3.4 * k)
				dots.append(p + dir * 3.4 * k)
			next += step
			n += 1
		gone += d
	if dots.size() > 1:
		draw_multiline(dots, Color(INK, color.a * 0.55), 5.4 * k)
		draw_multiline(dots, color, 3.2 * k)
	if prints.size() > 1:
		draw_multiline(prints, Color(0.22, 0.13, 0.08, 0.62 * minf(1.0, color.a * 1.4)), 2.7 * k)

## The band on the road: everyone follows the same way, so the column bends with it. The leader walks at the march's own place.
func _draw_band(path: PackedVector2Array, f: float, outbound: bool, radius: float, mine: bool, own: Dictionary) -> void:
	var tiles := RoutePath.length(path)
	if tiles <= 0.0:
		return
	var disc := radius * 2.0
	# A disc of the screen in tiles along the way (a tile is about 54 px across on the slant).
	var unit := disc / 54.0 * 1.25
	var slots: Array = []
	for name: String in COLUMN_JOINS.slice(0, 2 if WarMap.is_far(_zoom) else int(own.get("figures", 4))):
		var slot: Array = COLUMN_SLOTS[name]
		var at_f := f - (float(slot[1]) * unit / tiles) * (1.0 if outbound else -1.0)
		var t := RoutePath.point_at(path, clampf(at_f, 0.0, 1.0))
		var way := RoutePath.heading_at(path, clampf(at_f, 0.0, 1.0)) * (1.0 if outbound else -1.0)
		var dir := (Iso.tile_to_world(way.x, way.y) - Iso.tile_to_world(0.0, 0.0)).normalized()
		slots.append([Iso.tile_to_world(t.x, t.y) + Vector2(-dir.y, dir.x * 0.6) * float(slot[2]) * disc, dir, String(slot[0]), name])
	slots.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	var scale_ := disc * FIGURE_DISCS / FIGURE_PX
	var k := disc / MEDALLION_PX
	# Dust behind the feet of a band on the move.
	for s: Array in slots:
		if s[3] in ["mule", "last", "b1"]:
			Puffs.draw(self, s[0] - (s[1] as Vector2) * 9.0 * k, _now / 1000.0 * 1.6, k, fposmod(float(s[3].hash() % 97) / 97.0, 1.0), 3, Puffs.DUST, 0.42, 20.0, 6.0, 0.55)
	for s: Array in slots:
		var at: Vector2 = s[0]
		var kind := String(s[2])
		MapSheet.disc(get_canvas_item(), MapSheet.LIFE, at, (13.0 if kind == "mule" else 6.4) * k, Color(0.1, 0.06, 0.03, 0.34), 0.5)
		if s[3] == "flag":
			var plain: Variant = null if mine else own.get("cloth", MapOverlay.BASE_OTHER)
			FlagCloth.draw(self, at + Vector2(4.0, -5.0) * k, 0.29 * k, _now, 0.0, plain, 182.0, -1.0 if (s[1] as Vector2).x > 0.0 else 1.0)
		draw_texture_rect_region(FigureLibrary.texture(kind, "walk"), FigureLibrary.rect(kind, "walk", at, scale_), FigureLibrary.region(kind, "walk", MarchColumn.way_for(s[1]), FigureLibrary.frame_at(kind, "walk", int(_now + String(s[3]).hash() % 700))))
	var face := _face_of(String(own.get("lead", "")))
	if face != null:
		var head := Iso.tile_to_world(RoutePath.point_at(path, f).x, RoutePath.point_at(path, f).y) - Vector2(0.0, 54.0 * k)
		_draw_face(face, head, 13.5 * k, k)

## A hero's portrait, or null. Kept here: a drawing holds no reference to its pictures, and one that nobody keeps is freed before it shows.
func _face_of(hero: String) -> Texture2D:
	if hero == "":
		return null
	if not _faces.has(hero):
		_faces[hero] = HudIcon.load_texture("hero_" + hero)
	return _faces[hero]

## The leading hero's portrait over the column, round, on a small pointer.
func _draw_face(face: Texture2D, at: Vector2, r: float, k: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-5.0 * k, r * 0.8), at + Vector2(5.0 * k, r * 0.8), at + Vector2(0.0, r + 7.0 * k)]), INK)
	draw_circle(at, r + 2.6 * k, INK)
	draw_circle(at, r + 1.4 * k, MEDALLION_MINE)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	# The portraits are taller than wide: a square from their upper part, where the face is.
	var size := face.get_size()
	var side := minf(size.x, size.y)
	for i in 28:
		var d := Vector2.from_angle(TAU * i / 28.0)
		pts.append(at + d * r)
		uvs.append((Vector2(size.x * 0.5, side * 0.44) + d * side * 0.42) / size)
	draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, face)

## The fight at the target after a column arrives (MapFight): a beaten post falls only when it is won, and dust and smoke hang over it.
func _draw_fight(m: Dictionary, own: Dictionary, target: Vector2, since: float, k: float, px: float) -> void:
	var tile := Vector2i(int(m["to"]["x"]), int(m["to"]["y"]))
	var post: Dictionary = _posts.get(tile, {})
	var stands := not _post_at(tile).is_empty()
	# One's own result comes with the report; anyone's shows in whether the post still stands.
	var won := 1 if own.get("result", "") == "victory" or (not stands and not post.is_empty()) else (0 if own.get("result", "") == "defeat" or (stands and since > MapFight.DECIDED) else -1)
	if not stands and not post.is_empty():
		var left := MapFight.post(since)
		if left > 0.0:
			var piece := MapArt.npc_piece(String(post["kind"]), int(post["level"]))
			if MapArt.has(piece):
				var box := MapArt.rect(piece, target)
				# It goes down into its own dust.
				var high := box.size.y * left
				draw_texture_rect_region(MapArt.texture(piece), Rect2(box.position.x, box.end.y - high, box.size.x, high), _whole(piece), Color(1, 1, 1, minf(1.0, left * 2.0)))
	var side := signf(Iso.tile_center(int(m["from"]["x"]), int(m["from"]["y"])).x - target.x)
	var troops := 0
	for n: Variant in (own.get("troops", {}) as Dictionary).values():
		troops += int(n)
	MapFight.draw(self, target, since, side if side != 0.0 else -1.0, k, px, _girth(m), MapFight.figures(troops if troops > 0 else 60), 3 + clampi(int(post.get("level", 4)) / 4, 0, 3), won)
	if won == 1 and since > MapFight.DECIDED - 100.0:
		var b := (since - MapFight.DECIDED + 100.0) / 1000.0
		for j in 9:
			var a := TAU * j / 9.0
			Puffs.draw(self, target + Vector2(cos(a) * 40.0, sin(a) * 18.0) * k, b * 2.0 + 0.4, k, j * 0.23, 3, Puffs.DUST, clampf(2.2 - b, 0.0, 1.0), 44.0, 8.0, 1.7)
	elif won == -1 or since < MapFight.DECIDED:
		for j in 4:
			Puffs.draw(self, target + Vector2(-30.0 + 20.0 * j, 12.0) * k, since / 1000.0, k, j * 0.31, 2, Puffs.DUST, 0.5, 26.0, 8.0, 1.0)

## How far to the side the ground of a march's target reaches from its middle, as its picture fills it.
func _girth(m: Dictionary) -> float:
	var ground := map.ground_at(Vector2i(int(m["to"]["x"]), int(m["to"]["y"])))
	return (Iso.tile_to_world(ground.size.x, 0.0) - Iso.tile_to_world(0.0, 0.0)).x * 0.5

static func _whole(piece: String) -> Rect2:
	return Rect2(Vector2.ZERO, MapArt.texture(piece).get_size())

## The player's fight that can be watched now, as its report came: [the march, where its sign stands], or [] when there is none.
func _watchable() -> Array:
	for m: Variant in _marches:
		if not _well_formed(m) or m.get("mine") != true or MarchesModel.stays(m) or MarchesModel.turned(m):
			continue
		var since := _now - float(m["arriveAt"])
		var own: Dictionary = _own.get(String(m.get("id", "")), {})
		if since > 1500.0 and since < WATCH_MS and String(own.get("result", "")) in ["victory", "defeat"]:
			return [m, MapGround.middle(map.ground_at(Vector2i(int(m["to"]["x"]), int(m["to"]["y"])))) - Vector2(0.0, 74.0 * maxf(1.0, 1.0 / _zoom))]
	return []

## The march whose fight is watched by a tap at `world`, or "".
func pick_fight(world: Vector2) -> String:
	if map == null or map.snapshot.is_empty() or WarMap.is_far(_zoom):
		return ""
	var w := _watchable()
	return String(w[0]["id"]) if not w.is_empty() and world.distance_to(w[1]) < MEDALLION_PX / _zoom * 0.9 else ""

## A round sign over the fight: tap it to watch.
func _draw_watch(k: float) -> void:
	var w := _watchable()
	if w.is_empty():
		return
	var at: Vector2 = w[1]
	var r := (15.0 + 0.8 * sin(_now / 210.0)) * k
	draw_colored_polygon(PackedVector2Array([at + Vector2(-5.0 * k, r * 0.8), at + Vector2(5.0 * k, r * 0.8), at + Vector2(0.0, r + 7.0 * k)]), INK)
	draw_circle(at, r + 1.6 * k, INK)
	draw_circle(at, r, MEDALLION_MINE)
	draw_circle(at, r - 2.4 * k, Color("7a2f1f"))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-4.4, -6.4) * k, at + Vector2(7.4, 0.0) * k, at + Vector2(-4.4, 6.4) * k]), Color("fff3d2"))

## A flat disc on the ground.
func _draw_disc(at: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius * 1.25, Color(color, color.a * 0.55))
	draw_arc(Vector2.ZERO, radius * 1.25, 0.0, TAU, 28, INK, 2.0)
	draw_set_transform(Vector2.ZERO)

## The walkers and vehicles (MarchColumn.walkers), farthest first so the nearer one covers the other.
func _draw_column(at: Vector2, radius: float, dir: Vector2, walkers: Array, tint := Color.WHITE) -> void:
	var way := MarchColumn.way_for(dir)
	if dir.y < 0.0:
		walkers.reverse()
	walkers.reverse()
	for w: Array in walkers:
		var kind := String(w[0])
		var scale_ := radius * 2.0 * FIGURE_DISCS * MarchColumn.size_of(kind) / FIGURE_PX
		var pos := at - dir * float(w[1]) * radius * 2.0
		draw_texture_rect_region(FigureLibrary.texture(kind, "walk"), FigureLibrary.rect(kind, "walk", pos, scale_), FigureLibrary.region(kind, "walk", way, FigureLibrary.frame_at(kind, "walk", _now)), tint)
