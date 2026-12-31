class_name WarMap
extends Node2D
## The whole country at once: when the camera is far out, the ground becomes a chart (map_ground.gdshader, `far`) and this draws what a
## leader wants to know on it: the regions by name and who holds them, the great forts, the alliance halls, the other camps as small marks,
## the sights, and the player's own camp under its flag. Marks keep their size on the screen. The near map's own places fade out as it comes.

## The view zooms between which the near map gives way to the chart.
const NEAR := 0.27
const FULL := 0.17
const FONT := preload("res://fonts/IBMPlexSansArabic-Bold.ttf")
const INK := Color("2a160d")
const PAPER := Color("fbf0d6")
const HELD := Color("8c2f1f")
const FREE := Color("2f6b35")
const OWN_WASH := Color("e0b43c")
## Name sizes in CSS px, at the farthest view and nearer in.
const NAME_FAR := 11.5
const NAME_NEAR := 19.0
## Forts on the chart by tier: only those worth planning for. Picture widths in CSS px.
const FORT_PX := {1: 0.0, 2: 21.0, 3: 38.0}
const STRONGHOLD_PX := 46.0
const HALL_PX := 24.0
const SIGHT_PX := 34.0
const OWN_PX := 38.0

var map: WorldMap
var _zoom := 1.0
var _now := 0.0
var _view := Rect2()
var _drawn_view := Rect2()
var _drawn_at := 0.0
var _centres := PackedVector2Array()
## What the last drawing held (tests).
var names_drawn := 0
var forts_drawn := 0

## How much of the chart shows at `view_zoom`: 0 near, 1 far.
static func share(view_zoom: float) -> float:
	return 1.0 - smoothstep(FULL, NEAR, view_zoom)

## True when a tap means "go there", not "what is on this tile".
static func is_far(view_zoom: float) -> bool:
	return share(view_zoom) > 0.5

func setup(m: WorldMap) -> void:
	map = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func set_centres(centres: PackedVector2Array) -> void:
	_centres = centres

func tick(now_ms: float, view: Rect2, view_zoom: float) -> void:
	_now = now_ms
	_view = view
	_zoom = maxf(view_zoom, 0.0001)
	var shown := share(view_zoom)
	visible = shown > 0.01
	if not visible:
		return
	self_modulate.a = shown
	# Everything on it stands still but the flags: drawn anew when the camera moves, else a dozen times a second.
	if view != _drawn_view or _now - _drawn_at > 80.0 or _now < _drawn_at:
		_drawn_view = view
		_drawn_at = _now
		queue_redraw()

