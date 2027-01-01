class_name BattleStage
extends Control
## The battle picture itself: the land (BattleGround), and on it the cover, the trees and grass, everyone who fights and what flies between
## them, at the moment `seconds` of a plan (BattleModel). It only draws; BattleScene runs the clock. It does not mirror in Arabic.

## Picture units per painting px of a figure at its full size, and how fine the figures and the cover are drawn (their sheets' px per painting px).
const UNIT := 1.05
const NIGHT := Color(0.44, 0.52, 0.80)
const TORCH := Color(1.0, 0.62, 0.22)
## Clips played once: they stay on their last picture.
const ONCE: Array[String] = ["shoot", "fire", "strike", "hit", "fall", "rise", "throw", "order", "plant"]
## The colour that flies off each kind of cover.
const STONE := {"tan": Color("c7a076"), "red": Color("b9805f"), "moss": Color("8c9276"), "dark": Color("6d6478"), "sandbags": Color("b59a6c"), "sandbags_short": Color("b59a6c"), "crates": Color("7d583c"), "logs": Color("8a6038"), "wall": Color("c9bda9"), "stakes": Color("54423a")}
const COVER := "res://data/battle-cover.json"
const COVER_SHEET := "res://art/battle/cover.webp"

var seconds := 0.0
var _plan: Dictionary = {}
var _place: Dictionary = {}
var _world := Vector2(768, 1152)
var _keys: Array = []
## The pictures of what stands on the ground, held while the fight is shown.
var _sheet: Texture2D
var _wild: Texture2D
var _stock: Dictionary = {}
var _puff := CampLife.puff_texture()
var _ground := BattleGround.new()
var _picture := Control.new()
## Fire and flashes, added to the light of the picture.
var _lights := Control.new()
var _view := Transform2D.IDENTITY
## When each shot of the plan is fired, and when each piece of cover is struck: looked up every frame.
var _shot_at := PackedFloat32Array()
var _struck: Array[PackedFloat32Array] = []

static var _pieces: Dictionary = {}

static func pieces() -> Dictionary:
	if _pieces.is_empty():
		_pieces = JSON.parse_string(FileAccess.get_file_as_string(COVER))
	return _pieces

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Control in [_ground, _picture, _lights]:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
		add_child(layer)
	_picture.draw.connect(_draw_picture)
	_lights.draw.connect(_draw_lights)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add

## The pictures a plan needs, to have them ready before it starts.
static func pictures(plan: Dictionary) -> Array[String]:
	var out := BattleGround.pictures(plan["ground"])
	out.append_array([COVER_SHEET, BattleWild.sheet_path(BattlePlaces.land_of(plan["ground"]))])
	for kind: String in kinds(plan):
		out.append_array(FigureLibrary.paths_of(kind))
	return out

static func kinds(plan: Dictionary) -> Array:
	var seen := {}
	for s: Dictionary in plan["soldiers"]:
		seen[s["kind"]] = true
	return seen.keys()

func show_plan(plan: Dictionary) -> void:
	_plan = plan
	_place = BattlePlaces.facts(plan["ground"])
	_world = BattlePlaces.world(plan["ground"])
	_keys = BattleCamera.keys(plan)
	_ground.show_plan(plan)
	_sheet = load(COVER_SHEET)
	var land := BattlePlaces.land_of(plan["ground"])
	_wild = load(BattleWild.sheet_path(land))
	_stock = BattleWild.stock(land)
	_shot_at = PackedFloat32Array()
	_struck = []
	for c: Dictionary in plan["covers"]:
		_struck.append(PackedFloat32Array())
	for s: Dictionary in plan["shots"]:
		_shot_at.append(s["at"])
		if int(s["cover"]) >= 0:
			_struck[s["cover"]].append(float(s["at"]) + BattleFx.STREAK_S * 0.6)
	seconds = 0.0

func clear() -> void:
	_plan = {}
	_ground.clear()
	_sheet = null
	_wild = null

func redraw() -> void:
	if not _plan.is_empty():
		var jolt := BattleModel.shake(_plan, seconds) * 20.0
		_view = BattleCamera.view(_keys, seconds, size, _world, Vector2(sin(seconds * 61.0), cos(seconds * 47.0)) * jolt)
		_ground.redraw(seconds, _view, _light())
	_picture.queue_redraw()
	_lights.queue_redraw()

func _light() -> Color:
	# A night attack is fought in the dark, by the light of the shots.
	return NIGHT if _plan["tactic"] == "night" else _place.get("tint", Color.WHITE)

