class_name WorldChart
extends Control
## The chart of the whole world: its lands round one sea, each planted with its own trees and houses (WorldArt), the lands still closed
## behind fog, boats on the routes between them, and the player's flag where the camp stands. A tap on a land opens its card: look around
## there, sail the whole camp there, or move onto the alliance's ground. It only shows and asks; main.gd talks to the server.

signal closed
signal look_requested(land: String)
## The whole camp goes: `alliance` onto the alliance's ground, else to `land`.
signal sail_requested(land: String, alliance: bool)
signal expedition_requested(land: String, troops: Dictionary)
signal call_home_requested

const SEA := Color("2c6f7e")
const SEA_DEEP := Color("1a4657")
const FOAM := Color("bfe0d6")
const PAPER := Color("f2dfb4")
const INK := Color("22150c")
## What grows on a land of the chart: [group, how many, scale].
const DRESS := [["crag", 3, 0.62], ["pines", 5, 0.60], ["oaks", 3, 0.58], ["palms", 3, 0.62], ["wheat", 3, 0.42], ["farm", 3, 0.56], ["olive", 3, 0.6]]
const VOYAGE_S := 3.2

var _lands: Array = []
var _moved_at: Variant = null
var _now := 0.0
var _hq := 1
var _resources := {}
var _alliance := {}
var _picked := ""
var _asking := ""
var _busy := false
## The base's state (its fighters and its expedition), the clock in ms, and the share of the fighters that will sail.
var _state := {}
var _share := 0.5
var _note := ""
## The voyage being shown: {from, to, at (seconds)}, or {}.
var _voyage := {}
var _art := {}
var _ground := Control.new()
var _moving := Control.new()
var _title := UiKit.label("", UiKit.TITLE + 6.0, PAPER, true)
var _hint := UiKit.label("", UiKit.SMALL + 1.0, PAPER, false, true)
var _close := UiKit.close_button(func() -> void: closed.emit())
var _card := PanelContainer.new()
var _body := VBoxContainer.new()
var _clock := 0.0
## How far the sea is moved up, so the card never lies over the land it speaks of.
var _up := 0.0:
	set(value):
		_up = value
		_ground.queue_redraw()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for c: Control in [_ground, _moving]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(c)
	_ground.draw.connect(_draw_world)
	_moving.draw.connect(_draw_moving)
	var head := MarginContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side in ["left", "right", "top"]:
		head.add_theme_constant_override("margin_" + side, roundi(HudTheme.px(14)))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [_title, _hint]:
		l.add_theme_color_override("font_outline_color", Color(INK, 0.85))
		l.add_theme_constant_override("outline_size", roundi(HudTheme.px(4)))
		words.add_child(l)
	row.add_child(words)
	row.add_child(_close)
	head.add_child(row)
	add_child(head)
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = HudTheme.px(8)
	_card.offset_right = -HudTheme.px(8)
	_card.offset_bottom = -HudTheme.px(12)
	_card.add_theme_stylebox_override("panel", HudTheme.sheet(16.0, 16.0))
	_card.visible = false
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_card.add_child(_body)
	add_child(_card)
	set_process(false)

func is_open() -> bool:
	return visible

## Opens on the chart; the lands arrive with `set_world`.
func open() -> void:
	visible = true
	_picked = ""
	_asking = ""
	_note = ""
	_busy = false
	_voyage = {}
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	_title.text = Loc.t("world.chart")
	_hint.text = Loc.t("world.chartHint")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	set_process(true)
	_render()

func close() -> void:
	visible = false
	set_process(false)
	# Three lands' pictures are only worth their memory while the chart is up.
	_art = {}

## The world as the server tells it (GET /v1/world), the camp's stores, and the player's alliance ({} without one).
func set_world(reply: Dictionary, hq: int, resources: Dictionary, alliance: Variant, state := {}) -> void:
	_state = state
	_lands = LandModel.lands(reply)
	_moved_at = reply.get("movedAt")
	_now = float(reply.get("now", 0))
	_hq = hq
	_resources = resources
	_alliance = alliance if alliance is Dictionary else {}
	for l: Dictionary in _lands:
		if l["open"] and not _art.has(l["land"]):
			_art[l["land"]] = WorldArt.load_art(l["land"])
	if _picked == "" and not _lands.is_empty():
		_picked = LandModel.here(_lands)
	_render()
	_ground.queue_redraw()

