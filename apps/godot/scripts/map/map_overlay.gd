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
const NPC_BADGE_RADIUS := 13.0
const BADGE_RIM := 2.6
const BADGE_FILL := Color("2b2219")
const BADGE_RING := Color("c8964a")
const BADGE_RING_FORTIFIED := Color("d0573a")
const SITE_SIZE := 1.0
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
var ghost_building := ""
var ghost_tile := AllianceGhostModel.NO_TILE
var ghost_ok := true
## The part of the map that is drawn, in world px: what the camera sees and a wide edge round it, so hundreds of places far away cost a
## phone nothing. Empty draws them all (tests, map shots).
var window := Rect2()
const WINDOW_EDGE := 300.0
## Room for what rises above a place or hangs under it.
const PLACE_REACH := 260.0
## The alliance of the player's own camp in the snapshot `_mine_of`.
var _mine := ""
var _mine_of := {}
var _name_re := RegEx.create_from_string(NAME_PATTERN)
var _tag_re := RegEx.create_from_string(TAG_PATTERN)

## What is drawn of each place now: {what it is of: {item, ground (RIDs), sign, rings}}. Each has canvas items of its own, so moving the camera or a
## live snapshot draws only the places that are new or changed, and the engine leaves out those off the screen.
var _drawn := {}
## The canvas items the places' own hang from, in drawing order: the light under them, the rings on the ground, and what stands, sorted by
## how far down the map it is. Then the ghost.
var _lights := RID()
var _rings := RID()
var _stands := RID()
var _ghost := RID()
var _rings_changed := false
var _sorts: Dictionary = {}

func _init() -> void:
	_lights = _new_item(get_canvas_item(), 0)
	_rings = _new_item(get_canvas_item(), 1)
	_stands = _new_item(get_canvas_item(), 2)
	_ghost = _new_item(get_canvas_item(), 3)
	RenderingServer.canvas_item_set_sort_children_by_y(_stands, true)
	_sorts = {
		"village": [_draw_village, _badge_village, _ground_village], "site": [_draw_site, _badge_site, _ground_site], "base": [_draw_base, _badge_base, _ground_base],
		"neighbour": [_draw_neighbour, _badge_neighbour, _ground_neighbour], "npc": [_draw_npc, _badge_npc, _ground_npc], "freed": [_draw_freed, _badge_none, _ground_freed],
		"hq": [_draw_hq, _badge_hq, _ground_hq], "ally": [_draw_ally, _badge_ally, _ground_ally], "sight": [_draw_sight, _badge_none, _ground_sight],
	}

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for e: Dictionary in _drawn.values():
			_free_items(e)
		for item: RID in [_lights, _rings, _stands, _ghost]:
			RenderingServer.free_rid(item)

