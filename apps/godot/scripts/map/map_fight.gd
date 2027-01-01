class_name MapFight
extends RefCounted
## A fight on the world map, in the few seconds after a column reaches its target: ours run up and take cover, both sides fire, ours charge
## or are thrown back, and only then does a beaten post fall, with our flag over it. The same soldiers as in the battle picture, small
## (visuals/figures/raider and sentry). And what is seen at a village that was helped: the loads set down and the people glad of it.
## Everything follows from how long ago it began; the caller draws it over the map.

## Milliseconds: they are in place, the charge, it is decided, the column goes home (MarchesModel.FIGHT_MS).
const PLACED := 800.0
const CHARGE := 4300.0
const DECIDED := 5300.0
const FALLS_MS := 900.0
## How far the two sides are spread, in world units at the map's usual zoom.
const REACH := 58.0
## Most of each side, and the troops each of ours stands for.
const MOST := 7
const TROOPS_EACH := 30
## One cycle behind cover: down, up, fire, down.
const CYCLE := 1750.0
const SHOT := 1180.0
const UP := 760.0
const UP_TO := 1610.0
## Their size in the sheets against the column's (1.5 px per painting px).
const SHEET := 1.5
## Where each stands, from the middle of the target, on the side ours came from (x grows away from it), as shares of `reach`.
const OURS_AT: Array[Vector2] = [Vector2(1.70, 0.25), Vector2(1.95, -0.30), Vector2(1.55, 0.85), Vector2(2.28, 0.02), Vector2(2.12, 0.62), Vector2(1.90, 1.25), Vector2(2.52, 0.42)]
const THEIRS_AT: Array[Vector2] = [Vector2(0.10, 0.30), Vector2(0.26, -0.28), Vector2(-0.10, 0.88), Vector2(-0.30, 0.55), Vector2(0.06, 1.35), Vector2(-0.45, 1.12), Vector2(-0.70, 0.90)]
const COVER_AT: Array = [[Vector2(1.48, 0.28), "ours"], [Vector2(1.73, -0.27), "ours"], [Vector2(1.33, 0.88), "ours"], [Vector2(0.32, 0.36), "theirs"], [Vector2(0.48, -0.24), "theirs"], [Vector2(0.12, 0.94), "theirs"]]
## Nearer the viewer than the middle of the target by this share of `reach`, so what it has in front does not hide them.
const AHEAD := 0.34

static func figures(troops: int) -> int:
	return clampi(2 + ceili(float(troops) / TROOPS_EACH), 3, MOST)

## Everyone there at `since` ms: [{ours, at (from the target's middle), clip, frame_s (seconds into the clip), flip (they face left), shot (ms
## since they fired, or -1), alpha}]. `reach` is how far apart they are and `girth` how wide the target. `side`: 1 when ours came from the right of the target, -1 from the left. `won`: 1, 0, or -1 when it is not known yet: the fight
## goes on. `endless`: raiders at a gate that nobody has come to help.
static func cast(since: float, side: float, reach: float, girth: float, ours: int, theirs: int, won: int, endless := false) -> Array:
	var out := []
	for mine: bool in [true, false]:
		var n := ours if mine else theirs
		for i in n:
			var spot := place(OURS_AT[i] if mine else THEIRS_AT[i], side, reach, girth)
			var turn := i * 431.0 + (0.0 if mine else 260.0)
			# Ours face the target, they face ours.
			var f := {"ours": mine, "at": spot, "clip": "crouch", "frame_s": since / 1000.0, "flip": (side > 0.0) == mine, "shot": -1.0, "alpha": 1.0}
			var decided := won >= 0 and since >= DECIDED and not endless
			var victor := mine == (won == 1)
			if since < PLACED and not endless:
				var k := clampf((since - i * 50.0) / (PLACED - 100.0), 0.0, 1.0)
				f["clip"] = "walk"
				f["at"] = spot + Vector2(side * reach * (1.0 - k) * (0.7 if mine else -0.55), 0.0)
			elif decided and not victor:
				_beaten(f, since - DECIDED, i, n, side, reach)
			elif decided:
				f["clip"] = "cheer"
				f["frame_s"] = (since + turn) / 1000.0
				if mine:
					f["at"] = spot - Vector2(side * reach * 1.15, 0.0)
			elif since >= CHARGE and mine and not endless:
				# The charge: up to them, and blows.
				var k := clampf((since - CHARGE - i * 40.0) / 620.0, 0.0, 1.0)
				f["at"] = spot.lerp(place(THEIRS_AT[i], side, reach, girth) + Vector2(side * reach * 0.24, 1.0), k)
				f["clip"] = "walk" if k < 1.0 else "strike"
				f["frame_s"] = fposmod(since + turn, 667.0) / 1000.0
			else:
				_firing(f, fposmod(since + turn, CYCLE))
			out.append(f)
	return out