func _depth(at: Vector2) -> float:
	return BattlePlaces.depth(_plan["ground"], at.y)

func _draw_picture() -> void:
	if _plan.is_empty():
		return
	var t := seconds
	var light := _light()
	_picture.draw_set_transform_matrix(_view)
	# Everything that stands on the ground, the farthest first.
	var list := []
	for i in (_plan["covers"] as Array).size():
		list.append([(_plan["covers"][i]["at"] as Vector2).y, "cover", i])
	list.append([(_place["flag"] as Vector2).y, "flag", 0])
	for i in (_place["trees"] as Array).size():
		list.append([(_place["trees"][i][1] as Vector2).y, "tree", i])
	for i in (_place["grass"] as Array).size():
		if BattleGround.torn(_plan, _place["grass"][i][0], t):
			continue
		list.append([(_place["grass"][i][0] as Vector2).y, "grass", i])
	var poses := []
	for s: Dictionary in _plan["soldiers"]:
		var p := BattleModel.pose(_plan, s, t)
		poses.append(p)
		if float(p["alpha"]) > 0.0:
			# The fallen lie under those who stand.
			list.append([(p["at"] as Vector2).y - (12.0 if p["clip"] == "fall" else 0.0), "soldier", poses.size() - 1])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for it: Array in list:
		match String(it[1]):
			"cover":
				_draw_cover(it[2], t, light)
			"flag":
				_draw_flag(t)
			"tree":
				var tree: Array = _place["trees"][it[2]]
				BattleWild.draw(_picture, _wild, _stock["pieces"][tree[0]], _stock["px"], tree[1], tree[2], BattleWild.lean(_plan, tree[1], t, 1.0), light)
			"grass":
				var tuft: Array = _place["grass"][it[2]]
				BattleWild.draw(_picture, _wild, _stock["pieces"][BattleWild.tuft(tuft[1], _place["air"])], _stock["px"], tuft[0], tuft[2], BattleWild.lean(_plan, tuft[0], t, 3.2), light, 1)
			_:
				_draw_soldier(_plan["soldiers"][it[2]], poses[it[2]], t, light)
	_draw_burning(t, light)
	for s: Dictionary in _plan["smokes"]:
		BattleFx.screen(_picture, s, t - float(s["at"]), light)
	for s: Dictionary in _fired(t, BattleFx.WISP_S):
		var since := t - float(s["at"])
		BattleFx.shot(_picture, _puff, s, since, _depth(s["from"]), light)
		BattleFx.strike(_picture, _puff, s, since - BattleFx.STREAK_S * 0.6, _depth(s["to"]), _stone(s), light)
	for b: Dictionary in _plan["blows"]:
		BattleFx.blow(_picture, b, t - float(b["at"]), _depth(b["pos"]))
	for s: Dictionary in _plan["throws"]:
		BattleFx.bundle(_picture, _puff, s, t - float(s["at"]), light)
	for b: Dictionary in _plan["blasts"]:
		BattleFx.blast(_picture, _puff, b, t - float(b["at"]), light)
	_draw_marks(poses, t)
	BattleWild.birds(_picture, _plan, _place, t, light)
	BattleFx.air(_picture, _puff, _place["air"], _world, t, light)
	_picture.draw_set_transform_matrix(Transform2D.IDENTITY)
	_shade()

## The shots of the last `within` seconds.
func _fired(t: float, within: float) -> Array:
	return (_plan["shots"] as Array).slice(_shot_at.bsearch(t - within), _shot_at.bsearch(t, false))

func _stone(shot: Dictionary) -> Color:
	if int(shot["cover"]) < 0:
		return BattleFx.DUST
	var piece := String(_plan["covers"][shot["cover"]]["piece"])
	return STONE.get(piece, STONE.get(piece.get_slice("_", 1), BattleFx.DUST))

func _draw_cover(i: int, t: float, light: Color) -> void:
	var c: Dictionary = _plan["covers"][i]
	var at: Vector2 = c["at"]
	# A shot into it shakes it.
	var last := _struck[i].bsearch(t, false) - 1
	if last >= 0 and t - _struck[i][last] < 0.16:
		var since := t - _struck[i][last]
		at += Vector2(1.6, -0.8) * sin(since * 90.0) * (1.0 - since / 0.16)
	piece(_picture, c["piece"], at, _depth(at), light)

