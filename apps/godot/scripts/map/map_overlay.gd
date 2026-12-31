class_name MapOverlay
extends Node2D
## Bases, NPC targets, resource sites and alliance HQs, drawn above the ground (the marching columns are MarchMarkers).
## The pictures are MapArt's; rings and glows under them say whose they are. Canvas text is limited to NPC level numbers and 2-4 character ASCII HQ tags (rule 6).

const BASE_SPAN := 2
const BASE_OWN := Color("e0b43c")
const BASE_ALLY := Color("3fae6a")
const BASE_OTHER := Color("9fb0d0")
const NPC_HOSTILE := Color("c2412d")
const OUTLINE := Color(1.0, 0.95, 0.72)
const NPC_SIZE := 1.45
const NPC_BADGE_RADIUS := 13.0
const BADGE_RIM := 2.6
const BADGE_FILL := Color("2b2219")
const BADGE_RING := Color("c8964a")
const BADGE_RING_FORTIFIED := Color("d0573a")
const SITE_SIZE := 0.9
const SITE_BADGE_RADIUS := 9.5
const SITE_BADGE_FONT := 14
const SITE_POLE := Color("6f6c64")
const SITE_TAKEN_TINT := Color(0.62, 0.58, 0.55)
const SITE_FLAG_OTHER := Color("9fb0d0")
const SITE_FLAG_MINE := Color("e0b43c")
const HQ_OWN := Color("2f9e8f")
const HQ_OTHER := Color("6a55a8")
const ZONE_FILL := Color(0.18, 0.62, 0.56, 0.22)
const ZONE_EDGE := Color(0.18, 0.62, 0.56, 0.75)
## The tiles a pending alliance building may take (picked on the map).
const SPOT_FILL := Color(0.86, 0.72, 0.28, 0.45)
const SPOT_EDGE := Color(1.0, 0.92, 0.5, 0.9)
const BUILDING_PENDING := Color("d9cfb0")
const BUILDING_CUT := Color(0.62, 0.62, 0.64, 0.92)
## The ground of a site: sand while it is built (with scaffold lines), gold when finished, grey when cut off.
const GHOST_HAMMER_ALPHA := 0.6
const TEXT_SUPERSAMPLE := 4
const BADGE_FONT := 16
const BADGE_TYPEFACE := preload("res://fonts/IBMPlexSansArabic-Regular.ttf")
const BADGE_HEIGHT := 26.0
const BADGE_MIN_WIDTH := 44.0
## Player names are checked by the server (validatePlayerName: Latin or Arabic letters, digits, a few joiners, up to 12); the
## map only refuses control characters and anything longer than a badge holds.
const NAME_PATTERN := "^[^\\x00-\\x1f\\x7f]{1,12}$"
const TAG_PATTERN := "^[A-Z0-9]{2,4}$"

enum Mode { SEAMS, OBJECTS, BADGES }

var map: WorldMap
## SEAMS draws the liberation wash and region borders (under the props); OBJECTS draws bases, NPCs and HQs (above them);
## BADGES their levels, needs and names, over the people who stand by them.
var mode := Mode.OBJECTS
## How many times the overlay has been drawn (used by tests to prove the draw code ran).
var draw_count := 0
## The selected target or tile (x, y), or (-1, -1): marked by MapSelection.
var selected := Vector2i(-1, -1)
## The viewer's alliance territory (tiles), drawn on the ground under the camps with a line round it.
var zone_tiles: Array[Vector2i] = []
var _zone_edge := PackedVector2Array()
var spot_tiles: Array[Vector2i] = []
## The ghost of an alliance building being placed: its tile (AllianceGhostModel.NO_TILE for none) and whether the spot is valid.
var ghost_tile := AllianceGhostModel.NO_TILE
var ghost_ok := true
## The part of the map that is drawn, in world px: what the camera sees and a wide edge round it, so hundreds of places far away cost a
## phone nothing. Empty draws them all (tests, map shots).
var window := Rect2()
const WINDOW_EDGE := 500.0
## Room for what rises above a place or hangs under it.
const PLACE_REACH := 260.0
var _name_re := RegEx.create_from_string(NAME_PATTERN)
var _tag_re := RegEx.create_from_string(TAG_PATTERN)

