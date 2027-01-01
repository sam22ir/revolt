class_name BattleFx
extends RefCounted
## The fire, smoke, dust and flying earth of the battle picture, each drawn from how long ago it began. Everything is given in the
## picture's units and lit by the light it is given. No wound is drawn: a hit is a puff of dust.

const DUST := Color(0.86, 0.74, 0.56)
const FIRE := Color(1.0, 0.62, 0.22)
const SMOKE := Color(0.90, 0.87, 0.80)
const SOOT := Color(0.30, 0.25, 0.22)
const INK := Color("2a1a10")
## Seconds a shot's flash, its streak across the field, its smoke and where it strikes are seen.
const FLASH_S := 0.09
const STREAK_S := 0.13
const WISP_S := 1.1
const STRIKE_S := 0.55
const BLAST_S := 3.2
const SCREEN_S := 4.2

static func soft(on: CanvasItem, puff: Texture2D, at: Vector2, size: Vector2, color: Color) -> void:
	on.draw_texture_rect(puff, Rect2(at - size * 0.5, size), false, color)

static func cloud(on: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	on.draw_texture_rect(Puffs.cloud(), Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, color)

## A ragged star, hot in the middle. `way`: it is drawn out along it.
static func star(on: CanvasItem, at: Vector2, r: float, turn: float, fade: float, way := Vector2.ZERO) -> void:
	for part: Array in [[1.16, INK], [1.0, Color("e8862c")], [0.7, Color(1.0, 0.86, 0.45)], [0.4, Color(1.0, 1.0, 0.93)]]:
		var points := PackedVector2Array()
		for i in 14:
			var d := Vector2.from_angle(turn + TAU * i / 14.0)
			var long := 1.0 + 0.3 * sin(i * 2.7 + turn) if i % 2 == 0 else 0.44
			points.append(at + d * r * float(part[0]) * long + way * maxf(0.0, d.dot(way.normalized()) if way != Vector2.ZERO else 0.0) * float(part[0]))
		on.draw_colored_polygon(points, Color(part[1], fade * (0.55 if part[1] == INK else 1.0)))

## A shot: the flash at the muzzle, the streak to where it goes and the smoke that stays.
static func shot(on: CanvasItem, puff: Texture2D, s: Dictionary, since: float, size: float, light: Color) -> void:
	if since < 0.0 or since > WISP_S:
		return
	var from: Vector2 = s["from"]
	var to: Vector2 = s["to"]
	var way := (to - from).normalized()
	if since < WISP_S:
		var k := since / WISP_S
		for i in 2:
			soft(on, puff, from + way * (10.0 + 26.0 * k + 10.0 * i) * size + Vector2(6.0 * k, -26.0 * k), Vector2.ONE * (16.0 + 42.0 * k + 8.0 * i) * size, Color(SMOKE * light, 0.55 * pow(1.0 - k, 1.5)))
	if since < STREAK_S:
		var k := since / STREAK_S
		var head := from.lerp(to, minf(1.0, k * 1.15 + 0.12))
		var tail := from.lerp(to, maxf(0.0, k * 1.15 - 0.22))
		var side := Vector2(-way.y, way.x)
		on.draw_polygon(PackedVector2Array([tail, head + side * 1.9, head + way * 3.0, head - side * 1.9]), PackedColorArray([Color(1.0, 0.9, 0.6, 0.0), Color(1.0, 0.95, 0.75, 0.95), Color.WHITE, Color(1.0, 0.95, 0.75, 0.95)]))
	if since < FLASH_S:
		star(on, from + way * 4.0 * size, 9.5 * size, float(s["at"]) * 9.0, 1.0 - 0.5 * since / FLASH_S, way * 17.0 * size)

## Where a shot strikes: splinters from cover, a spurt of earth, or the puff of a hit.
static func strike(on: CanvasItem, puff: Texture2D, s: Dictionary, since: float, size: float, stone: Color, light: Color) -> void:
	if since < 0.0 or since > STRIKE_S:
		return
	var k := since / STRIKE_S
	var to: Vector2 = s["to"]
	var seed_ := int(float(s["at"]) * 977.0)
	match String(s["what"]):
		"hit":
			if since < 0.1:
				star(on, to, 15.0 * size, float(s["at"]) * 7.0, 1.0 - since / 0.1)
			for i in 5:
				var d := Vector2.from_angle(TAU * i / 5.0 + seed_)
				soft(on, puff, to + d * (6.0 + 24.0 * k) * size, Vector2.ONE * (18.0 + 26.0 * k) * size, Color(DUST.lightened(0.3) * light, 0.7 * (1.0 - k)))
		"chip":
			soft(on, puff, to + Vector2(0, -12.0 * k), Vector2.ONE * (16.0 + 34.0 * k) * size, Color(stone.lightened(0.35) * light, 0.75 * (1.0 - k)))
			if since < 0.06:
				star(on, to, 6.5 * size, float(seed_), 1.0)
			for i in 5:
				var h := GroundMath.hash01(i, seed_, 61)
				var v := Vector2((GroundMath.hash01(i, seed_, 62) - 0.5) * 190.0, -90.0 - 110.0 * h)
				var p := to + (v * since + Vector2(0, 520.0 * since * since)) * size
				var r := (1.8 + 2.4 * h) * size
				on.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, -r), p + Vector2(r * 1.2, 0), p + Vector2(0, r)]), Color(stone.darkened(0.25) * light, 1.0 - k))
		_:
			for i in 3:
				soft(on, puff, to + Vector2((i - 1) * 7.0 * k, -(10.0 + 15.0 * i) * minf(1.0, k * 2.2)) * size, Vector2(11.0 + 20.0 * k, 14.0 + 24.0 * k) * size, Color(DUST * light, 0.72 * (1.0 - k)))