## A piece of the cover sheet with the shade it throws, its foot at `at`.
static func piece(on: CanvasItem, name_: String, at: Vector2, size: float, light: Color) -> void:
	var facts: Dictionary = pieces()["pieces"][name_]
	var k := UNIT / float(pieces()["px"]) * size
	var r: Array = facts["rect"]
	var from := Rect2(r[0], r[1], r[2], r[3])
	on.draw_texture_rect_region(load(COVER_SHEET), Rect2(at - Vector2(facts["foot"][0], facts["foot"][1]) * k, from.size * k), from, light)

## The smoke and fire of what burns: the camp's fire, or what a blast set alight.
func _draw_burning(t: float, light: Color) -> void:
	var since := BattleGround.broken(_plan, t)
	var lit := _place.has("after")
	if lit and since < 0.0:
		return
	for i in (_place["smokes"] as Array).size():
		var at: Vector2 = _place["smokes"][i]
		if lit:
			BattleFx.burning(_picture, at, t, minf(1.0, since * 0.8), light)
		else:
			MapSheet.fire(_picture.get_canvas_item(), at + Vector2(0, 20), 22.0, t * 1000.0)
			BattleFx.column(_picture, at - Vector2(0, 22), t, 0.5, BattleFx.SMOKE * light, 0.30)

func _draw_soldier(s: Dictionary, p: Dictionary, t: float, light: Color) -> void:
	var card := FigureLibrary.card(s["kind"], p["clip"])
	var at: Vector2 = p["at"]
	var size := _depth(at) * float(s["size"])
	var px := FigureLibrary.px_of(s["kind"])
	var frames: int = card["frames"]
	var frame := floori(float(p["seconds"]) * float(card["fps"]))
	if p["clip"] == "walk":
		# The feet keep to the ground.
		frame = posmod(floori(float(p["walked"]) / (FigureLibrary.stride_of(s["kind"]) * UNIT * size) * frames) + int(s["i"]) * 3, frames)
	elif p["clip"] in ONCE:
		frame = mini(frame, frames - 1)
	else:
		frame = posmod(frame + int(s["i"]), frames)
	var alpha := float(p["alpha"])
	var shade := Vector2(40, 19) * size
	if p["clip"] == "fall":
		shade *= 1.5
		if s["down"] >= 0.0:
			BattleFx.dropped(_picture, at, t - float(s["down"]), s["side"] == "ours", size, Color(light, alpha))
	BattleFx.soft(_picture, _puff, at + Vector2(3, 1), shade, CampLife.GROUND_SHADOW * Color(1, 1, 1, alpha))
	if s["role"] == "lead" and p["clip"] != "fall":
		# Who leads has a ring of their side's colour at their feet.
		_picture.draw_set_transform_matrix(_view * Transform2D(0.0, Vector2(1.0, 0.45) * size, 0.0, at))
		_picture.draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 28, Color(BattleHud.OURS if s["side"] == "ours" else BattleHud.THEIRS, 0.9 * alpha), 4.0, true)
		_picture.draw_set_transform_matrix(_view)
	if p["clip"] == "walk" and int(s["i"]) % 2 == 0:
		BattleFx.soft(_picture, _puff, at + Vector2(0, 4), Vector2(46, 24) * size, Color(BattleFx.DUST * light, 0.3 * alpha))
	var k := UNIT / px * size
	var cell: Vector2 = card["cell"]
	# No two coats are quite the same.
	var tint := lerpf(0.90, 1.08, float(s["tint"]))
	var columns: PackedInt32Array = card["columns"]
	_picture.draw_texture_rect_region(card["texture"], Rect2(at - (card["foot"] as Vector2) * k, cell * k), Rect2(Vector2(columns[p["way"]], frame) * cell, cell), Color(light.r * tint, light.g * tint, light.b * tint, alpha))

## "!" over those who have just seen us.
func _draw_marks(poses: Array, t: float) -> void:
	for mark: Array in _plan["shouts"]:
		if not mark[1] in ["spotted", "ambush"]:
			continue
		var since := t - float(mark[0])
		if since < 0.0 or since > 0.9:
			return
		for i in poses.size():
			if _plan["soldiers"][i]["side"] == "theirs" and i % 2 == 0:
				var at: Vector2 = poses[i]["at"]
				var size := _depth(at) * (1.5 - 0.5 * minf(1.0, since * 7.0))
				var top := at + Vector2(0, -96.0) * _depth(at)
				var fade := 1.0 - smoothstep(0.6, 0.9, since)
				for part: Array in [[3.0, BattleFx.INK], [0.0, HudTheme.GOLD]]:
					var g := float(part[0])
					_picture.draw_colored_polygon(PackedVector2Array([top + Vector2(-5 - g, -24 - g) * size, top + Vector2(5 + g, -24 - g) * size, top + Vector2(2.4 + g, -6 + g) * size, top + Vector2(-2.4 - g, -6 + g) * size]), Color(part[1], fade))
					_picture.draw_circle(top + Vector2(0, 1) * size, (3.6 + g) * size, Color(part[1], fade))