func setup(m: WorldMap) -> void:
	map = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

## The camera shows `view` now: drawn again only when it nears the edge of what was drawn, or shows far less than that.
func set_window(view: Rect2) -> void:
	if window.has_area() and window.encloses(view.grow(WINDOW_EDGE * 0.3)) and window.size.x < view.size.x * 2.5 + WINDOW_EDGE * 4.0:
		return
	window = view.grow(WINDOW_EDGE + view.size.x * 0.4)
	queue_redraw()

func _draw() -> void:
	if map == null or map.size == 0:
		return
	draw_count += 1
	if mode == Mode.SEAMS:
		# The ground draws the borders and the liberated wash now (map_ground.gdshader).
		return
	var snap := map.snapshot
	if mode == Mode.BADGES:
		for p: Array in places_in_order(snap):
			(p[1] as Callable).call(p[2])
		return
	for t: Vector2i in zone_tiles:
		draw_colored_polygon(Iso.footprint(t.x, t.y, 1, 1), ZONE_FILL)
	if _zone_edge.size() > 1:
		draw_multiline(_zone_edge, ZONE_EDGE, 2.5)
	for t: Vector2i in spot_tiles:
		var lit := Iso.footprint(t.x, t.y, 1, 1)
		draw_colored_polygon(lit, SPOT_FILL)
		# A rim per tile: the lit set is the ground's own colour under a tint, so its edge is what the eye finds.
		draw_polyline(PackedVector2Array([lit[0], lit[1], lit[2], lit[3], lit[0]]), SPOT_EDGE, 1.5)
	# First what lies on the ground, then what stands on it, from the back of the map to the front, so what is nearer covers what is
	# behind it.
	var places := places_in_order(snap)
	_lines.clear()
	for p: Array in places:
		(p[3] as Callable).call(p[2])
	for stroke: Array in _lines.values():
		draw_multiline(stroke[1], stroke[0], stroke[2], stroke[3])
	for p: Array in places:
		(p[0] as Callable).call(p[2])
	_draw_ghost()

## Every place of the snapshot as [how to draw it, how to draw its badge, it, how to draw the ground under it], the farthest first.
func places_in_order(snap: Dictionary) -> Array:
	var how := {
		"village": [_draw_village, _badge_village], "site": [_draw_site, _badge_site], "base": [_draw_base, _badge_base], "neighbour": [_draw_neighbour, _badge_neighbour],
		"npc": [_draw_npc, _badge_npc], "freed": [_draw_freed, _badge_none], "hq": [_draw_hq, _badge_hq], "ally": [_draw_ally, _badge_ally], "sight": [_draw_sight, _badge_none],
	}
	var under := {"base": _ground_base, "neighbour": _ground_neighbour, "npc": _ground_npc, "freed": _ground_freed, "hq": _ground_hq}
	var seen := window.grow(PLACE_REACH)
	return MapPlaces.all(snap, map.sights(), map.own_look).filter(func(p: Dictionary) -> bool: return not window.has_area() or seen.has_point(p["centre"])).map(func(p: Dictionary) -> Array: return [how[p["kind"]][0], how[p["kind"]][1], p["it"], under.get(p["kind"], _badge_none)])

## Lines waiting to be drawn, by colour and width: [colour, points in pairs, width, smooth]. One stroke each, however many rings there are.
var _lines := {}

func _line(points: PackedVector2Array, color: Color, width: float, smooth := false) -> void:
	var key := "%s %.1f" % [color.to_html(), width]
	if not _lines.has(key):
		_lines[key] = [color, PackedVector2Array(), width, smooth]
	var so_far: PackedVector2Array = _lines[key][1]
	so_far.append_array(points)
	_lines[key][1] = so_far

func _disc(at: Vector2, half: Vector2, color: Color) -> void:
	MapSheet.disc(self, MapSheet.PLACES, at, half.x, color, half.y / half.x)

func _draw_sight(s: Dictionary) -> void:
	var piece := "sight_" + String(s["id"])
	if MapArt.has(piece):
		_draw_piece(piece, Iso.tile_to_world(s["x"], s["y"]))