## A place of the lists above, from the middle of the target. `girth`: how far the target itself reaches to the side.
static func place(spot: Vector2, side: float, reach: float, girth: float) -> Vector2:
	return Vector2(side * (girth + spot.x * reach), (spot.y * 0.55 + AHEAD) * reach)

static func _firing(f: Dictionary, t: float) -> void:
	if t >= UP and t < UP_TO:
		f["clip"] = "shoot"
		f["frame_s"] = (t - UP) / 1000.0
		f["shot"] = t - SHOT
	else:
		f["frame_s"] = t / 1000.0

## Theirs go down one by one; of ours, one or two go down and the others run.
static func _beaten(f: Dictionary, since: float, i: int, n: int, side: float, reach: float) -> void:
	var falls := i < ceili(n * (0.34 if f["ours"] else 1.0))
	var start := i * 110.0
	if falls and since >= start:
		f["clip"] = "fall"
		f["frame_s"] = (since - start) / 1000.0
		f["alpha"] = clampf(1.0 - (since - start - 900.0) / 500.0, 0.0, 1.0)
	elif not falls:
		f["clip"] = "walk"
		f["flip"] = not f["flip"]
		f["at"] += Vector2(side * reach * since / 700.0, since * 0.006)
		f["alpha"] = clampf(1.0 - (since - 1300.0) / 500.0, 0.0, 1.0)

## How much of a beaten post still stands, 1 to 0 (the server takes it off the map at once; here it falls when it is won).
static func post(since: float) -> float:
	return 1.0 - clampf((since - DECIDED) / FALLS_MS, 0.0, 1.0)

static var _sheet: Texture2D
static var _puff: Texture2D

static func _soft() -> Texture2D:
	if _puff == null:
		_puff = CampLife.puff_texture()
	return _puff

## The pieces of cover, held while a fight shows: a drawing holds no reference to its pictures.
static func _cover() -> Texture2D:
	if _sheet == null:
		_sheet = load("res://art/battle/cover.webp")
	return _sheet

## No fight shows: the pictures go.
static func release() -> void:
	_sheet = null

# --- drawing -------------------------------------------------------------------------------------------------------------------------

## The fight at `at`; `k` keeps its size on the screen, `px`: world units per px of the column's sheets.
static func draw(on: CanvasItem, at: Vector2, since: float, side: float, k: float, px: float, girth: float, ours: int, theirs: int, won: int, endless := false) -> void:
	var reach := REACH * k
	var puff := _soft()
	var sheet := _cover()
	var pieces := BattleStage.pieces()
	var c := px * SHEET / float(pieces["px"]) * 0.62
	var gone := 1.0 if endless else 1.0 - smoothstep(MarchesModel.FIGHT_MS - 500.0, MarchesModel.FIGHT_MS, since)
	var people := cast(since, side, reach, girth, ours, theirs, won, endless)
	var list := []
	for w: Array in COVER_AT:
		list.append([place(w[0], side, reach, girth).y + (1.0 if w[1] == "theirs" else -1.0), w])
	for f: Dictionary in people:
		list.append([(f["at"] as Vector2).y, f])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for it: Array in list:
		if it[1] is Array:
			var facts: Dictionary = pieces["pieces"]["boulder_tan" if it[1][1] == "ours" else "sandbags_short"]
			var r := Rect2(facts["rect"][0], facts["rect"][1], facts["rect"][2], facts["rect"][3])
			var spot: Vector2 = at + place(it[1][0], side, reach, girth)
			var seen := gone * (1.0 if endless else smoothstep(0.0, 350.0, since))
			on.draw_texture_rect(puff, Rect2(spot - Vector2(r.size.x * 0.5, r.size.x * 0.2) * c, Vector2(r.size.x, r.size.x * 0.4) * c), false, Color(0.1, 0.06, 0.03, 0.4 * seen))
			on.draw_texture_rect_region(sheet, Rect2(spot - Vector2(facts["foot"][0], facts["foot"][1]) * c, r.size * c), r, Color(1, 1, 1, seen))
		else:
			_draw_one(on, puff, at, it[1], px, gone)
	for f: Dictionary in people:
		_draw_shot(on, puff, at, f, people, k, gone)

static func _draw_one(on: CanvasItem, puff: Texture2D, at: Vector2, f: Dictionary, px: float, gone: float) -> void:
	var kind := "raider" if f["ours"] else "sentry"
	var card := FigureLibrary.card(kind, f["clip"])
	var frames: int = card["frames"]
	var frame := floori(float(f["frame_s"]) * float(card["fps"]))
	frame = mini(frame, frames - 1) if f["clip"] in ["shoot", "fall", "strike"] else posmod(frame, frames)
	var k := px * SHEET / FigureLibrary.px_of(kind)
	var cell: Vector2 = card["cell"]
	var foot: Vector2 = card["foot"]
	var spot: Vector2 = at + f["at"]
	var alpha := gone * float(f["alpha"])
	on.draw_texture_rect(puff, Rect2(spot - Vector2(26, 11) * px, Vector2(52, 22) * px), false, Color(0.1, 0.06, 0.03, 0.5 * alpha))
	# Mirrored round the feet for those who face left.
	var box := Rect2(spot - foot * k, cell * k)
	var from := Rect2(Vector2(0, frame) * cell, cell)
	if f["flip"]:
		box.position.x = spot.x - (cell.x - foot.x) * k
		on.draw_texture_rect_region(card["texture"], Rect2(box.position, Vector2(-box.size.x, box.size.y)), from, Color(1, 1, 1, alpha))
	else:
		on.draw_texture_rect_region(card["texture"], box, from, Color(1, 1, 1, alpha))