func _draw() -> void:
	names_drawn = 0
	forts_drawn = 0
	if map == null or map.snapshot.is_empty():
		return
	var k := 1.0 / _zoom
	var seen := _view.grow(70.0 * k)
	var snap := map.snapshot
	var marks: Array = []
	var under_free := {}
	for s: Dictionary in map.sights():
		marks.append([Iso.tile_to_world(s["x"], s["y"]), func(at: Vector2) -> void: _mark("sight_" + String(s["id"]), at, SIGHT_PX * k)])
	for n: Dictionary in snap["npcs"]:
		var wide := fort_px(n)
		if wide > 0.0:
			marks.append([Iso.tile_center(int(n["x"]), int(n["y"])), func(at: Vector2) -> void: _fort(n, at, wide * k)])
	for h: Dictionary in snap["hqs"]:
		marks.append([Iso.tile_center(int(h["x"]), int(h["y"])), func(at: Vector2) -> void: _mark(MapArt.hq_piece(int(h.get("level", 1))), at, HALL_PX * k)])
	for b: Dictionary in snap["bases"]:
		if not b["mine"]:
			marks.append([Iso.tile_to_world(int(b["x"]) + 1.0, int(b["y"]) + 1.0), func(at: Vector2) -> void: _camp(b, at, k)])
	for c: Dictionary in NeighbourModel.camps(snap):
		marks.append([Iso.tile_to_world(int(c["x"]) + 1.0, int(c["y"]) + 1.0), func(at: Vector2) -> void: _hut(at, k * 0.8, NeighbourModel.color(int(c["ally"])))])
	for l: Dictionary in MapPlaces.freed(snap):
		marks.append([Iso.tile_center(int(l["at"]["x"]), int(l["at"]["y"])), func(at: Vector2) -> void: _mark("fortress_free", at, STRONGHOLD_PX * k)])
		under_free[int(l["region"])] = Iso.tile_center(int(l["at"]["x"]), int(l["at"]["y"])) + Vector2(0.0, 24.0 * k)
	for c: Dictionary in NeighbourModel.calls(snap, Vector2i.ZERO, _now):
		marks.append([Iso.tile_center(int(c["npc"]["x"]), int(c["npc"]["y"])), func(at: Vector2) -> void: _alarm(at, k)])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for m: Array in marks:
		if seen.has_point(m[0]):
			(m[1] as Callable).call(m[0])
	var own := map.own_base_tile()
	if own.x >= 0:
		_own(Iso.tile_to_world(own.x + 1.0, own.y + 1.0), k)
	# A name stands under its region's stronghold while there is one, and clear of the player's own camp.
	var under := under_free.duplicate()
	for n: Dictionary in snap["npcs"]:
		if n.get("region") != null and String(n["kind"]) == "fortified_line":
			under[int(n["region"])] = Iso.tile_center(int(n["x"]), int(n["y"])) + Vector2(0.0, 24.0 * k)
	var home := Iso.tile_to_world(own.x + 1.0, own.y + 1.0) if own.x >= 0 else Vector2(INF, INF)
	_lands(k, under)
	var names: Array = []
	for id in _centres.size():
		var c: Vector2 = under.get(id, Iso.tile_to_world(_centres[id].x, _centres[id].y))
		if absf(c.x - home.x) < 62.0 * k and absf(c.y - home.y) < 24.0 * k:
			c.y = home.y + 25.0 * k
		if seen.has_point(c) and Country.name_of(id) != "":
			names.append([id, c])
	names_drawn = names.size()
	# The rims of all the names, then their letters, then the flags: each kind is one order to the graphics card.
	for rim: bool in [true, false]:
		for n: Array in names:
			_name(n[0], n[1], k, rim)
	draw_set_transform(Vector2.ZERO)
	for n: Array in names:
		if map.liberated.has(n[0]):
			_flag_of(n[0], n[1], k, under_free.has(n[0]))

## The three lands by name, wide and faint under everything else, as on a school map.
func _lands(k: float, under: Dictionary) -> void:
	var sums := {}
	for id in _centres.size():
		var land := LandLook.of_region(id) if _centres.size() == 36 else LandLook.FIRST
		var s: Array = sums.get(land, [Vector2.ZERO, 0])
		sums[land] = [s[0] + _centres[id], int(s[1]) + 1]
	if sums.size() < 2:
		return
	for land: String in sums:
		var middle: Vector2 = sums[land][0] / float(sums[land][1])
		var text := LandLook.title(land)
		var size := 120
		var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var scale_ := 40.0 * k / size
		# Between the names of the regions, not over one.
		var at := Iso.tile_to_world(middle.x, middle.y)
		var best := INF
		for down: float in [0.0, -20.0, 20.0, -40.0, 40.0, -60.0, 60.0]:
			var near := 0.0
			for id in _centres.size():
				var name_at: Vector2 = under.get(id, Iso.tile_to_world(_centres[id].x, _centres[id].y))
				var d := name_at + Vector2(0.0, 6.0 * k) - (at + Vector2(0.0, down * k))
				near += maxf(0.0, 1.0 - absf(d.y) / (34.0 * k)) * maxf(0.0, 1.0 - absf(d.x) / (150.0 * k))
			if near + absf(down) * 0.001 < best:
				best = near + absf(down) * 0.001
				middle = Vector2(0.0, down * k)
		draw_set_transform(at + middle + Vector2(-wide * 0.5 * scale_, 14.0 * k), 0.0, Vector2.ONE * scale_)
		draw_string_outline(FONT, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 18, Color(PAPER, 0.55))
		draw_string(FONT, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, 0.55))
	draw_set_transform(Vector2.ZERO)

## How wide a target's mark is, in CSS px (0: not on the chart).
static func fort_px(n: Dictionary) -> float:
	var kind := String(n["kind"])
	if kind == "fortified_line":
		return STRONGHOLD_PX
	return float(FORT_PX.get(MapArt.tier(int(n["level"])), 0.0)) if kind == "garrison" else 0.0