func _badge_none(_place: Dictionary) -> void:
	pass

## An owner-coloured glow on the ground round a camp, so whose it is shows from afar.
func _ground_base(b: Dictionary) -> void:
	var tint := _relation_color(_relation(b))
	for step in 4:
		_disc(Iso.tile_to_world(int(b["x"]) + 1.0, int(b["y"]) + 1.0), Vector2(112.0, 60.0) * (1.0 - 0.07 * step), Color(tint, 0.13))

func _draw_base(b: Dictionary) -> void:
	var centre := Iso.tile_to_world(int(b["x"]) + 1.0, int(b["y"]) + 1.0)
	var abroad := LandLook.of_camp(b) != LandLook.under(b)
	if abroad:
		_draw_settled(centre, b, false)
	_draw_piece("expedition" if b.has("tents") and MapArt.has("expedition") else MapArt.camp_piece(map.look_of(b), LandLook.of_camp(b)), centre)
	if abroad:
		_draw_settled(centre, b, true)

## What a camp far from home takes from the land it stands on: that land's trees behind it, and bushes and stones along its front.
const SETTLED := [["palm", Vector2(-92.0, -26.0), 1.25], ["olive", Vector2(96.0, -18.0), 1.2], ["oleander", Vector2(-74.0, 34.0), 1.1], ["rocks", Vector2(84.0, 30.0), 0.8], ["bush", Vector2(-30.0, 58.0), 1.0]]

func _draw_settled(centre: Vector2, b: Dictionary, front: bool) -> void:
	var art := map.world_art()
	if art == null:
		return
	var pick := int(b["x"]) * 31 + int(b["y"])
	var land := LandLook.under(b)
	for i in SETTLED.size():
		var at: Vector2 = SETTLED[i][1]
		if (at.y > 0.0) != front or art.frames_of(SETTLED[i][0], land).is_empty():
			continue
		var f: Dictionary = art.atlas["frames"][art.frame_of(SETTLED[i][0], GroundMath.hash01(pick, i, 7), land)]
		var k: float = art.scale * float(SETTLED[i][2])
		draw_texture_rect_region(art.atlas["texture"], Rect2(centre + at - Vector2(f["ax"], f["ay"]) * k, Vector2(f["w"], f["h"]) * k), Rect2(f["x"], f["y"], f["w"], f["h"]))

## A camp the game runs: a player's camp in its alliance's colour, with a second ring on the ground so it is not taken for a player's.
func _ground_neighbour(c: Dictionary) -> void:
	var centre := Iso.tile_to_world(int(c["x"]) + 1.0, int(c["y"]) + 1.0)
	var tint := NeighbourModel.color(int(c["ally"]))
	for step in 3:
		_disc(centre, Vector2(112.0, 60.0) * (1.0 - 0.08 * step), Color(tint, 0.13))
	_line(_pairs(_oval(centre, Vector2(114.0, 61.0))), Color(tint, 0.75), 2.6, true)

func _draw_neighbour(c: Dictionary) -> void:
	var centre := Iso.tile_to_world(int(c["x"]) + 1.0, int(c["y"]) + 1.0)
	_draw_piece(MapArt.camp_piece(int(c["look"]), LandLook.under(c)), centre)

func _badge_neighbour(c: Dictionary) -> void:
	var foot := Iso.tile_to_world(int(c["x"]) + 2.0, int(c["y"]) + 2.0) + Vector2(0.0, 4.0)
	_draw_plate("[%s] %s" % [NeighbourModel.tag(int(c["ally"])), NeighbourModel.camp_name(c)], foot, NeighbourModel.color(int(c["ally"])))

## A region's fortress after it was taken: open, roofed and planted, in the colours of who holds it (their flag is MapLife's).
func _draw_freed(f: Dictionary) -> void:
	_draw_piece("fortress_free", Iso.tile_center(int(f["x"]), int(f["y"])))