static func _new_item(parent: RID, index := -1) -> RID:
	var item := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, parent)
	RenderingServer.canvas_item_set_default_texture_filter(item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	if index >= 0:
		RenderingServer.canvas_item_set_draw_index(item, index)
	return item

func _free_items(e: Dictionary) -> void:
	for part: String in ["item", "ground"]:
		if (e[part] as RID).is_valid():
			RenderingServer.free_rid(e[part])

func setup(m: WorldMap) -> void:
	map = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

## The camera shows `view` now: looked at again only when it nears the edge of what was drawn, or shows far less than that.
func set_window(view: Rect2) -> void:
	if window.has_area() and window.encloses(view.grow(WINDOW_EDGE * 0.3)) and window.size.x < view.size.x * 2.0 + WINDOW_EDGE * 4.0:
		return
	window = view.grow(WINDOW_EDGE + view.size.x * 0.15)
	queue_redraw()

func _draw() -> void:
	if map == null or map.size == 0:
		return
	draw_count += 1
	if mode == Mode.SEAMS:
		# The ground draws the borders and the liberated wash now (map_ground.gdshader).
		return
	if mode == Mode.OBJECTS:
		for t: Vector2i in zone_tiles:
			draw_colored_polygon(Iso.footprint(t.x, t.y, 1, 1), ZONE_FILL)
		if _zone_edge.size() > 1:
			draw_multiline(_zone_edge, ZONE_EDGE, 2.5)
		for t: Vector2i in spot_tiles:
			var lit := Iso.footprint(t.x, t.y, 1, 1)
			draw_colored_polygon(lit, SPOT_FILL)
			# A rim per tile: the lit set is the ground's own colour under a tint, so its edge is what the eye finds.
			draw_polyline(PackedVector2Array([lit[0], lit[1], lit[2], lit[3], lit[0]]), SPOT_EDGE, 1.5)
		RenderingServer.canvas_item_clear(_ghost)
		_draw_ghost(_ghost)
	_update_places()

## The places the window has, the farthest first.
func places_in_window() -> Array:
	var seen := window.grow(PLACE_REACH)
	return map.places().filter(func(p: Dictionary) -> bool: return not window.has_area() or seen.has_point(p["centre"]))

## Draws the places that came into the window or changed, and lets go of those that left it.
func _update_places() -> void:
	var now := {}
	for p: Dictionary in places_in_window():
		var name := "%s %s" % [p["kind"], p["tile"]]
		now[name] = true
		var sign := _sign_of(p)
		var e: Dictionary = _drawn.get(name, {})
		if not e.is_empty() and e["sign"] == sign and e["at"] == p["centre"]:
			continue
		if not e.is_empty():
			_let_go(name)
		_drawn[name] = _drawing_of(p, sign)
	for name: String in _drawn.keys():
		if not now.has(name):
			_let_go(name)
	if _rings_changed:
		_rings_changed = false
		_draw_rings()

func _let_go(name: String) -> void:
	_rings_changed = _rings_changed or not (_drawn[name]["rings"] as Array).is_empty()
	_free_items(_drawn[name])
	_drawn.erase(name)

## Everything a place's drawing depends on, as one number.
func _sign_of(p: Dictionary) -> int:
	var it: Dictionary = p["it"]
	var more: Variant = null
	match p["kind"]:
		"base":
			more = [_relation(it), map.look_of(it)]
		"npc":
			more = map.danger_of(it)
		"village":
			more = map.helped_villages.has(String(it["id"]))
	return hash([it, more, CampArt.modern])

func _drawing_of(p: Dictionary, sign: int) -> Dictionary:
	var how: Array = _sorts[p["kind"]]
	var place := Transform2D(0.0, p["centre"])
	var e := {"sign": sign, "at": p["centre"], "item": _new_item(_stands), "ground": RID(), "rings": []}
	RenderingServer.canvas_item_set_transform(e["item"], place)
	if mode == Mode.BADGES:
		(how[1] as Callable).call(e["item"], p["it"])
		return e
	(how[0] as Callable).call(e["item"], p["it"])
	if (how[2] as Callable).is_valid():
		e["ground"] = _new_item(_lights)
		RenderingServer.canvas_item_set_transform(e["ground"], place)
		_lines = []
		(how[2] as Callable).call(e["ground"], p["it"])
		for l: Array in _lines:
			e["rings"].append([l[0], l[1], l[2], place * (l[3] as PackedVector2Array)])
		_rings_changed = _rings_changed or not _lines.is_empty()
	return e

## The rings on the ground of the place being drawn: [colour, width, smooth, points in pairs from its middle].
var _lines: Array = []

func _line(points: PackedVector2Array, color: Color, width: float, smooth := false) -> void:
	_lines.append([color, width, smooth, points])

## All rings of a colour in one stroke, however many there are.
func _draw_rings() -> void:
	RenderingServer.canvas_item_clear(_rings)
	var strokes := {}
	for e: Dictionary in _drawn.values():
		for l: Array in e["rings"]:
			var key := [l[0], l[1]]
			if not strokes.has(key):
				strokes[key] = [l[2], PackedVector2Array()]
			var so_far: PackedVector2Array = strokes[key][1]
			so_far.append_array(l[3])
			strokes[key][1] = so_far
	for key: Array in strokes:
		RenderingServer.canvas_item_add_multiline(_rings, strokes[key][1], PackedColorArray([key[0]]), key[1], strokes[key][0])

# The drawings below are about the place's own middle (its canvas item stands there).

func _disc(on: RID, half: Vector2, color: Color) -> void:
	MapSheet.disc(on, MapSheet.PLACES, Vector2.ZERO, half.x, color, half.y / half.x)

func _draw_sight(on: RID, s: Dictionary) -> void:
	var piece := "sight_" + String(s["id"])
	if MapArt.has(piece):
		_draw_piece(on, piece)

func _badge_none(_on: RID, _place: Dictionary) -> void:
	pass

## An owner-coloured glow on the ground round a camp, so whose it is shows from afar.
func _ground_base(on: RID, b: Dictionary) -> void:
	_squares(on, MapGround.span_of("base", b), _relation_color(_relation(b)), 0.3)

func _draw_base(on: RID, b: Dictionary) -> void:
	var abroad := LandLook.of_camp(b) != LandLook.under(b)
	if abroad:
		_draw_settled(on, b, false)
	_draw_piece(on, "expedition" if b.has("tents") and MapArt.has("expedition") else MapArt.camp_piece(map.look_of(b), LandLook.of_camp(b)))
	if abroad:
		_draw_settled(on, b, true)

## The near corner of a camp's ground, from its middle, where its plate hangs.
const CAMP_FOOT := Vector2(0.0, 52.0)
const TENTS_FOOT := Vector2(0.0, 30.0)

## What a camp far from home takes from the land it stands on: that land's trees behind it, and bushes and stones along its front.
const SETTLED := [["palm", Vector2(-92.0, -26.0), 1.25], ["olive", Vector2(96.0, -18.0), 1.2], ["oleander", Vector2(-74.0, 34.0), 1.1], ["rocks", Vector2(84.0, 30.0), 0.8], ["bush", Vector2(-30.0, 58.0), 1.0]]

func _draw_settled(on: RID, b: Dictionary, front: bool) -> void:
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
		RenderingServer.canvas_item_add_texture_rect_region(on, Rect2(at - Vector2(f["ax"], f["ay"]) * k, Vector2(f["w"], f["h"]) * k), (art.atlas["texture"] as Texture2D).get_rid(), Rect2(f["x"], f["y"], f["w"], f["h"]))

## A camp the game runs: a player's camp in its alliance's colour, with a second line round its squares so it is not taken for a player's.
func _ground_neighbour(on: RID, c: Dictionary) -> void:
	var tint := NeighbourModel.color(int(c["ally"]))
	var span := MapGround.span_of("neighbour", c)
	_squares(on, span, tint, 0.22)
	_line(_pairs(_scaled(MapGround.rim(span, 1), Vector2.ZERO, 1.09)), Color(tint, 0.6), 1.8, true)

func _draw_neighbour(on: RID, c: Dictionary) -> void:
	_draw_piece(on, MapArt.camp_piece(int(c["look"]), LandLook.under(c)))

func _badge_neighbour(on: RID, c: Dictionary) -> void:
	_draw_plate(on, "[%s] %s" % [NeighbourModel.tag(int(c["ally"])), NeighbourModel.camp_name(c)], CAMP_FOOT, NeighbourModel.color(int(c["ally"])))

## A region's fortress after it was taken: open, roofed and planted, in the colours of who holds it (their flag is MapLife's).
func _draw_freed(on: RID, _f: Dictionary) -> void:
	_draw_piece(on, "fortress_free")

func _ground_freed(on: RID, f: Dictionary) -> void:
	var l: Dictionary = f["liberation"]
	var tint := NeighbourModel.color(int(l["ally"])) if l.get("ally") != null else BASE_ALLY
	_squares(on, MapGround.span_of("freed", f), tint, 0.14)

func _badge_base(on: RID, b: Dictionary) -> void:
	_draw_badge(on, b, TENTS_FOOT if b.has("tents") else CAMP_FOOT, _relation_color(_relation(b)))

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
func _draw_badge(on: RID, b: Dictionary, top_centre: Vector2, color: Color) -> void:
	_draw_plate(on, _badge_text(b), top_centre, color)

func _draw_plate(on: RID, text: String, top_centre: Vector2, color: Color) -> void:
	# The project font (IBM Plex Sans Arabic): it has the Latin and the Arabic letters a player name may use, shaped by the text server.
	var font: Font = BADGE_TYPEFACE
	var width := maxf(BADGE_MIN_WIDTH, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT).x + 18.0) if text != "" else BADGE_MIN_WIDTH
	MapSheet.plate(on, top_centre, width, color, Color(0.17, 0.13, 0.10, 0.92))
	if text != "":
		_draw_text(on, text, top_centre + Vector2(0.0, BADGE_HEIGHT - 8.0), BADGE_FONT, Color("fff8e6"))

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
	if not is_same(_mine_of, map.snapshot):
		_mine_of = map.snapshot
		_mine = _find_mine()
	return _mine