func _mark(piece: String, at: Vector2, wide: float) -> void:
	if not MapArt.has(piece):
		return
	var box := MapArt.rect(piece, Vector2.ZERO)
	var scale_ := wide / box.size.x
	draw_texture_rect(MapArt.texture(piece), Rect2(at + box.position * scale_, box.size * scale_), false)

func _fort(n: Dictionary, at: Vector2, wide: float) -> void:
	forts_drawn += 1
	MapSheet.disc(get_canvas_item(), MapSheet.PLACES, at, wide * 0.56, Color(HELD, 0.32), 0.5)
	MapSheet.disc(get_canvas_item(), MapSheet.PLACES, at, wide * 0.5825, Color(HELD, 0.9), 0.5, "ring")
	_mark(MapArt.npc_piece(String(n["kind"]), int(n["level"])), at, wide)

func _camp(b: Dictionary, at: Vector2, k: float) -> void:
	var mine: Variant = map.own_alliance()
	var ally: bool = mine != null and b.get("alliance") == mine
	_hut(at, k, MapOverlay.BASE_ALLY if ally else Color("7d8fb5"))

## A small house under a coloured roof.
func _hut(at: Vector2, k: float, color: Color) -> void:
	var r := 4.6 * k
	var box := Rect2(at - Vector2(1.6, 1.8) * r, Vector2(3.2, 3.0) * r)
	MapSheet.draw(get_canvas_item(), MapSheet.PLACES, "hut", box)
	MapSheet.draw(get_canvas_item(), MapSheet.PLACES, "hut_roof", box, color)

## A neighbour calling for help: a red dot with rings.
func _alarm(at: Vector2, k: float) -> void:
	var f := fposmod(_now / 1100.0, 1.0)
	draw_circle(at, 4.4 * k, PAPER)
	draw_circle(at, 3.4 * k, MapOverlay.NPC_HOSTILE)
	draw_arc(at, (4.0 + 11.0 * f) * k, 0.0, TAU, 24, Color(MapOverlay.NPC_HOSTILE, 0.9 * (1.0 - f)), 2.0 * k, true)

func _own(at: Vector2, k: float) -> void:
	var beat := 0.5 + 0.5 * sin(_now / 420.0)
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, (25.0 + 3.0 * beat) * k, Color(OWN_WASH, 0.42))
	draw_arc(Vector2.ZERO, (25.0 + 3.0 * beat) * k, 0.0, TAU, 40, OWN_WASH, 2.0 * k, true)
	draw_set_transform(Vector2.ZERO)
	_mark(MapArt.camp_piece(map.own_look, map.own_home()), at, OWN_PX * k)
	FlagCloth.draw(self, at + Vector2(9.0, 6.0) * k, 0.27 * k, _now, 0.0, null, 190.0)

## How tall a region's name is, in CSS px.
func _name_css() -> float:
	return lerpf(NAME_NEAR, NAME_FAR, smoothstep(0.045, 0.16, 0.205 - _zoom))

## A region's name at `at`: its pale rim, or its letters, green where it is free.
func _name(id: int, at: Vector2, k: float, rim: bool) -> void:
	var text := Country.name_of(id)
	var css := _name_css()
	const SHARP := 4.0
	var size := roundi(css * SHARP)
	var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var scale_ := k / SHARP
	draw_set_transform(at + Vector2(-wide * 0.5 * scale_, css * 0.36 * k), 0.0, Vector2.ONE * scale_)
	if rim:
		draw_string_outline(FONT, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, roundi(4.4 * SHARP), Color(PAPER, 0.92))
	else:
		draw_string(FONT, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, FREE if map.liberated.has(id) else INK)

## The flag over a free region's name, in the colours of who holds it.
func _flag_of(id: int, at: Vector2, k: float, over_fortress: bool) -> void:
	var plain: Variant = null
	for l: Dictionary in map.snapshot["liberations"]:
		if int(l["region"]) == id and l.get("until") == null and l.get("ally") != null:
			plain = NeighbourModel.color(int(l["ally"]))
	FlagCloth.draw(self, at + (Vector2(0.0, -40.0) if over_fortress else Vector2(-5.0, -_name_css() * 0.62)) * k, 0.16 * k, _now, 0.0, plain)