static func _draw_shot(on: CanvasItem, puff: Texture2D, at: Vector2, f: Dictionary, people: Array, k: float, gone: float) -> void:
	var since := float(f["shot"])
	if since < 0.0 or since > 480.0:
		return
	var way := -1.0 if f["flip"] else 1.0
	var muzzle: Vector2 = at + f["at"] + Vector2(way * 11.0, -13.5) * k
	var h := since / 480.0
	on.draw_texture_rect(puff, Rect2(muzzle + Vector2(way * 8.0 * h - 7.0 - 5.0 * h, -7.0 - 12.0 * h) * k, Vector2.ONE * (14.0 + 10.0 * h) * k), false, Color(0.96, 0.92, 0.84, 0.6 * (1.0 - h) * gone))
	if since > 110.0:
		return
	var foes := people.filter(func(o: Dictionary) -> bool: return o["ours"] != f["ours"] and o["clip"] != "fall")
	if not foes.is_empty():
		var to: Vector2 = at + foes[int(absf(muzzle.x + muzzle.y)) % foes.size()]["at"] + Vector2(0, -9.0) * k
		var g := since / 110.0
		on.draw_line(muzzle.lerp(to, maxf(0.0, g - 0.25)), muzzle.lerp(to, minf(1.0, g + 0.15)), Color(1.0, 0.95, 0.72, 0.9 * gone), 1.5 * k)
	BattleFx.star(on, muzzle, 5.2 * k, since, gone, Vector2(way * 6.0 * k, 0))

## The help is there: loads set down by the village, its people glad, and what was brought rising over them.
static func draw_help(on: CanvasItem, at: Vector2, since: float, stay: bool, k: float, px: float, icon: Texture2D) -> void:
	var gone := 1.0 if stay else 1.0 - smoothstep(MarchesModel.UNLOAD_MS - 500.0, MarchesModel.UNLOAD_MS, since)
	var come := smoothstep(0.0, 500.0, since)
	var puff := _soft()
	var facts: Dictionary = BattleStage.pieces()["pieces"]["crates"]
	var r := Rect2(facts["rect"][0], facts["rect"][1], facts["rect"][2], facts["rect"][3])
	var c := px * SHEET / float(BattleStage.pieces()["px"]) * 0.8
	var who := [["guard", "idle", Vector2(-34, 26), 0], ["crowd", "cheer", Vector2(-12, 34), 0], ["crowd", "cheer", Vector2(30, 32), 1], ["crowd", "cheer", Vector2(48, 20), 2]]
	if stay:
		who = [["worker", "work", Vector2(-30, 28), 0], ["guard", "idle", Vector2(44, 24), 0], ["worker", "work", Vector2(26, 34), 1]]
	else:
		var spot := at + Vector2(8, 24) * k
		on.draw_texture_rect_region(_cover(), Rect2(spot - Vector2(facts["foot"][0], facts["foot"][1]) * c, r.size * c), r, Color(1, 1, 1, come * gone))
	for i in who.size():
		var w: Array = who[i]
		if not FigureLibrary.has(w[0]):
			continue
		var spot := at + (w[2] as Vector2) * k
		on.draw_texture_rect(puff, Rect2(spot - Vector2(26, 11) * px, Vector2(52, 22) * px), false, Color(0.1, 0.06, 0.03, 0.5 * come * gone))
		on.draw_texture_rect_region(FigureLibrary.texture(w[0], w[1]), FigureLibrary.rect(w[0], w[1], spot, px), FigureLibrary.region(w[0], w[1], 5 + int(w[3]), FigureLibrary.frame_at(w[0], w[1], since, i * 3)), Color(1, 1, 1, come * gone))
	if icon != null and since < MarchesModel.UNLOAD_MS:
		for i in 3:
			var h := clampf((since - 400.0 - i * 650.0) / 1700.0, 0.0, 1.0)
			if h > 0.0 and h < 1.0:
				var side := (25.0 - 6.0 * h) * k
				on.draw_texture_rect(icon, Rect2(at + Vector2((i - 1) * 26.0 - 12.0, -18.0 - 46.0 * h) * k, Vector2.ONE * side), false, Color(1, 1, 1, sin(PI * h)))
