class_name ModernTraffic
extends RefCounted
## The modern town's traffic: tanks and trucks driving down the roads of the ground picture and out of the gate, as many as the
## player owns (a flatbed hauler is always there: the base's own logistics). Cosmetic and a pure function of a CampSummary and the
## time, like CampCast: nothing ticks, and a clock that steps back only moves them back.
## The vehicle pictures face the viewer's right (down and right on the roads); a mirrored one faces down and left. There is no picture
## of the back of one, so every route only goes down the screen and a vehicle fades in at its start and out at its end, then waits.

const ART := "res://art/camp_modern/vehicles/"
## Where each kind's feet are in its picture: the middle of the wheels or tracks, a bit above the bottom edge.
const FOOT_Y := 0.72
## World units per picture px: the vehicles are drawn a little larger than true to the roads, so a phone shows them.
const SCALE := 0.4
const KINDS: Array[String] = ["tank", "truck", "hauler", "flatbed"]
## World units a second.
const SPEED := {"tank": 12.0, "truck": 16.0, "hauler": 15.0, "flatbed": 17.0}
## A vehicle fades over this many world units at each end of its route.
const FADE := 30.0
## Seconds a vehicle is out of sight before it starts again.
const PAUSE_S := 9.0
const MAX_VEHICLES := 6
## Troops owned for one more vehicle of their kind to show: 1 to 49 show one, 50 to 199 two, 200 or more three.
const PER_STEP: Array[int] = [1, 50, 200]
## Routes along the painted roads, in world units of the town picture. Every step goes down the screen.
const ROUTES := {
	# From the north-west road down to the checkpoint and out of the gate and along the road outside.
	"gate": [Vector2(275, 237), Vector2(365, 306), Vector2(425, 362), Vector2(490, 392), Vector2(520, 410), Vector2(545, 445), Vector2(550, 495), Vector2(505, 512), Vector2(452, 525), Vector2(400, 562), Vector2(345, 600)],
	# From the roundabout down the long road to the east.
	"east": [Vector2(485, 262), Vector2(565, 312), Vector2(640, 360), Vector2(700, 390), Vector2(755, 420)],
	# From the roundabout down the road to the west.
	"west": [Vector2(425, 250), Vector2(350, 277), Vector2(300, 297)],
}
const ROUTE_ORDER: Array[String] = ["gate", "east", "gate", "west", "gate", "east"]

## The vehicle kinds the player's troops call for, flatbed first, at most MAX_VEHICLES. `troops` is troop id -> count.
static func fleet(troops: Dictionary) -> Array[String]:
	var out: Array[String] = ["flatbed"]
	for i in _steps(int(troops.get("tank", 0))):
		out.append("tank")
	for i in _steps(int(troops.get("truck", 0))):
		out.append("truck" if i % 2 == 0 else "hauler")
	return out.slice(0, MAX_VEHICLES)

static func _steps(count: int) -> int:
	var n := 0
	for need in PER_STEP:
		if count >= need:
			n += 1
	return n

static func length(points: Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += (points[i] as Vector2).distance_to(points[i - 1])
	return total

## Where a vehicle is `distance` world units along `points`: {at, flip}. `flip` is true when it faces down and left. A step that
## is nearly straight down keeps the facing of the one before.
static func pose(points: Array, distance: float) -> Dictionary:
	var left := clampf(distance, 0.0, length(points))
	var flip := false
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		if absf(b.x - a.x) > 4.0:
			flip = b.x < a.x
		var l := a.distance_to(b)
		if left <= l:
			return {"at": a.lerp(b, left / l), "flip": flip}
		left -= l
	return {"at": points[points.size() - 1], "flip": flip}

## 0 to 1: how much of a vehicle shows `distance` along a route of `total` units.
static func alpha(distance: float, total: float) -> float:
	return clampf(minf(distance, total - distance) / FADE, 0.0, 1.0)

## Everyone on the road at `now_ms`, as {id, kind, at, flip, alpha, vehicle}.
static func figures(now_ms: int, summary: Dictionary) -> Array:
	var out := []
	var kinds := fleet(summary.get("troops", {}))
	for i in kinds.size():
		var route: Array = ROUTES[ROUTE_ORDER[i]]
		var total := length(route)
		var speed: float = SPEED[kinds[i]]
		var travel := total / speed
		var period := travel + PAUSE_S + float(i % 3) * 4.0
		var t := fposmod(now_ms / 1000.0 + float(i) * period / kinds.size() + float(i) * 5.0, period)
		if t >= travel:
			continue
		var d := t * speed
		var p := pose(route, d)
		out.append({"id": "car%d" % i, "kind": kinds[i], "at": p["at"], "flip": p["flip"], "alpha": alpha(d, total), "vehicle": true, "dir": 0, "frame": 0})
	return out

static var _pictures := {}

static func picture(kind: String) -> Texture2D:
	if not _pictures.has(kind):
		_pictures[kind] = load(ART + kind + ".webp")
	return _pictures[kind]

## Where a vehicle's picture goes: its feet at `at`, mirrored when `flip`.
static func rect(kind: String, at: Vector2, flip: bool) -> Rect2:
	var size := picture(kind).get_size() * SCALE
	var top_left := at - Vector2(size.x * 0.5, size.y * FOOT_Y)
	if flip:
		return Rect2(top_left + Vector2(size.x, 0.0), Vector2(-size.x, size.y))
	return Rect2(top_left, size)