func _ground_freed(f: Dictionary) -> void:
	var c := Iso.tile_center(int(f["x"]), int(f["y"]))
	var l: Dictionary = f["liberation"]
	var tint := NeighbourModel.color(int(l["ally"])) if l.get("ally") != null else BASE_ALLY
	for step in 3:
		_disc(c, Vector2(262.0, 140.0) * (1.0 - 0.07 * step), Color(tint, 0.10))

func _badge_base(b: Dictionary) -> void:
	var corners := Iso.footprint(int(b["x"]), int(b["y"]), BASE_SPAN, BASE_SPAN)
	_draw_badge(b, corners[2] + Vector2(0, 4), _relation_color(_relation(b)))

static func _oval(centre: Vector2, half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 32:
		out.append(centre + Vector2.from_angle(TAU * i / 32.0) * half)
	return out

## A closed line as pairs of points.
static func _pairs(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		out.append(line[i])
		out.append(line[(i + 1) % line.size()])
	return out

## A rounded name plate under the base in the owner colour. Canvas text stays short ASCII (rule 6): a handle in
## another script gets a plain coloured plate with no text.
func _draw_badge(b: Dictionary, top_centre: Vector2, color: Color) -> void:
	_draw_plate(_badge_text(b), top_centre, color)

func _draw_plate(text: String, top_centre: Vector2, color: Color) -> void:
	# The project font (IBM Plex Sans Arabic): it has the Latin and the Arabic letters a player name may use, shaped by the text server.
	var font: Font = BADGE_TYPEFACE
	var width := maxf(BADGE_MIN_WIDTH, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT).x + 18.0) if text != "" else BADGE_MIN_WIDTH
	MapSheet.plate(self, top_centre, width, color, Color(0.17, 0.13, 0.10, 0.92))
	if text != "":
		_draw_text(text, top_centre + Vector2(0.0, BADGE_HEIGHT - 8.0), BADGE_FONT, Color("fff8e6"))

func _badge_text(b: Dictionary) -> String:
	var handle := _text(b.get("tag"))
	if not _name_re.search(handle):
		return ""
	var alliance := _text(b.get("alliance"))
	return ("[%s] %s" % [alliance, handle]) if alliance != "" else handle

## "mine", "ally" (same alliance tag as my base) or "other" (neutral player).
func _relation(b: Dictionary) -> String:
	if b["mine"]:
		return "mine"
	var tag := _text(b.get("alliance"))
	if tag != "" and tag == _my_alliance():
		return "ally"
	return "other"

func _my_alliance() -> String:
	for b: Dictionary in map.snapshot["bases"]:
		if b["mine"]:
			return _text(b.get("alliance"))
	return ""

## A snapshot field as text. A base outside any alliance has `alliance: null`, which String() can't convert.
static func _text(value: Variant) -> String:
	return "" if value == null else str(value)

func _relation_color(relation: String) -> Color:
	match relation:
		"mine":
			return BASE_OWN
		"ally":
			return BASE_ALLY
	return BASE_OTHER

static func _scaled(points: PackedVector2Array, about: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(about + (p - about) * k)
	return out

func _draw_npc(n: Dictionary) -> void:
	var piece := MapArt.npc_piece(String(n["kind"]), int(n["level"]))
	if MapArt.has(piece):
		_draw_piece(piece, Iso.tile_center(int(n["x"]), int(n["y"])))

func _ground_npc(n: Dictionary) -> void:
	var c := Iso.tile_center(int(n["x"]), int(n["y"]))
	var piece := MapArt.npc_piece(String(n["kind"]), int(n["level"]))
	# A fortress has its own light (FortressAura).
	if String(n["kind"]) == "fortified_line" and not CampArt.modern:
		return
	# The ground of a post is as wide as what stands on it, in the colour of its danger to the player.
	var half := MapArt.rect(piece, Vector2.ZERO).size.x * 0.56
	var tone := map.danger_of(n)
	_disc(c, Vector2(half, half * 0.53), Color(DangerModel.COLORS.get(tone, NPC_HOSTILE), 0.22))
	if tone != "":
		_draw_danger(c, half, tone)

## The ring round a target, told apart by its line as well as its colour: whole for one the player should beat, broken for a hard fight,
## with thorns for one that is too strong.
func _draw_danger(c: Vector2, half: float, tone: String) -> void:
	var line := _oval(c, Vector2(half, half * 0.53))
	var strokes := PackedVector2Array()
	for i in line.size():
		if tone == "even" and i % 2 == 1:
			continue
		strokes.append(line[i])
		strokes.append(line[(i + 1) % line.size()])
		if tone == "hard" and i % 2 == 0:
			strokes.append(line[i])
			strokes.append(c + (line[i] - c) * 1.13)
	_line(strokes, DangerModel.COLORS[tone], 5.0)

func _badge_npc(n: Dictionary) -> void:
	var c := Iso.tile_center(int(n["x"]), int(n["y"]))
	var strong := String(n["kind"]) in ["fortified_line", "garrison"]
	# A region's stronghold is known by its walls: no number.
	if LadderModel.is_fort(int(n["level"])):
		return
	_draw_level_badge(c + badge_offset(n), NPC_BADGE_RADIUS + (2.0 if strong else 0.0), str(int(n["level"])), DangerModel.COLORS.get(map.danger_of(n), BADGE_RING_FORTIFIED if strong else NPC_HOSTILE), 20 if strong else 18)

## Where a target's level stands, from the middle of its tile: up at the right shoulder of its picture.
static func badge_offset(n: Dictionary) -> Vector2:
	var box := MapArt.rect(MapArt.npc_piece(String(n["kind"]), int(n["level"])), Vector2.ZERO)
	return Vector2(minf(box.size.x * 0.36, 92.0), -minf(box.size.x * 0.26, 62.0))

## A piece's picture with its footprint's centre at `centre`.
func _draw_piece(name: String, centre: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect(MapArt.texture(name), MapArt.rect(name, centre), false, tint)

## A dark disc with a coloured ring and a level number: the NPC and resource site badge.
func _draw_level_badge(at: Vector2, radius: float, text: String, ring: Color, font_size: int) -> void:
	_ringed(at, radius, ring)
	_draw_text(text, at + Vector2(0, font_size * 0.375), font_size, Color("fff8e6"))

## A dark disc in a ring as thick as a badge's.
func _ringed(at: Vector2, radius: float, ring: Color) -> void:
	MapSheet.disc(self, MapSheet.PLACES, at, radius + BADGE_RIM * 0.5, ring)
	MapSheet.disc(self, MapSheet.PLACES, at, radius - BADGE_RIM * 0.5, BADGE_FILL)

const VILLAGE_BADGE_RADIUS := 15.0
const VILLAGE_BADGE_RING := Color("e0b43c")

## A village (docs/villages-plan.md): its picture, and over everything a round badge with the icon of today's need, unless the player
## already answered it today. Never a target: no level, no hostile colour.
func _draw_village(v: Dictionary) -> void:
	var c := Iso.tile_center(int(v["x"]), int(v["y"]))
	var piece := MapArt.era_piece("village_" + String(v["kind"]), LandLook.under(v))
	if MapArt.has(piece):
		_draw_piece(piece, c)

func _badge_village(v: Dictionary) -> void:
	if map.helped_villages.has(String(v["id"])):
		return
	var at := Iso.tile_center(int(v["x"]), int(v["y"])) + Vector2(0, -Iso.TILE_H * 1.75)
	_ringed(at, VILLAGE_BADGE_RADIUS, VILLAGE_BADGE_RING)
	var icon := "icon_" + String(VillageModel.NEED_ICONS.get(String(v["need"]), ""))
	if MapSheet.has(MapSheet.PLACES, icon):
		var side := VILLAGE_BADGE_RADIUS * 1.35
		MapSheet.draw(self, MapSheet.PLACES, icon, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side))

## A resource site: a field or a quarry inside its own tile, fuller with its level, with a level badge. Free sites are plain; a site another player holds is shaded with a flag; one of the viewer's has a gold glow,
## ring and flag (as a base does). Scenery, so it stays lighter than camps and NPCs.
func _draw_site(site: Dictionary) -> void:
	var c := Iso.tile_center(int(site["x"]), int(site["y"]))
	var state := SitesModel.state_of(site)
	var half_w := Iso.TILE_W * 0.5 * SITE_SIZE
	var half_h := Iso.TILE_H * 0.5 * SITE_SIZE
	var diamond := PackedVector2Array([c + Vector2(0, -half_h), c + Vector2(half_w, 0), c + Vector2(0, half_h), c + Vector2(-half_w, 0)])
	if state == "mine":
		for step in 2:
			draw_colored_polygon(_scaled(diamond, c, 1.25 + 0.2 * step), Color(SITE_FLAG_MINE, 0.18))
	_draw_piece(MapArt.site(String(site["kind"]), int(site["level"]), LandLook.under(site)), c, SITE_TAKEN_TINT if state == "taken" else Color.WHITE)
	if state == "mine":
		draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), SITE_FLAG_MINE, 3.0)
	if state != "free":
		_draw_site_flag(c + Vector2(0, -half_h), SITE_FLAG_MINE if state == "mine" else SITE_FLAG_OTHER)