func picked() -> String:
	return _picked

func pick(land: String) -> void:
	if _busy or not _voyage.is_empty():
		return
	_picked = land
	_asking = ""
	_note = ""
	_render()
	_ground.queue_redraw()

func show_refusal(reason: String) -> void:
	_busy = false
	_note = reason
	_render()

## The camp has moved: the boat sails across the chart. Returns when it lands.
func play_voyage(from: String, to: String) -> void:
	_card.visible = false
	create_tween().tween_property(self, "_up", 0.0, 0.3)
	_voyage = {"from": from, "to": to, "at": 0.0}
	while visible and not _voyage.is_empty() and float(_voyage["at"]) < VOYAGE_S:
		await get_tree().process_frame

func centre_of(land: String) -> Vector2:
	var p: Dictionary = LandModel.PLACES[land]
	return Vector2(p["at"]) * _sea().size + _sea().position

## The part of the screen the lands lie in: over the card.
func _sea() -> Rect2:
	return Rect2(0.0, HudTheme.px(78) - _up, size.x, size.y * 0.57 - HudTheme.px(78))

func _wide(land: String) -> float:
	return float(LandModel.PLACES[land]["size"]) * minf(size.x, _sea().size.y)

func _process(delta: float) -> void:
	_clock += delta
	if not _voyage.is_empty():
		_voyage["at"] = float(_voyage["at"]) + delta
	_moving.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var best := ""
		var near := INF
		for l: Dictionary in _lands:
			var d: Vector2 = (event.position - centre_of(l["land"])) / Vector2(1.0, 0.7)
			if d.length() < near:
				near = d.length()
				best = l["land"]
		if best != "" and near < _wide(best) * 1.35:
			pick(best)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_ground.queue_redraw()

# ---- What stands still.

func _draw_world() -> void:
	var c := _ground
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]), PackedColorArray([SEA_DEEP, SEA_DEEP, SEA, SEA]))
	var u := HudTheme.px(1.0)
	# The chart's net of lines, and small drawn waves.
	for i in 9:
		c.draw_line(Vector2(size.x * i / 8.0, 0.0), Vector2(size.x * i / 8.0, size.y), Color(PAPER, 0.06), u)
	for i in 15:
		c.draw_line(Vector2(0.0, size.y * i / 14.0), Vector2(size.x, size.y * i / 14.0), Color(PAPER, 0.06), u)
	for i in 70:
		var at := Vector2(GroundMath.hash01(i, 1, 510) * size.x, GroundMath.hash01(i, 2, 510) * size.y)
		var w := u * (5.0 + 5.0 * GroundMath.hash01(i, 3, 510))
		for s in [-1.0, 1.0]:
			c.draw_arc(at + Vector2(w * s, 0.0), w, PI * 1.12, PI * 1.88, 8, Color(FOAM, 0.16), u * 1.4, true)
	_draw_rose(c, Vector2(size.x * 0.80, _sea().end.y - u * 50.0), u * 34.0)
	# The routes.
	for i in _lands.size():
		for j in range(i + 1, _lands.size()):
			var way := _route(_lands[i]["land"], _lands[j]["land"])
			for k in range(0, way.size() - 1, 2):
				c.draw_line(way[k], way[k + 1], Color(PAPER, 0.42), u * 1.8, true)
	for l: Dictionary in _lands:
		_draw_land(c, l, u)