func _find_mine() -> String:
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

func _draw_npc(on: RID, n: Dictionary) -> void:
	var piece := MapArt.npc_piece(String(n["kind"]), int(n["level"]))
	if MapArt.has(piece):
		_draw_piece(on, piece)

func _ground_npc(on: RID, n: Dictionary) -> void:
	# A fortress has its own light (FortressAura).
	var span := MapGround.span_of("npc", n)
	if String(n["kind"]) == "fortified_line" and not CampArt.modern:
		_line(_pairs(MapGround.rim(span, 1)), Color(NPC_HOSTILE, 0.5), 2.5)
		return
	# The ground of a post is the squares it stands on, in the colour of its danger to the player.
	var tone := map.danger_of(n)
	_fill(on, MapGround.rim(span, 1), Color(DangerModel.COLORS.get(tone, NPC_HOSTILE), 0.2))
	_grid(span, DangerModel.COLORS.get(tone, NPC_HOSTILE))
	if tone != "":
		_draw_danger(span, tone)

## The line round a target's squares, told apart by its line as well as its colour: whole for one the player should beat, broken for a hard fight,
## with thorns for one that is too strong.
func _draw_danger(span: int, tone: String) -> void:
	var line := MapGround.rim(span, 4 + 2 * span)
	var strokes := PackedVector2Array()
	for i in line.size():
		if tone == "even" and i % 2 == 1:
			continue
		strokes.append(line[i])
		strokes.append(line[(i + 1) % line.size()])
		# Between the corners: one at a corner would stick out past the picture, alone.
		if tone == "hard" and i % 2 == 1:
			strokes.append(line[i])
			strokes.append(line[i] + line[i].normalized() * 11.0)
	_line(strokes, DangerModel.COLORS[tone], 4.0)

