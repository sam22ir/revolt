class_name VillagePicture
extends Control
## The alliance's village as it stands on the map, all of it in one picture: the headquarters in the middle, a place round it for every
## building of the era, marked ground where one is being built, a bare spot where one may still come. A tap picks a place.

signal picked(building: String)

## The picture's own size, in the map's world px; it is scaled to the page's width.
const ROOM := Vector2(560.0, 340.0)
const HALL := Vector2(280.0, 172.0)
const SPOTS: Array[Vector2] = [Vector2(88.0, 108.0), Vector2(474.0, 106.0), Vector2(70.0, 246.0), Vector2(206.0, 302.0), Vector2(490.0, 246.0), Vector2(354.0, 302.0)]
const EMPTY := Color(0.32, 0.27, 0.16, 0.22)
const NAME_PX := 17
const LIGHT := Color("fff2b8")
## Grass with trodden earth under the hall and the places (tools/village_ground.py, which has the same ROOM, HALL and SPOTS).
const GROUND := "res://art/world/village_ground.webp"
## The buildings beside the hall, a little smaller than on the map.
const NEAR := 0.94

## [{id, level, state ("empty", "building", "done", "inactive"), at}] in the order of SPOTS, and the alliance's level.
var places: Array = []
var level := 1
var chosen := ""
var _ground := load(GROUND) as Texture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(func() -> void: custom_minimum_size.y = roundf(size.x * ROOM.y / ROOM.x))

## Takes the alliance view and the era's buildings; `pick` is the one that is open below.
func show_village(alliance: Dictionary, era: String, pick: String) -> void:
	level = int(alliance.get("level", 1))
	chosen = pick
	places = []
	var built := {}
	for b: Variant in alliance.get("buildings", []):
		if b is Dictionary:
			built[String(b["building"])] = b
	for id: String in AllianceBuildingsModel.village_ids(era).slice(0, SPOTS.size()):
		var b: Variant = built.get(id)
		places.append({"id": id, "at": SPOTS[places.size()], "level": int(b.get("level", 0)) if b is Dictionary else 0, "state": AllianceBuildingsModel.marker_state(b) if b is Dictionary else "empty"})
	queue_redraw()

func _scale() -> float:
	return size.x / ROOM.x

func _draw() -> void:
	var k := _scale()
	var frame := HudTheme.flat(PlacePicture.GRASS, 10.0, HudTheme.BUTTON_INK, 1.4)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	draw_texture_rect(_ground, Rect2(Vector2.ZERO, ROOM), false)
	var things: Array = places.map(func(p: Dictionary) -> Array: return [p["at"], p])
	things.append([HALL, {}])
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for t: Array in things:
		if (t[1] as Dictionary).is_empty():
			_piece(MapArt.hq_piece(level), HALL)
		else:
			_place(t[1])
	for p: Dictionary in places:
		_name(p)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Its frame over the edge of the grass.
	var rim := HudTheme.flat(Color(0, 0, 0, 0), 4.0, HudTheme.BUTTON_INK, 2.4)
	rim.draw_center = false
	draw_style_box(rim, Rect2(Vector2.ZERO, size))

func _place(p: Dictionary) -> void:
	var at: Vector2 = p["at"]
	var here := String(p["id"]) == chosen
	if here:
		draw_colored_polygon(_oval(at, 74.0), Color(LIGHT, 0.22))
		draw_polyline(_oval(at, 74.0), LIGHT, 2.5, true)
	if String(p["state"]) == "empty":
		draw_colored_polygon(_oval(at, 50.0), EMPTY)
		draw_polyline(_oval(at, 50.0), Color(1.0, 0.95, 0.8, 0.6), 1.6, true)
		draw_line(at - Vector2(13, 0), at + Vector2(13, 0), Color(1.0, 0.95, 0.8, 0.8), 4.0, true)
		draw_line(at - Vector2(0, 13), at + Vector2(0, 13), Color(1.0, 0.95, 0.8, 0.8), 4.0, true)
		return
	_piece(MapArt.ally_piece(String(p["id"]), int(p["level"])), at, NEAR, Color(0.7, 0.7, 0.72) if p["state"] == "inactive" else Color.WHITE)
	if p["state"] == "building":
		var hammer := HudIcon.load_texture("hammer")
		if hammer != null:
			draw_circle(at + Vector2(34, 22), 16.0, Color(0.1, 0.07, 0.04, 0.85))
			draw_texture_rect(hammer, Rect2(at + Vector2(21, 9), Vector2.ONE * 26.0), false)
	if int(p["level"]) > 0:
		_number(at + Vector2(-34, 24), int(p["level"]))

## Its name under it: a newcomer knows what each place is for before tapping it.
func _name(p: Dictionary) -> void:
	var font := load(UiKit.BOLD) as Font
	var text := Loc.t("alliance.buildingDef.%s.name" % p["id"])
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX).x
	var at: Vector2 = p["at"] + Vector2(0.0, 45.0)
	at.y = minf(at.y, ROOM.y - 7.0)
	at.x = clampf(at.x - wide * 0.5, 6.0, ROOM.x - wide - 6.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, 6, Color(0.1, 0.07, 0.04, 0.9))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, LIGHT if String(p["id"]) == chosen else Color("fff8e6"))

func _number(at: Vector2, n: int) -> void:
	draw_circle(at, 14.0, Color(0.1, 0.07, 0.04, 0.88))
	draw_arc(at, 14.0, 0.0, TAU, 24, MapOverlay.HQ_OWN, 2.6, true)
	var font := load(UiKit.BOLD) as Font
	var text := Fmt.amount(Fmt.lang(), n)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(font, at + Vector2(-wide * 0.5, 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("fff8e6"))

func _piece(piece: String, at: Vector2, larger := 1.0, tint := Color.WHITE) -> void:
	var box := MapArt.rect(piece, Vector2.ZERO)
	draw_texture_rect(MapArt.texture(piece), Rect2(at + box.position * larger, box.size * larger), false, tint)

static func _oval(at: Vector2, wide: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 33:
		out.append(at + Vector2(cos(TAU * i / 32.0) * wide, sin(TAU * i / 32.0) * wide * 0.5))
	return out

## The place under a point of the control, or "".
func place_at(point: Vector2) -> String:
	var at := point / maxf(_scale(), 0.01)
	var best := ""
	var near := 78.0
	for p: Dictionary in places:
		var d: Vector2 = at - (p["at"] as Vector2) + Vector2(0.0, 14.0)
		var far := Vector2(d.x, d.y * 1.35).length()
		if far < near:
			near = far
			best = String(p["id"])
	return best

var _press := Vector2.INF

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.position
		elif _press != Vector2.INF:
			var still := _press.distance_to(event.position) < 18.0
			_press = Vector2.INF
			var id := place_at(event.position)
			if still and id != "":
				picked.emit(id)