func _badge_site(site: Dictionary) -> void:
	var c := Iso.tile_center(int(site["x"]), int(site["y"]))
	var state := SitesModel.state_of(site)
	_draw_level_badge(c + Vector2(40.0, -22.0), SITE_BADGE_RADIUS, SitesModel.label(site), SITE_FLAG_MINE if state == "mine" else BADGE_RING, SITE_BADGE_FONT)

## A short pole with a pennant at the site's top corner.
func _draw_site_flag(base: Vector2, color: Color) -> void:
	var top := base + Vector2(0, -16)
	draw_line(base, top, SITE_POLE, 2.0)
	draw_colored_polygon(PackedVector2Array([top, top + Vector2(10, 4), top + Vector2(0, 8)]), color)

func _draw_hq(h: Dictionary) -> void:
	_draw_piece(MapArt.hq_piece(int(h.get("level", 1))), Iso.tile_center(int(h["x"]), int(h["y"])))

func _ground_hq(h: Dictionary) -> void:
	var c := Iso.tile_center(int(h["x"]), int(h["y"]))
	var color := HQ_OWN if h["mine"] else HQ_OTHER
	var wide := MapArt.rect(MapArt.hq_piece(int(h.get("level", 1))), Vector2.ZERO).size.x * 0.58
	for step in 3:
		_disc(c, Vector2(wide, wide * 0.53) * (1.0 - 0.07 * step), Color(color, 0.16))