func _badge_npc(on: RID, n: Dictionary) -> void:
	var strong := String(n["kind"]) in ["fortified_line", "garrison"]
	# A region's stronghold is known by its walls: no number.
	if LadderModel.is_fort(int(n["level"])):
		return
	_draw_level_badge(on, badge_offset(n), NPC_BADGE_RADIUS + (2.0 if strong else 0.0), str(int(n["level"])), DangerModel.COLORS.get(map.danger_of(n), BADGE_RING_FORTIFIED if strong else NPC_HOSTILE), 20 if strong else 18)

## Where a target's level stands, from the middle of its tile: up at the right shoulder of its picture.
static func badge_offset(n: Dictionary) -> Vector2:
	var box := MapArt.rect(MapArt.npc_piece(String(n["kind"]), int(n["level"])), Vector2.ZERO)
	return Vector2(minf(box.size.x * 0.36, 92.0), -minf(box.size.x * 0.26, 62.0))

## A piece's picture with its footprint's centre in the middle.
func _draw_piece(on: RID, name: String, tint := Color.WHITE, size := 1.0) -> void:
	var box := MapArt.rect(name, Vector2.ZERO)
	box = Rect2(box.position * size, box.size * size)
	if MapSheet.has(MapSheet.PLACES, name):
		MapSheet.draw(on, MapSheet.PLACES, name, box, tint)
	else:
		RenderingServer.canvas_item_add_texture_rect(on, box, MapArt.texture(name).get_rid(), false, tint)

