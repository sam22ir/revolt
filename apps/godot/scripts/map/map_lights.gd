class_name MapLights
extends Node2D
## The lamps of the map after dark: a warm pool of light over every camp, village, hall and post the camera sees. Nothing by day.

const WARM := Color(1.0, 0.66, 0.30)
## The army's lights are colder than the people's fires.
const COLD := Color(0.86, 0.93, 1.0)
## The lamp of the lighthouse above the middle of its foot, in map px.
const LIGHTHOUSE := Vector2(12.0, -112.0)
## The light of a lantern post and of the tower it grows into, above the middle of their foot, in map px.
const LANTERN_POST := Vector2(15.0, -52.0)
const LANTERN_TOWER := Vector2(0.0, -92.0)
## Below this much night nothing is lit.
const FROM := 0.15

var map: WorldMap
var _beat := MapBeat.new(0.5)
var _night := 0.0
var _view := Rect2()
var _now := 0.0
## How many lamps the last drawing had (tests).
var drawn := 0

func setup(m: WorldMap) -> void:
	map = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add

## `night` is 0 by day, 1 at night (CampDay.light).
func tick(now_ms: float, view: Rect2, night: float) -> void:
	var was := _night
	_now = now_ms
	_view = view.grow(160.0)
	_night = night
	if (night >= FROM and _beat.due(now_ms, view, 1.0)) or (night < FROM and was >= FROM):
		queue_redraw()

func _draw() -> void:
	drawn = 0
	if map == null or map.snapshot.is_empty() or _night < FROM:
		return
	var snap := map.snapshot
	for b: Dictionary in snap["bases"]:
		_lamp(Iso.tile_to_world(float(b["x"]) + 1.0, float(b["y"]) + 1.0) + Vector2(0.0, 6.0), 250.0 if b.has("tents") else 330.0, 0.42 if b.has("tents") else 0.95)
	for c: Dictionary in NeighbourModel.camps(snap):
		_lamp(Iso.tile_to_world(float(c["x"]) + 1.0, float(c["y"]) + 1.0) + Vector2(0.0, 6.0), 310.0, 0.85)
	for l: Dictionary in MapPlaces.freed(snap):
		_lamp(Iso.tile_center(int(l["at"]["x"]), int(l["at"]["y"])), 620.0, 0.8)
	for v: Dictionary in map.villages():
		_lamp(Iso.tile_center(int(v["x"]), int(v["y"])), 250.0, 0.85)
	for h: Dictionary in snap["hqs"]:
		_lamp(Iso.tile_center(int(h["x"]), int(h["y"])), 260.0, 0.85)
	# A lantern lights the whole of the ground it makes the alliance's; the other buildings have a fire.
	for a: Dictionary in snap.get("ally", []):
		var state := AllianceBuildingsModel.marker_state(a)
		var level := int(a.get("level", 0))
		if level < 1 or state == AllianceBuildingsModel.MARKER_INACTIVE:
			continue
		var c := Iso.tile_center(int(a["x"]), int(a["y"]))
		if AllianceBuildingsModel.is_lantern(String(a["building"])):
			_lamp(c + Vector2(0.0, -30.0), 420.0 + 110.0 * level, 0.8)
			_lamp(c + (LANTERN_POST if level == 1 else LANTERN_TOWER), 84.0, 1.0)
		else:
			_lamp(c, 230.0, 0.8)
	for s: Dictionary in map.sights():
		var at := Iso.tile_to_world(s["x"], s["y"])
		match String(s["id"]):
			"lighthouse":
				_beam(at + LIGHTHOUSE, 620.0, _now / 9000.0, 0.13, Color(1.0, 0.93, 0.72), 0.85)
				_beam(at + LIGHTHOUSE, 620.0, _now / 9000.0 + 0.5, 0.13, Color(1.0, 0.93, 0.72), 0.85)
				_lamp(at + LIGHTHOUSE, 120.0, 1.0)
			"ksar", "gorge", "port", "oasis":
				_lamp(at + Vector2(0.0, -26.0), 330.0, 0.8)
	for n: Dictionary in snap["npcs"]:
		var at := Iso.tile_center(int(n["x"]), int(n["y"]))
		var kind := String(n["kind"])
		var tier := MapArt.tier(int(n["level"]))
		if kind == "fortified_line" and not CampArt.modern:
			# Four lights sweep the land from its corner towers, over the red of its own fires.
			_lamp(at + Vector2(0.0, -20.0), 560.0, 0.5)
			for i in 4:
				var from := at + Vector2([-176.0, 176.0, 0.0, 88.0][i], [-62.0, -62.0, 22.0, -96.0][i])
				_beam(from, 430.0, [0.42, 0.08, 0.25, 0.93][i] + 0.10 * sin(_now / 4600.0 + i * 1.9), 0.062, Color(1.0, 0.80, 0.70), 0.7)
			continue
		_lamp(at, 120.0 + 50.0 * tier + (60.0 if kind == "garrison" else 0.0), 0.55)
		# The forts and the larger posts watch the land with their lights.
		if kind in ["garrison", "fortified_line"] or (kind == "outpost" and tier > 1):
			var seed := fposmod(int(n["x"]) * 0.37 + int(n["y"]) * 0.61, 1.0)
			var top := at - Vector2(0.0, minf(MapArt.rect(MapArt.npc_piece(kind, int(n["level"])), Vector2.ZERO).size.y * 0.55, 105.0))
			for i in (2 if tier == 3 and kind == "garrison" else 1):
				# It swings to and fro over the approaches, down the screen.
				var swing := 0.25 + 0.17 * sin(_now / 5200.0 + (seed + i * 0.45) * TAU) + (i * 0.12 - 0.06 if tier == 3 else 0.0)
				_beam(top, 250.0 + 50.0 * tier, swing, 0.075, COLD, 0.62)

func _lamp(at: Vector2, wide: float, strength: float) -> void:
	if not _view.has_point(at):
		return
	drawn += 1
	var flicker := 1.0 + 0.06 * sin(_now / 170.0 + at.x) * sin(_now / 410.0 + at.y)
	var size := Vector2(wide, wide * 0.62) * flicker
	MapSheet.draw(get_canvas_item(), MapSheet.LIFE, "lamp", Rect2(at - size * 0.5 - Vector2(0.0, 8.0), size), Color(WARM, strength * _night))

## A beam from `at`, `far` px long on the ground, pointing `turn` turns round (0 to the right, a quarter down the screen), `wide` turns across.
func _beam(at: Vector2, far: float, turn: float, wide: float, color: Color, strength: float) -> void:
	if not _view.grow(far).has_point(at):
		return
	drawn += 1
	# The light is strongest along its middle and soft at the edges.
	var edges: Array[Vector2] = []
	for a: float in [turn - wide * 0.5, turn + wide * 0.5]:
		edges.append(Vector2(cos(a * TAU), sin(a * TAU) * 0.62 + 0.10) * far)
	MapSheet.beam(get_canvas_item(), at, (edges[0] + edges[1]) * 0.5, (edges[1] - edges[0]) * 0.5, Color(color, strength * _night))