## A blow of hand to hand.
static func blow(on: CanvasItem, b: Dictionary, since: float, size: float) -> void:
	if since >= 0.0 and since < 0.14:
		star(on, b["pos"], (11.0 + 40.0 * since) * size, float(b["at"]) * 11.0, 1.0 - since / 0.14)

## Smoke thrown to hide behind: it swells, hangs and thins.
static func screen(on: CanvasItem, s: Dictionary, since: float, light: Color) -> void:
	if since < 0.0 or since > SCREEN_S:
		return
	var k := since / SCREEN_S
	for i in 5:
		var h := GroundMath.hash01(i, int(float(s["at"]) * 50.0), 63)
		var d := Vector2.from_angle(TAU * i / 5.0) * Vector2(1.0, 0.5) * 34.0 * (1.0 - exp(-since * 3.0))
		cloud(on, (s["pos"] as Vector2) + d + Vector2(14.0 * since, -22.0 * k - 16.0 * h), (34.0 + 82.0 * (1.0 - exp(-since * 2.4))) * (0.8 + 0.4 * h), Color(SMOKE * light, 0.72 * smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.55, 1.0, k))))

## Where a thrown thing is, 0 to 1 along its way.
static func flight(s: Dictionary, f: float) -> Vector2:
	var from: Vector2 = s["from"]
	var to: Vector2 = s["to"]
	return from.lerp(to, f) - Vector2(0.0, 4.0 * f * (1.0 - f) * clampf(from.distance_to(to) * 0.34, 60.0, 150.0))

## A lit bundle on its way: it turns over and leaves sparks.
static func bundle(on: CanvasItem, puff: Texture2D, s: Dictionary, since: float, light: Color) -> void:
	var f := since / BattleSim.FLIGHT_S
	if f < 0.0 or f > 1.0:
		return
	for i in 6:
		var g := f - i * 0.03
		if g > 0.0:
			soft(on, puff, flight(s, g), Vector2.ONE * (15.0 - i * 1.5), Color(FIRE.lerp(SOOT, i / 6.0), 0.7 - 0.1 * i))
	var at := flight(s, f)
	var turn := Vector2.from_angle(f * 15.0) * 7.0
	on.draw_line(at - turn, at + turn, INK, 7.0, true)
	on.draw_line(at - turn * 0.85, at + turn * 0.85, Color("9a7648") * light, 4.2, true)
	on.draw_circle(at + turn * 1.25, 2.6, Color(1.0, 0.95, 0.7))

## The black mark a blast leaves on the ground.
static func scorch(on: CanvasItem, puff: Texture2D, b: Dictionary, since: float) -> void:
	if since >= 0.0:
		var k := 2.0 if b["gate"] else (1.3 if b.get("big", false) else 0.8)
		soft(on, puff, b["pos"], Vector2(150, 70) * k, Color(0.10, 0.06, 0.04, 0.75 * minf(1.0, since * 6.0)))

## Fire inside, smoke round it and up, earth flying out, a ring of dust along the ground.
static func blast(on: CanvasItem, puff: Texture2D, b: Dictionary, since: float, light: Color) -> void:
	if since < 0.0 or since > BLAST_S:
		return
	var at: Vector2 = b["pos"]
	var k := 1.7 if b["gate"] else (1.25 if b.get("big", false) else 0.72)
	if since < 0.5:
		var r := (30.0 + 250.0 * since) * k
		for i in 16:
			var d := Vector2.from_angle(TAU * i / 16.0) * Vector2(1.0, 0.42)
			soft(on, puff, at + d * r, Vector2(46, 30) * k * (0.7 + since), Color(DUST.lightened(0.2) * light, 0.6 * (1.0 - since / 0.5)))
	if since < 0.26:
		star(on, at - Vector2(0, 26 * k), 92.0 * k * (0.5 + since * 3.0), float(b["at"]) * 3.0, 1.0 - since / 0.26)
	for i in 11:
		var h := GroundMath.hash01(i, 7, 83)
		var a := TAU * i / 11.0
		var out := Vector2(cos(a) * 1.1, sin(a) * 0.5 - 0.5) * (30.0 + 74.0 * (1.0 - exp(-since * 4.0))) * k * (0.6 + 0.5 * h)
		var life := clampf(1.0 - since / (1.7 + 1.4 * h), 0.0, 1.0)
		var hot := clampf(1.0 - since * 2.6, 0.0, 1.0)
		cloud(on, at + out - Vector2(0, 62.0 * since * (0.5 + h)), (52.0 + 74.0 * minf(1.0, since * 1.6)) * k, Color((SOOT * light).lerp(FIRE, hot), 0.85 * life))
	if since > 0.07 and since < 1.1:
		for i in 15:
			var h := GroundMath.hash01(i, 9, 84)
			var v := Vector2((GroundMath.hash01(i, 8, 85) - 0.5) * 420.0, -250.0 - 230.0 * h) * k * 0.8
			var p := at + v * since + Vector2(0, 620.0 * since * since)
			on.draw_circle(p, (3.0 + 4.0 * h) * k * 0.8, Color(Color("4a3a2c") * light, 1.0 - since / 1.1))