## A dark disc with a coloured ring and a level number: the NPC and resource site badge.
func _draw_level_badge(on: RID, at: Vector2, radius: float, text: String, ring: Color, font_size: int) -> void:
	_ringed(on, at, radius, ring)
	_draw_text(on, text, at + Vector2(0, font_size * 0.375), font_size, Color("fff8e6"))

## A dark disc in a ring as thick as a badge's.
func _ringed(on: RID, at: Vector2, radius: float, ring: Color) -> void:
	MapSheet.disc(on, MapSheet.PLACES, at, radius + BADGE_RIM * 0.5, ring)
	MapSheet.disc(on, MapSheet.PLACES, at, radius - BADGE_RIM * 0.5, BADGE_FILL)

## The marked ground is a building's, two squares wide; a lantern's is half that.
const LANTERN_SITE := 0.72
const VILLAGE_BADGE_RADIUS := 15.0
const VILLAGE_BADGE_RING := Color("e0b43c")

## A village (docs/villages-plan.md): its picture, and over everything a round badge with the icon of today's need, unless the player
## already answered it today. Never a target: no level, no hostile colour.
func _draw_village(on: RID, v: Dictionary) -> void:
	var piece := MapArt.era_piece("village_" + String(v["kind"]), LandLook.under(v))
	if MapArt.has(piece):
		_draw_piece(on, piece)

func _badge_village(on: RID, v: Dictionary) -> void:
	if map.helped_villages.has(String(v["id"])):
		return
	var at := Vector2(0, -Iso.TILE_H * 2.1)
	_ringed(on, at, VILLAGE_BADGE_RADIUS, VILLAGE_BADGE_RING)
	var icon := "icon_" + String(VillageModel.NEED_ICONS.get(String(v["need"]), ""))
	if MapSheet.has(MapSheet.PLACES, icon):
		var side := VILLAGE_BADGE_RADIUS * 1.35
		MapSheet.draw(on, MapSheet.PLACES, icon, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side))

## A resource site: a field or a quarry inside its own tile, fuller with its level, with a level badge. Free sites are plain; a site another player holds is shaded with a flag; one of the viewer's has a gold glow,
## ring and flag (as a base does). Scenery, so it stays lighter than camps and NPCs.
func _draw_site(on: RID, site: Dictionary) -> void:
	var state := SitesModel.state_of(site)
	var half_w := Iso.TILE_W * 0.5 * SITE_SIZE
	var half_h := Iso.TILE_H * 0.5 * SITE_SIZE
	var diamond := PackedVector2Array([Vector2(0, -half_h), Vector2(half_w, 0), Vector2(0, half_h), Vector2(-half_w, 0)])
	if state == "mine":
		for step in 2:
			_fill(on, _scaled(diamond, Vector2.ZERO, 1.25 + 0.2 * step), Color(SITE_FLAG_MINE, 0.18))
	_draw_piece(on, MapArt.site(String(site["kind"]), int(site["level"]), LandLook.under(site)), SITE_TAKEN_TINT if state == "taken" else Color.WHITE)
	if state == "mine":
		_stroke(on, PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), SITE_FLAG_MINE, 3.0)
	if state != "free":
		_draw_site_flag(on, Vector2(0, -half_h), SITE_FLAG_MINE if state == "mine" else SITE_FLAG_OTHER)

func _badge_site(on: RID, site: Dictionary) -> void:
	var state := SitesModel.state_of(site)
	_draw_level_badge(on, Vector2(40.0, -22.0), SITE_BADGE_RADIUS, SitesModel.label(site), SITE_FLAG_MINE if state == "mine" else BADGE_RING, SITE_BADGE_FONT)

static func _fill(on: RID, points: PackedVector2Array, color: Color) -> void:
	RenderingServer.canvas_item_add_polygon(on, points, PackedColorArray([color]))

static func _stroke(on: RID, points: PackedVector2Array, color: Color, width: float) -> void:
	RenderingServer.canvas_item_add_polyline(on, points, PackedColorArray([color]), width)