func _badge_hq(h: Dictionary) -> void:
	# Under it, like every camp's: over it, it lay on the plate of the camp behind.
	var tag := String(h["tag"])
	if _tag_re.search(tag) != null:
		_draw_plate("[%s]" % tag, Iso.tile_center(int(h["x"]), int(h["y"])) + Vector2(0.0, maxf(Iso.TILE_H * 0.72, _under(MapArt.hq_piece(int(h.get("level", 1)))))), HQ_OWN if h["mine"] else HQ_OTHER)

## How far below its middle a piece's picture ends, in world px: where its plate goes.
func _under(piece: String) -> float:
	return MapArt.rect(piece, Vector2.ZERO).end.y + 6.0

## A building of the player's own alliance: the marked ground while it is first built, then the building itself, grey while it is cut off
## from the headquarters.
func _draw_ally(b: Dictionary) -> void:
	var c := Iso.tile_center(int(b["x"]), int(b["y"]))
	var cut := AllianceBuildingsModel.marker_state(b) == AllianceBuildingsModel.MARKER_INACTIVE
	_draw_piece(MapArt.ally_piece(String(b["building"]), int(b.get("level", 0))), c, BUILDING_CUT if cut else Color.WHITE)

## Its level, and a hammer beside it while it is built or raised.
func _badge_ally(b: Dictionary) -> void:
	var c := Iso.tile_center(int(b["x"]), int(b["y"]))
	var level := int(b.get("level", 0))
	var low := c + Vector2(0.0, _under(MapArt.ally_piece(String(b["building"]), level)) - 6.0)
	if AllianceBuildingsModel.marker_state(b) == AllianceBuildingsModel.MARKER_BUILDING:
		var at := low + Vector2(18.0 if level > 0 else 0.0, 0.0)
		_ringed(at, SITE_BADGE_RADIUS + 1.0, BUILDING_PENDING)
		_draw_hammer(at, 1.0, 0.42)
	if level > 0:
		_draw_level_badge(low - Vector2(18.0 if String(b.get("status", "")) == AllianceBuildingsModel.STATUS_BUILDING else 0.0, 0.0), SITE_BADGE_RADIUS, str(level), HQ_OWN, SITE_BADGE_FONT)