## The flag of whoever holds the ground: ours goes up over ground we won, and has flown over our camp from the start.
func _draw_flag(t: float) -> void:
	var end := float(_plan["end_at"])
	var low := 1.0 - smoothstep(end + 0.45, end + 1.6, t)
	if _plan["held"]:
		low = 0.0 if _plan["win"] else smoothstep(end + 0.3, end + 1.5, t)
	elif not _plan["win"] or t < end + 0.3:
		return
	# It sets the canvas's transform for itself: given where it stands on the screen, then the view is put back.
	FlagCloth.draw(_picture, _view * (_place["flag"] as Vector2), 0.92 * _view.get_scale().x, t * 1000.0, low)
	_picture.draw_set_transform_matrix(_view)

## Dark corners, so the eye stays on the fight.
func _shade() -> void:
	var s := _picture.size
	var dark := Color(0.05, 0.02, 0.01, 0.24)
	var none := Color(dark, 0.0)
	var w := s.x * 0.16
	_picture.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, s.y), Vector2(0, s.y)]), PackedColorArray([dark, none, none, dark]))
	_picture.draw_polygon(PackedVector2Array([Vector2(s.x - w, 0), Vector2(s.x, 0), s, Vector2(s.x - w, s.y)]), PackedColorArray([none, dark, dark, none]))
	_picture.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.84), Vector2(s.x, s.y * 0.84), s, Vector2(0, s.y)]), PackedColorArray([none, none, dark, dark]))

## The light that fire and shots throw.
func _draw_lights() -> void:
	if _plan.is_empty():
		return
	var t := seconds
	_lights.draw_set_transform_matrix(_view)
	var night: bool = _plan["tactic"] == "night"
	var dark := 1.0 if night else (0.6 if _plan["place"] == "fortress" else 0.3)
	for s: Dictionary in _fired(t, 0.16):
		var since := t - float(s["at"])
		if since < 0.16:
			_glow(s["from"], 78.0, TORCH, 0.62 * dark * (1.0 - since / 0.16))
			if since < BattleFx.STREAK_S:
				_lights.draw_line((s["from"] as Vector2).lerp(s["to"], since / BattleFx.STREAK_S * 0.8), (s["from"] as Vector2).lerp(s["to"], minf(1.0, since / BattleFx.STREAK_S + 0.15)), Color(1.0, 0.7, 0.35, 0.4 * maxf(dark, 0.4)), 4.0)
	for s: Dictionary in _plan["throws"]:
		var f := (t - float(s["at"])) / BattleSim.FLIGHT_S
		if f >= 0.0 and f < 1.0:
			_glow(BattleFx.flight(s, f), 80.0, TORCH, 0.8 * dark)
	for b: Dictionary in _plan["blasts"]:
		var since := t - float(b["at"])
		if since >= 0.0 and since < 1.0:
			_glow(b["pos"], 430.0 if b["gate"] else (300.0 if b.get("big", false) else 190.0), TORCH, (0.35 + 0.65 * dark) * pow(1.0 - since, 2.0))
	if _plan["place"] == "fortress":
		_glow(Vector2(384, 120), 520.0, Color(1.0, 0.25, 0.1), 0.16 + 0.04 * sin(t * 3.0))
	for l: Array in _place["lights"]:
		_glow(l[0], float(l[1]), TORCH, 0.30 * maxf(dark, 0.55) + 0.05 * sin(t * 11.0 + (l[0] as Vector2).x))
	var burns := BattleGround.broken(_plan, t) if _place.has("after") else -1.0
	if burns > 0.0:
		for at: Vector2 in _place["smokes"]:
			_glow(at, 150.0, TORCH, minf(1.0, burns) * (0.36 * maxf(dark, 0.6) + 0.06 * sin(t * 13.0)))
	if night:
		# Torches where they keep watch.
		for u: float in [-0.9, 0.05, 0.95]:
			_glow(BattlePlaces.on_line(float(_place["theirs"]) - 46.0, u), 170.0, TORCH, 0.40 + 0.05 * sin(t * 9.0 + u * 7.0))

func _glow(at: Vector2, r: float, color: Color, strength: float) -> void:
	_lights.draw_texture_rect(_puff, Rect2(at - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), false, Color(color, strength))