func _draw_land(c: Control, l: Dictionary, u: float) -> void:
	var land: String = l["land"]
	var at := centre_of(land)
	var wide := _wide(land)
	var seed: int = LandModel.PLACES[land]["seed"]
	if land == _picked:
		c.draw_colored_polygon(LandModel.outline(at, wide * 1.30, seed), Color(HudTheme.GOLD, 0.20))
		var ring := LandModel.outline(at, wide * 1.30, seed)
		ring.append(ring[0])
		c.draw_polyline(ring, Color(HudTheme.GOLD, 0.9), u * 2.4, true)
	for step in 3:
		var foam := LandModel.outline(at, wide * (1.21 - 0.07 * step), seed)
		foam.append(foam[0])
		c.draw_polyline(foam, Color(FOAM, 0.16 + 0.12 * step), u * 1.6, true)
	# A thick edge in shade, a beach, then the green.
	c.draw_colored_polygon(LandModel.outline(at + Vector2(0.0, u * 6.0), wide * 1.02, seed), Color(INK, 0.55))
	var sand := LandLook.tone(land, "sand", MapPicture.SAND).lightened(0.14)
	c.draw_colored_polygon(LandModel.outline(at, wide, seed), sand)
	var edge := LandModel.outline(at, wide, seed)
	edge.append(edge[0])
	c.draw_polyline(edge, Color(INK, 0.8), u * 1.6, true)
	c.draw_colored_polygon(LandModel.outline(at, wide * 0.88, seed + 1), LandLook.tone(land, "steppe", MapPicture.STEPPE))
	c.draw_colored_polygon(LandModel.outline(at - Vector2(0.0, wide * 0.05), wide * 0.66, seed + 2), LandLook.tone(land, "meadow", MapPicture.MEADOW))
	if _art.has(land):
		_dress(c, land, at, wide, seed)

## Trees, fields, houses and rocks of the land itself, the farthest first.
func _dress(c: Control, land: String, at: Vector2, wide: float, seed: int) -> void:
	var art: WorldArt = _art[land]
	var things: Array = []
	var n := 0
	for d: Array in DRESS:
		for i in int(d[1]):
			n += 1
			var a := GroundMath.hash01(seed, n, 520) * TAU
			var r := 0.24 + 0.55 * GroundMath.hash01(seed, n, 521)
			things.append([at + Vector2(cos(a), sin(a) * 0.56) * wide * r, d[0], float(d[2]), GroundMath.hash01(seed, n, 522)])
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	var k := wide / 260.0
	for t: Array in things:
		if not art.groups.has(t[1]):
			continue
		var f: Dictionary = art.atlas["frames"][art.frame_of(t[1], t[3])]
		var s := art.scale * float(t[2]) * k * 1.7
		c.draw_texture_rect_region(art.atlas["texture"], Rect2(t[0] - Vector2(f["ax"], f["ay"]) * s, Vector2(f["w"], f["h"]) * s), Rect2(f["x"], f["y"], f["w"], f["h"]))

func _draw_rose(c: Control, at: Vector2, r: float) -> void:
	c.draw_arc(at, r, 0.0, TAU, 48, Color(PAPER, 0.35), HudTheme.px(1.4), true)
	c.draw_arc(at, r * 0.78, 0.0, TAU, 48, Color(PAPER, 0.22), HudTheme.px(1.0), true)
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2.0
		var long := r * (1.12 if i % 2 == 0 else 0.62)
		var tip := at + Vector2.from_angle(a) * long
		for side in [-1.0, 1.0]:
			c.draw_colored_polygon(PackedVector2Array([at, at + Vector2.from_angle(a + side * 0.40) * r * 0.24, tip]), Color(PAPER, 0.62 if side < 0.0 else 0.30))

## The way between two lands, a bend over the sea, as evenly spaced points.
func _route(a: String, b: String) -> PackedVector2Array:
	var p := centre_of(a)
	var q := centre_of(b)
	var middle := (p + q) * 0.5 + (q - p).orthogonal() * 0.16
	var out := PackedVector2Array()
	for i in 41:
		var t := i / 40.0
		out.append(p.lerp(middle, t).lerp(middle.lerp(q, t), t))
	return out

# ---- What moves.