## The hammer over a building site at `c`, drawn at `alpha` (the ghost is see-through).
func _draw_hammer(c: Vector2, alpha: float, wide := 0.9) -> void:
	var size := Vector2.ONE * wide * Iso.TILE_H
	MapSheet.draw(self, MapSheet.PLACES, "icon_hammer", Rect2(c - size * 0.5, size), Color(1, 1, 1, alpha))

func _outline(corners: PackedVector2Array, colour: Color, width: float) -> void:
	var closed := corners.duplicate()
	closed.append(corners[0])
	draw_polyline(closed, colour, width)

## The ghost of the building being placed: its tile tinted green when the spot is valid, red when it is refused, with the hammer.
func _draw_ghost() -> void:
	if ghost_tile == AllianceGhostModel.NO_TILE:
		return
	var corners := Iso.footprint(ghost_tile.x, ghost_tile.y, 1, 1)
	var tint := AllianceGhostModel.tint(ghost_ok)
	draw_colored_polygon(corners, tint)
	_outline(corners, Color(tint.r, tint.g, tint.b, 0.95), 3.0)
	_draw_hammer(Iso.tile_center(ghost_tile.x, ghost_tile.y), GHOST_HAMMER_ALPHA)

## Sets the ghost of the building being placed (NO_TILE clears it).
func set_ghost(tile: Vector2i, ok: bool) -> void:
	if tile == ghost_tile and ok == ghost_ok:
		return
	ghost_tile = tile
	ghost_ok = ok
	queue_redraw()

## Sets the viewer's alliance territory (from GET /v1/alliance). An empty list clears it.
func set_zone(tiles: Array[Vector2i]) -> void:
	if tiles == zone_tiles:
		return
	zone_tiles = tiles
	_zone_edge = zone_edge(tiles)
	queue_redraw()

## The line round a territory: the sides of its tiles that no other tile of it shares, as pairs of points.
static func zone_edge(tiles: Array[Vector2i]) -> PackedVector2Array:
	var held := {}
	for t: Vector2i in tiles:
		held[t] = true
	var out := PackedVector2Array()
	for t: Vector2i in tiles:
		for side: Array in [[Vector2i.UP, Vector2i(0, 0), Vector2i(1, 0)], [Vector2i.RIGHT, Vector2i(1, 0), Vector2i(1, 1)], [Vector2i.DOWN, Vector2i(1, 1), Vector2i(0, 1)], [Vector2i.LEFT, Vector2i(0, 1), Vector2i(0, 0)]]:
			if not held.has(t + side[0]):
				for end: Vector2i in [t + side[1], t + side[2]]:
					out.append(Iso.tile_to_world(end.x, end.y))
	return out

## Lights the tiles a pending alliance building may take. Empty clears them.
func set_spot_tiles(tiles: Array[Vector2i]) -> void:
	if tiles == spot_tiles:
		return
	spot_tiles = tiles
	queue_redraw()

## Selects a tile (or clears with (-1, -1)) and redraws.
func set_selected(tile: Vector2i) -> void:
	selected = tile

## Text is rasterised at TEXT_SUPERSAMPLE times the size and drawn scaled down, so it stays crisp when the camera zooms in.
func _draw_text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	# The project font (IBM Plex Sans Arabic): it has the Latin and the Arabic letters a player name may use, shaped by the text server.
	var font: Font = BADGE_TYPEFACE
	# Latin letters and numbers are in the sheet, with the discs and plates they stand on; an Arabic name is shaped by the font.
	if MapSheet.write(self, font, text, at, font_size, color):
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := at - Vector2(width * 0.5, 0)
	draw_set_transform(origin, 0.0, Vector2.ONE / TEXT_SUPERSAMPLE)
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size * TEXT_SUPERSAMPLE, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
