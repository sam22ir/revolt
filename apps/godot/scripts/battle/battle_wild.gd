class_name BattleWild
extends RefCounted
## What lives on a battleground: its trees and grass, which bend in the wind and away from a blast, and the birds that leave the treetops at
## the first shot. Each tree is a picture of its own (art/battle/stock, by tools/blender/battle_stock.py), so the fighters pass behind it;
## the shade it throws is in the ground. Drawn from the seconds of the fight, like everything in it.

const STOCK := "res://data/battle-stock.json"
const SHEET := "res://art/battle/stock%s.webp"
## How many pieces a tree bends in.
const BENDS := 4
## Seconds a blast's wind is felt, and how far off.
const GUST_S := 1.5
const GUST_R := 420.0
const BIRDS := 7
const BIRDS_S := 3.4

static var _stock: Dictionary = {}

static func stock(land: String) -> Dictionary:
	if _stock.is_empty():
		_stock = JSON.parse_string(FileAccess.get_file_as_string(STOCK))
	return _stock[land if land != "" else LandLook.FIRST]

static func sheet_path(land: String) -> String:
	return SHEET % ("_" + land if land != "" else "")

## The tuft drawn for one of the three kinds of grass: dry straw where there is only sand.
static func tuft(which: int, air: String) -> String:
	return "tuft2" if air == "embers" or (air == "sand" and which != 1) else ("straw1" if air == "sand" else "tuft%d" % which)

## How far its top is pushed to the side, as a share of its height: the wind, and every blast that went off near it.
static func lean(plan: Dictionary, at: Vector2, t: float, give: float) -> float:
	var phase := at.x * 0.011 + at.y * 0.006
	var gust := 0.55 + 0.45 * sin(t * 0.5 - at.x * 0.004)
	var out := (0.014 + 0.020 * gust) * sin(t * 1.5 - phase) + 0.008 * sin(t * 3.7 - phase * 2.3)
	for b: Dictionary in plan["blasts"]:
		var since := t - float(b["at"])
		if since < 0.0 or since > GUST_S:
			continue
		var from := at - (b["pos"] as Vector2)
		var near := 1.0 - clampf(from.length() / (GUST_R * (1.5 if b["gate"] or b.get("big", false) else 1.0)), 0.0, 1.0)
		var way := 1.0 if from.x >= 0.0 else -1.0
		out += way * near * 0.20 * exp(-since * 2.6) * cos(since * 9.0) * minf(1.0, since * 14.0)
	return out * give

## One that grows, its foot at `at`, its top pushed `push` of its height to the side.
static func draw(on: CanvasItem, sheet: Texture2D, facts: Dictionary, px: float, at: Vector2, size: float, push: float, light: Color, bends := BENDS) -> void:
	var r: Array = facts["rect"]
	var foot := Vector2(facts["foot"][0], facts["foot"][1])
	var k := size / px
	var whole := sheet.get_size()
	var high := foot.y
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in bends + 1:
		var y := float(r[3]) * i / bends
		# The foot stays; the higher, the further it gives.
		var up := clampf((high - y) / high, 0.0, 1.0)
		var x := push * high * up * up
		for side: float in [0.0, float(r[2])]:
			points.append(at + Vector2(side - foot.x + x, y - foot.y) * k)
			uvs.append(Vector2(float(r[0]) + side, float(r[1]) + y) / whole)
	var colors := PackedColorArray([light, light, light, light])
	for i in bends:
		var a := i * 2
		on.draw_primitive(PackedVector2Array([points[a], points[a + 1], points[a + 3], points[a + 2]]), colors, PackedVector2Array([uvs[a], uvs[a + 1], uvs[a + 3], uvs[a + 2]]), sheet)

## The birds in the far trees, up and away at the first shot.
static func birds(on: CanvasItem, plan: Dictionary, ground: Dictionary, t: float, light: Color) -> void:
	var shots: Array = plan["shots"]
	var first := float(plan["fight_at"]) if shots.is_empty() else float(shots[0]["at"])
	var trees: Array = (ground["trees"] as Array).filter(func(g: Array) -> bool: return (g[1] as Vector2).y < 640.0 and (g[1] as Vector2).x > 60.0 and (g[1] as Vector2).x < 708.0)
	if trees.is_empty() or t < first or t > first + BIRDS_S + 0.5:
		return
	for i in BIRDS:
		var h := GroundMath.hash01(i, 3, 41)
		var g := GroundMath.hash01(i, 4, 42)
		var since := t - first - 0.05 - 0.35 * h
		if since < 0.0 or since > BIRDS_S:
			continue
		var tree: Array = trees[i * 5 % trees.size()]
		var way := 1.0 if (i + int(shots.size())) % 3 != 0 else -1.0
		var at := (tree[1] as Vector2) + Vector2(20.0 * (g - 0.5), -150.0 * float(tree[2])) + Vector2(way * (70.0 + 80.0 * g) * since, -(84.0 + 60.0 * h) * since - 10.0 * sin(since * 3.0 + i))
		var beat := sin(since * 21.0 + i * 1.7)
		var w := 8.5 + 3.0 * h
		var col := Color(Color("2c2622") * light, clampf((BIRDS_S - since) * 2.0, 0.0, 1.0))
		for side: float in [-1.0, 1.0]:
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -1.5), at + Vector2(side * w * 0.55, -1.0 - beat * w * 0.5), at + Vector2(side * w * 1.15, beat * w * 0.35), at + Vector2(side * w * 0.5, 2.0 - beat * w * 0.28), at + Vector2(0, 2.5)]), col)