## A short pole with a pennant at the site's top corner.
func _draw_site_flag(on: RID, base: Vector2, color: Color) -> void:
	var top := base + Vector2(0, -16)
	_stroke(on, PackedVector2Array([base, top]), SITE_POLE, 2.0)
	_fill(on, PackedVector2Array([top, top + Vector2(10, 4), top + Vector2(0, 8)]), color)

func _draw_hq(on: RID, h: Dictionary) -> void:
	_draw_piece(on, MapArt.hq_piece(int(h.get("level", 1))))

func _ground_hq(on: RID, h: Dictionary) -> void:
	var color := HQ_OWN if h["mine"] else HQ_OTHER
	_squares(on, MapGround.span_of("hq", h), color, 0.24)

## The squares a place stands on, about their middle, filled and ruled in `color`: nothing else can be put there.
func _squares(on: RID, span: int, color: Color, fill := 0.13) -> void:
	_fill(on, MapGround.rim(span, 1), Color(color, fill))
	_line(_pairs(MapGround.rim(span, 1)), Color(color, 0.75), 2.5)
	_grid(span, color)

## The lines between them.
func _grid(span: int, color: Color) -> void:
	if span > 1:
		_line(MapGround.lines(span), Color(color, 0.34), 1.5)

## Nobody's ground: a village, a free field or quarry, a sight. A quiet line, so it is seen that it takes room without calling for attention.
const QUIET := Color("fbeec4")

func _quiet(span: int) -> void:
	if span > 0:
		_line(_pairs(MapGround.rim(span, 1)), Color(QUIET, 0.34), 1.6)

func _ground_village(_on: RID, v: Dictionary) -> void:
	_quiet(MapGround.span_of("village", v))

func _ground_site(_on: RID, s: Dictionary) -> void:
	_quiet(MapGround.span_of("site", s))

func _ground_sight(_on: RID, s: Dictionary) -> void:
	_quiet(MapGround.span_of("sight", s))

func _ground_ally(on: RID, b: Dictionary) -> void:
	_squares(on, AllianceBuildingsModel.span_of(String(b["building"])), HQ_OWN if b.get("mine", true) else HQ_OTHER)

func _badge_hq(on: RID, h: Dictionary) -> void:
	# Under it, like every camp's: over it, it lay on the plate of the camp behind.
	var tag := String(h["tag"])
	if _tag_re.search(tag) != null:
		_draw_plate(on, "[%s]" % tag, Vector2(0.0, maxf(Iso.TILE_H * 0.72, _under(MapArt.hq_piece(int(h.get("level", 1)))))), HQ_OWN if h["mine"] else HQ_OTHER)

## How far below its middle a piece's picture ends, in world px: where its plate goes.
func _under(piece: String) -> float:
	return MapArt.rect(piece, Vector2.ZERO).end.y + 6.0

## A building of an alliance: the marked ground while it is first built, then the building itself, grey while it is cut off from the
## headquarters.
func _draw_ally(on: RID, b: Dictionary) -> void:
	var cut := AllianceBuildingsModel.marker_state(b) == AllianceBuildingsModel.MARKER_INACTIVE
	var level := int(b.get("level", 0))
	_draw_piece(on, MapArt.ally_piece(String(b["building"]), level), BUILDING_CUT if cut else Color.WHITE, LANTERN_SITE if level == 0 and AllianceBuildingsModel.is_lantern(String(b["building"])) else 1.0)