func _draw_moving() -> void:
	var c := _moving
	var u := HudTheme.px(1.0)
	for i in _lands.size():
		var a: String = _lands[i]["land"]
		var b: String = _lands[(i + 1) % _lands.size()]["land"]
		if a != b and _voyage.is_empty():
			_boat(c, _route(a, b), fposmod(_clock / 46.0 + i * 0.37, 1.0), 0.55)
	for l: Dictionary in _lands:
		var at := centre_of(l["land"])
		var wide := _wide(l["land"])
		if not l["open"]:
			for k in 11:
				var drift := Vector2(sin(_clock * 0.23 + k * 1.7), cos(_clock * 0.19 + k)) * u * 5.0
				var where := at + Vector2(cos(k * 2.4), sin(k * 2.4) * 0.6) * wide * (0.25 + 0.075 * k) + drift
				c.draw_circle(where, wide * 0.42, Color(0.86, 0.89, 0.88, 0.17))
		var name_at := at + Vector2(0.0, wide * 0.80)
		_name(c, LandLook.title(l["land"]), name_at, UiKit.BIG)
		if l["here"] and _voyage.is_empty():
			FlagCloth.draw(c, at + Vector2(-u * 6.0, -wide * 0.05), u * 0.42, _clock * 1000.0, 0.0, null, 170.0)
		# The expedition's smaller flag, over the land it camps in.
		if String(ExpeditionModel.of(_state).get("land", "")) == String(l["land"]) and ExpeditionModel.phase(ExpeditionModel.of(_state), _now) == "camped":
			FlagCloth.draw(c, at + Vector2(wide * 0.30, 0.0), u * 0.27, _clock * 1000.0 + 700.0, 0.0, null, 150.0)
	if not _voyage.is_empty():
		_boat(c, _route(_voyage["from"], _voyage["to"]) if _voyage["from"] != _voyage["to"] else PackedVector2Array([centre_of(_voyage["to"]), centre_of(_voyage["to"])]), smoothstep(0.0, 1.0, float(_voyage["at"]) / VOYAGE_S), 1.15, true)

func _boat(c: Control, way: PackedVector2Array, share: float, k: float, flagged := false) -> void:
	# Boats of any open land will do: they are the same trade.
	var art: WorldArt = _art.get("island", _art.get(LandModel.here(_lands)))
	if art == null or not art.groups.has("boat"):
		return
	var f := share * (way.size() - 1)
	var i := mini(int(f), way.size() - 2)
	var at := way[i].lerp(way[i + 1], f - i)
	var right := way[i + 1].x >= way[i].x
	var frame: Dictionary = art.atlas["frames"][art.frame_of("boat", 0.2)]
	var s := art.scale * k * HudTheme.px(1.0)
	var bob := sin(_clock * 2.1 + share * 40.0)
	c.draw_set_transform(at + Vector2(0.0, bob * HudTheme.px(1.0)), bob * 0.05, Vector2(-1.0 if right else 1.0, 1.0) * s)
	c.draw_texture_rect_region(art.atlas["texture"], Rect2(-float(frame["ax"]), -float(frame["ay"]), frame["w"], frame["h"]), Rect2(frame["x"], frame["y"], frame["w"], frame["h"]))
	c.draw_set_transform(Vector2.ZERO)
	if flagged:
		FlagCloth.draw(c, at + Vector2(0.0, -HudTheme.px(14.0)), HudTheme.px(0.22), _clock * 1000.0, 0.0, null, 150.0)

func _name(c: Control, text: String, at: Vector2, font_size: float) -> void:
	var font: Font = load(UiKit.BOLD)
	var px := HudTheme.font(font_size)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := at - Vector2(wide * 0.5, 0.0)
	c.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(HudTheme.px(5)), Color(INK, 0.9))
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PAPER)

# ---- The card.

func _render() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var l := LandModel.of(_lands, _picked)
	_card.visible = not l.is_empty() and _voyage.is_empty()
	if l.is_empty():
		return
	if _asking == "expedition":
		_render_expedition(l)
	elif _asking != "":
		_render_question(l)
	else:
		_render_land(l)
	if _note != "":
		_body.add_child(UiKit.warning(Loc.t("reason." + _note)))
	_make_room.call_deferred()

func _make_room() -> void:
	await get_tree().process_frame
	if not visible or _picked == "":
		return
	var foot := centre_of(_picked).y + _up + _wide(_picked) * 0.92
	var to := clampf(foot - (size.y + _card.offset_bottom - _card.get_combined_minimum_size().y), 0.0, size.y * 0.4) if _card.visible else 0.0
	if absf(to - _up) > 1.0:
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(self, "_up", to, 0.35)