## The dark hole where a gate was, and its timbers on the ground.
static func hole(on: CanvasItem, at: Vector2, k: float, since: float, light: Color) -> void:
	if since < 0.0:
		return
	var dark := Color(0.07, 0.04, 0.03, minf(1.0, since * 8.0))
	var edge := PackedVector2Array()
	for p: Array in [[-52, 6], [-56, -34], [-44, -78], [-22, -104], [0, -112], [26, -102], [46, -76], [54, -36], [50, 8], [20, 14], [-16, 12]]:
		edge.append(at + Vector2(p[0], p[1]) * k)
	on.draw_colored_polygon(edge, dark)
	for i in 9:
		var h := GroundMath.hash01(i, 3, 81)
		var q := at + Vector2((GroundMath.hash01(i, 1, 82) - 0.5) * 170.0, 10.0 + h * 26.0)
		on.draw_colored_polygon(PackedVector2Array([q + Vector2(-9 - 6 * h, 4), q + Vector2(-4, -8 - 5 * h), q + Vector2(8, -6), q + Vector2(12, 5)]), Color(Color("5a4636") * light, dark.a))

## The rifle someone let go of, falling and then lying beside them.
static func dropped(on: CanvasItem, at: Vector2, since: float, ours: bool, size: float, color: Color) -> void:
	var f := clampf(since / 0.38, 0.0, 1.0)
	var way := 1.0 if ours else -1.0
	var p := at + Vector2(way * 30.0 * f, -44.0 * (1.0 - f) * (1.0 + 0.6 * f) + 8.0) * size
	var d := Vector2.from_angle(lerpf(-1.1, 0.16 * way, f)) * Vector2(1.0, 0.8) * 19.0 * size
	on.draw_line(p - d, p + d, Color(INK, color.a), 4.4 * size, true)
	on.draw_line(p - d * 0.94, p + d * 0.1, Color(Color("7a5236") * color, color.a), 2.7 * size, true)
	on.draw_line(p + d * 0.1, p + d * 0.95, Color(Color("5a524c") * color, color.a), 1.5 * size, true)

## What drifts over a ground.
static func air(on: CanvasItem, puff: Texture2D, what: String, world: Vector2, t: float, light: Color) -> void:
	for i in 26:
		var h := GroundMath.hash01(i, 1, 91)
		var g := GroundMath.hash01(i, 2, 92)
		match what:
			"embers":
				var f := fposmod(t * (0.10 + 0.10 * h) + g, 1.0)
				on.draw_circle(Vector2(world.x * h + sin(t + i) * 26.0, world.y * (0.95 - 0.95 * f)), 1.8 + 2.2 * g, Color(1.0, 0.55 + 0.2 * g, 0.2, 0.9 * sin(PI * f)))
			"leaves":
				if i < 15:
					var f := fposmod(t * (0.09 + 0.06 * h) + g, 1.0)
					var p := Vector2(fposmod(world.x * h + 90.0 * f + 30.0 * sin(t * 1.6 + i), world.x), world.y * f)
					var turn := t * 2.0 + i
					var d := Vector2.from_angle(turn) * 7.0
					var e := Vector2(-d.y, d.x) * (0.45 * absf(sin(turn * 1.3)) + 0.12)
					on.draw_colored_polygon(PackedVector2Array([p - d, p + e, p + d, p - e]), Color(Color("8fae4a").lerp(Color("c98a3a"), g) * light, 0.9))
			"sand":
				var f := fposmod(t * (0.5 + 0.35 * h) + g, 1.0)
				var p := Vector2(world.x * (1.2 * f - 0.1), world.y * (0.2 + 0.75 * h) + 14.0 * sin(t * 2.0 + i))
				on.draw_line(p, p + Vector2(46.0 + 40.0 * g, 5.0), Color(1.0, 0.92, 0.74, 0.34 * sin(PI * f)), 2.4)
			_:
				if i < 8:
					var f := fposmod(t * 0.05 * (1.0 + h) + g, 1.0)
					soft(on, puff, Vector2(world.x * (1.3 * f - 0.15), world.y * (0.45 + 0.4 * h)), Vector2.ONE * (200.0 + 120.0 * g), Color(DUST * light, 0.10 * sin(PI * f)))