## Its level, and a hammer beside it while it is built or raised. Another alliance's wears that alliance's tag.
func _badge_ally(on: RID, b: Dictionary) -> void:
	var level := int(b.get("level", 0))
	if b.has("tag"):
		if _tag_re.search(String(b["tag"])) != null:
			_draw_plate(on, "[%s]" % b["tag"], Vector2(0.0, _under(MapArt.ally_piece(String(b["building"]), level))), HQ_OTHER)
		return
	var low := Vector2(0.0, _under(MapArt.ally_piece(String(b["building"]), level)) - 6.0)
	if AllianceBuildingsModel.marker_state(b) == AllianceBuildingsModel.MARKER_BUILDING:
		var at := low + Vector2(18.0 if level > 0 else 0.0, 0.0)
		_ringed(on, at, SITE_BADGE_RADIUS + 1.0, BUILDING_PENDING)
		_draw_hammer(on, at, 1.0, 0.42)
	if level > 0:
		_draw_level_badge(on, low - Vector2(18.0 if String(b.get("status", "")) == AllianceBuildingsModel.STATUS_BUILDING else 0.0, 0.0), SITE_BADGE_RADIUS, str(level), HQ_OWN, SITE_BADGE_FONT)

## The hammer over a building site at `c`, drawn at `alpha` (the ghost is see-through).
func _draw_hammer(on: RID, c: Vector2, alpha: float, wide := 0.9) -> void:
	var size := Vector2.ONE * wide * Iso.TILE_H
	MapSheet.draw(on, MapSheet.PLACES, "icon_hammer", Rect2(c - size * 0.5, size), Color(1, 1, 1, alpha))

func _outline(on: RID, corners: PackedVector2Array, colour: Color, width: float) -> void:
	var closed := corners.duplicate()
	closed.append(corners[0])
	_stroke(on, closed, colour, width)

## The ghost of the building being placed: the squares it will stand on, green when it can and red when it cannot, and the building itself,
## see-through.
func _draw_ghost(on: RID) -> void:
	if ghost_tile == AllianceGhostModel.NO_TILE:
		return
	var ground := AllianceBuildingsModel.ground_of(ghost_building, ghost_tile)
	var corners := Iso.footprint(ground.position.x, ground.position.y, ground.size.x, ground.size.y)
	var tint := AllianceGhostModel.tint(ghost_ok)
	_fill(on, corners, tint)
	_outline(on, corners, Color(tint.r, tint.g, tint.b, 0.95), 3.0)
	for i in range(1, ground.size.x):
		var t := float(i) / ground.size.x
		_stroke(on, PackedVector2Array([corners[0].lerp(corners[1], t), corners[3].lerp(corners[2], t)]), Color(tint.r, tint.g, tint.b, 0.6), 1.5)
		_stroke(on, PackedVector2Array([corners[0].lerp(corners[3], t), corners[1].lerp(corners[2], t)]), Color(tint.r, tint.g, tint.b, 0.6), 1.5)
	var middle := AllianceBuildingsModel.middle_of(ground)
	var piece := MapArt.ally_piece(ghost_building, 1)
	if MapSheet.has(MapSheet.PLACES, piece) and piece != "ally_site":
		MapSheet.draw(on, MapSheet.PLACES, piece, MapArt.rect(piece, middle), Color(1.0, 1.0, 1.0, 0.72) if ghost_ok else Color(1.0, 0.6, 0.55, 0.6))
	else:
		_draw_hammer(on, middle, GHOST_HAMMER_ALPHA)

## Sets the ghost of the building being placed (NO_TILE clears it).
func set_ghost(tile: Vector2i, ok: bool, building := "") -> void:
	if tile == ghost_tile and ok == ghost_ok and building == ghost_building:
		return
	ghost_building = building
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
func _draw_text(on: RID, text: String, at: Vector2, font_size: int, color: Color) -> void:
	# The project font (IBM Plex Sans Arabic): it has the Latin and the Arabic letters a player name may use, shaped by the text server.
	var font: Font = BADGE_TYPEFACE
	# Latin letters and numbers are in the sheet, with the discs and plates they stand on; an Arabic name is shaped by the font.
	if MapSheet.write(on, font, text, at, font_size, color):
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := at - Vector2(width * 0.5, 0)
	RenderingServer.canvas_item_add_set_transform(on, Transform2D(0.0, Vector2.ONE / TEXT_SUPERSAMPLE, 0.0, origin))
	font.draw_string(on, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size * TEXT_SUPERSAMPLE, color)
	RenderingServer.canvas_item_add_set_transform(on, Transform2D.IDENTITY)