func _render_land(l: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	var picture := Picture.new("lands/" + String(l["land"]), 122.0)
	picture.custom_minimum_size.x = HudTheme.px(92)
	picture.focus = Vector2(0.5, 0.62)
	picture.modulate = Color.WHITE if l["open"] else Color(0.55, 0.58, 0.60)
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	words.add_child(UiKit.label(LandLook.title(l["land"]), UiKit.TITLE, HudTheme.TEXT, true))
	if l["open"]:
		var marks: Array = []
		if l["here"]:
			marks.append(UiKit.badge(Loc.t("world.here"), Color("4c6b2c")))
		if l["home"]:
			marks.append(UiKit.badge(Loc.t("world.home"), Color("7a4b22")))
		if not marks.is_empty():
			words.add_child(UiKit.chips(marks))
		words.add_child(UiKit.label(Loc.t("background.%s.desc" % l["land"]), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	else:
		words.add_child(UiKit.label(Loc.t("world.soon"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	row.add_child(words)
	_body.add_child(row)
	if not l["open"]:
		return
	_body.add_child(UiKit.chips([
		UiKit.stat_chip("base", Loc.t("world.camps", {"count": Fmt.amount(Fmt.lang(), l["camps"])})),
		UiKit.stat_chip("victory", Loc.t("world.freed", {"count": Fmt.amount(Fmt.lang(), l["freed"])})),
		UiKit.stat_chip("alliance", Loc.t("world.alliances", {"count": Fmt.amount(Fmt.lang(), l["alliances"])})),
	]))
	var away := ExpeditionModel.of(_state)
	var tents := String(away.get("land", "")) == String(l["land"])
	var phase := ExpeditionModel.phase(away, _now) if tents else ""
	if tents:
		_body.add_child(UiKit.fact("troop_infantry" if phase == "camped" else "ship", _tents_line(away, phase), HudTheme.GOLD))
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", roundi(HudTheme.px(8)))
	buttons.add_theme_constant_override("v_separation", roundi(HudTheme.px(6)))
	if not l["here"]:
		_button(buttons, Loc.t("world.goThere") if phase == "camped" else Loc.t("world.look"), "green" if phase == "camped" else "wood", func() -> void: look_requested.emit(l["land"]))
		if phase == "camped":
			_button(buttons, Loc.t("world.callHome"), "blue", func() -> void:
				_busy = true
				call_home_requested.emit())
		elif away.is_empty():
			_button(buttons, Loc.t("world.expedition"), "blue", func() -> void:
				_asking = "expedition"
				_note = ""
				_render())
		_button(buttons, Loc.t("world.move"), "wood" if phase == "camped" else "green", func() -> void:
			_asking = "land"
			_note = ""
			_render())
	if _alliance_ground() == l["land"]:
		_button(buttons, Loc.t("world.moveAlliance"), "blue", func() -> void:
			_asking = "alliance"
			_note = ""
			_render())
	if buttons.get_child_count() > 0:
		_body.add_child(buttons)
	else:
		buttons.free()

func _tents_line(e: Dictionary, phase: String) -> String:
	if phase == "camped":
		return Loc.t("world.tentsHere", {"count": Fmt.amount(Fmt.lang(), ExpeditionModel.fighters(e))})
	return Loc.t("world.tentsSailing" if phase == "sailing" else "world.tentsBack", {"time": Fmt.duration(ExpeditionModel.left(e, _now))})

## Before an expedition sails: what it is, how many go, the price and the time at sea.
func _render_expedition(l: Dictionary) -> void:
	var lang := Fmt.lang()
	var small := _hq < ExpeditionModel.min_hq()
	_body.add_child(UiKit.label(Loc.t("world.expeditionTitle", {"land": LandLook.title(l["land"])}), UiKit.TITLE, HudTheme.TEXT, true, true))
	_body.add_child(UiKit.label(Loc.t("world.expeditionText"), UiKit.BODY, HudTheme.TEXT, false, true))
	var home: Dictionary = _state.get("troops", {})
	var most := mini(ExpeditionModel.room(_hq), ExpeditionModel.fighters({"troops": home}))
	var count := ceili(most * _share)
	var price := ExpeditionModel.cost(_hq)
	if small:
		_body.add_child(UiKit.warning(Loc.t("world.expeditionNeeds", {"level": Fmt.amount(lang, ExpeditionModel.min_hq())})))
	else:
		_body.add_child(UiKit.chips([UiKit.label(Loc.t("world.expeditionCount"), UiKit.SMALL + 1.0, HudTheme.RING, true), UiKit.stat_chip("troop_infantry", Fmt.amount(lang, count))]))
		var shares := HBoxContainer.new()
		shares.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
		for s: float in [0.25, 0.5, 0.75, 1.0]:
			_button(shares, Fmt.amount(lang, ceili(most * s)), "blue" if is_equal_approx(s, _share) else "wood", func() -> void:
				_share = s
				_render())
		_body.add_child(shares)
		_body.add_child(UiKit.fact("info", Loc.t("world.expeditionRoom", {"count": Fmt.amount(lang, ExpeditionModel.room(_hq))}), HudTheme.TEXT_SECOND))
		var chips: Array = [UiKit.label(Loc.t("world.price"), UiKit.SMALL + 1.0, HudTheme.RING, true)]
		for id: String in price:
			chips.append(UiKit.cost_chip(id, Fmt.amount(lang, price[id]), float(_resources.get(id, 0.0)) < float(price[id])))
		_body.add_child(UiKit.chips(chips))
		_body.add_child(UiKit.fact("clock", Loc.t("world.expeditionSail", {"time": Fmt.duration(ExpeditionModel.sail_ms())})))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_button(row, Loc.t("world.stay"), "wood", func() -> void:
		_asking = ""
		_note = ""
		_render())
	var send := _button(row, Loc.t("world.expeditionSend"), "green", func() -> void:
		_busy = true
		_note = ""
		_render()
		expedition_requested.emit(l["land"], ExpeditionModel.pick(home, count)))
	send.disabled = _busy or small or count <= 0 or not LandModel.can_pay(price, _resources)
	_body.add_child(row)

## The land the alliance's headquarters stands in, or "".
func _alliance_ground() -> String:
	return String(_alliance.get("land", "")) if _alliance.get("hq") is Dictionary else ""

## Before the camp goes: what it costs, and what it will be like there.
func _render_question(l: Dictionary) -> void:
	var to_alliance := _asking == "alliance"
	_body.add_child(UiKit.label(Loc.t("world.moveAllianceTitle") if to_alliance else Loc.t("world.moveTitle", {"land": LandLook.title(l["land"])}), UiKit.TITLE, HudTheme.TEXT, true, true))
	_body.add_child(UiKit.label(Loc.t("world.moveText"), UiKit.BODY, HudTheme.TEXT, false, true))
	var price := LandModel.cost(_hq)
	var chips: Array = [UiKit.label(Loc.t("world.price"), UiKit.SMALL + 1.0, HudTheme.RING, true)]
	for id: String in price:
		chips.append(UiKit.cost_chip(id, Fmt.amount(Fmt.lang(), price[id]), float(_resources.get(id, 0.0)) < float(price[id])))
	_body.add_child(UiKit.chips(chips))
	if to_alliance:
		_body.add_child(UiKit.fact("victory", Loc.t("world.sheltered")))
	elif l["home"]:
		_body.add_child(UiKit.fact("base", Loc.t("world.homeText")))
	else:
		var loss := LandModel.losses()
		var shown := {}
		for k: String in loss:
			shown[k] = Fmt.amount(Fmt.lang(), loss[k])
		_body.add_child(UiKit.fact("info", Loc.t("world.abroadText", shown)))
		_body.add_child(UiKit.fact("alliance", Loc.t("world.abroadSafe")))
	_body.add_child(UiKit.fact("clock", Loc.t("world.rest", {"hours": Fmt.amount(Fmt.lang(), LandModel.rest_hours())}), HudTheme.TEXT_SECOND))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_button(row, Loc.t("world.stay"), "wood", func() -> void:
		_asking = ""
		_note = ""
		_render())
	var sail := _button(row, Loc.t("world.sail"), "green", func() -> void:
		_busy = true
		_note = ""
		_render()
		sail_requested.emit(l["land"], to_alliance))
	sail.disabled = _busy or not LandModel.can_pay(price, _resources)
	_body.add_child(row)

func _button(row: Container, text: String, kind: String, then: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.0))
	b.add_theme_font_override("font", load(UiKit.BOLD))
	b.disabled = _busy
	HudTheme.dress(b, kind)
	b.pressed.connect(then)
	row.add_child(b)
	return b
