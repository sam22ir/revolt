class_name CampScenery
extends RefCounted
## What moves in the land round the camp: boats at their moorings, one that comes and goes, the old mill's sails, the birds. The painted
## ground leaves these out (tools/blender/camp_scenery.py renders them). All of it is cosmetic and worked out from the time the caller gives.

const BOB_S := 5.2
const BOB := 1.1
const ROLL := 0.014
## Seconds the mill's sails take to go round, and in the rain's wind.
const MILL_S := 15.0
## The camera looks down 30 degrees, so an upright thing shows this much of its height.
const UPRIGHT := 0.8660254
## The boat that comes and goes, by land. `way`: its course (world units); `call`: how long it lies at the end of it before it goes back the
## way it came, in seconds (none: it sails through, and the next one comes from the other side); `away`: how long until it is seen again.
const FERRY := {
	"vietnam": {"way": [Vector2(484, 1430), Vector2(481, 1345), Vector2(462, 1284), Vector2(418, 1212), Vector2(346, 1158), Vector2(258, 1112), Vector2(180, 1054), Vector2(136, 984), Vector2(131, 922)], "call": 26.0, "away": 34.0, "speed": 11.0},
	"island": {"way": [Vector2(-90, 1346), Vector2(120, 1346), Vector2(320, 1340), Vector2(480, 1322), Vector2(610, 1282), Vector2(730, 1246), Vector2(870, 1222)], "call": 0.0, "away": 48.0, "speed": 13.0},
}
## Seconds a boat takes to turn round at the end of its way.
const TURN_S := 7.0
## A flock crosses in this long at most, then the sky is empty until the next.
const FLOCK_S := 64.0
const FLOCK_SPEED := 62.0
## How high they fly over their shade, in world units on the screen.
const FLIGHT := 170.0

## How a moored boat `n` lies now: {lift (world units), roll (radians)}.
static func bob(n: int, now_ms: int) -> Dictionary:
	var t := fposmod(now_ms / 1000.0, 3600.0) / BOB_S * TAU + n * 1.9
	return {"lift": sin(t) * BOB, "roll": sin(t * 0.7 + 0.8) * ROLL}

## How far the mill's sails have turned, in radians.
static func mill_angle(now_ms: int) -> float:
	return fposmod(now_ms / 1000.0 / MILL_S, 1.0) * TAU

## What turns the picture of something round and upright, seen from above at the camera's angle, by `angle`.
static func turned(angle: float) -> Transform2D:
	return Transform2D(Vector2(1, 0), Vector2(0, UPRIGHT), Vector2.ZERO) * Transform2D(angle, Vector2.ZERO) * Transform2D(Vector2(1, 0), Vector2(0, 1.0 / UPRIGHT), Vector2.ZERO)

## The boat under way in `land` at `now_ms`: {at, heading (radians on the ground, 0 to the right, anticlockwise)}, or {} while it is away.
static func ferry(now_ms: int, land: String) -> Dictionary:
	if not FERRY.has(land):
		return {}
	var f: Dictionary = FERRY[land]
	var points: Array = f["way"]
	var long := 0.0
	for i in range(1, points.size()):
		long += (points[i] as Vector2).distance_to(points[i - 1])
	var there := long / float(f["speed"])
	var call := float(f["call"])
	var seconds := now_ms / 1000.0
	if call <= 0.0:
		var round_ := there + float(f["away"])
		var t := fposmod(seconds, round_ * 2.0)
		var back := t >= round_
		t = fposmod(t, round_)
		return {} if t >= there else _on(points, long - t * float(f["speed"]) if back else t * float(f["speed"]), back)
	var t := fposmod(seconds, there * 2.0 + call + TURN_S + float(f["away"]))
	if t < there:
		# It slows down as it comes in.
		return _on(points, long * _ease_out(t / there), false)
	t -= there
	if t < call + TURN_S:
		var lying := _on(points, long, false)
		# It swings round on the water's side before it leaves.
		lying["heading"] = float(lying["heading"]) + PI * smoothstep(0.0, 1.0, clampf((t - call) / TURN_S, 0.0, 1.0))
		return lying
	t -= call + TURN_S
	return _on(points, long * (1.0 - _ease_in(t / there)), true) if t < there else {}

static func _ease_out(t: float) -> float:
	return t if t < 0.8 else 0.8 + 0.2 * sin((t - 0.8) / 0.2 * PI * 0.5)

static func _ease_in(t: float) -> float:
	return 1.0 - _ease_out(1.0 - t)

static func _on(points: Array, distance: float, back: bool) -> Dictionary:
	# The heading is looked at over a boat's length, so it turns with the river and not at its corners.
	const LENGTH := 46.0
	var a := _at(points, distance - LENGTH * 0.5)
	var b := _at(points, distance + LENGTH * 0.5)
	var step := a - b if back else b - a
	return {"at": _at(points, distance), "heading": Vector2(step.x, -step.y * 2.0).angle()}

static func _at(points: Array, distance: float) -> Vector2:
	var left := distance
	if left < 0.0:
		return (points[0] as Vector2) + ((points[0] as Vector2) - points[1]).normalized() * -left
	for i in range(1, points.size()):
		var length := (points[i] as Vector2).distance_to(points[i - 1])
		if left <= length:
			return (points[i - 1] as Vector2).lerp(points[i], left / length)
		left -= length
	var n := points.size() - 1
	return (points[n] as Vector2) + ((points[n] as Vector2) - points[n - 1]).normalized() * left

## Which of a sheet's `count` headings shows `heading`.
static func heading_of(heading: float, count: int) -> int:
	return posmod(roundi(heading / TAU * count), count)

## The birds over the camp at `now_ms`: [{at (their shade on the ground), way, phase}], none at night or in the rain.
static func birds(now_ms: int, land: String, night := 0.0, rain := 0.0) -> Array:
	if night > 0.35 or rain > 0.1:
		return []
	var n := floori(now_ms / 1000.0 / FLOCK_S)
	var salt := land.hash() % 9973
	if GroundMath.hash01(n, salt, 921) < 0.25:
		return []
	var t := fposmod(now_ms / 1000.0, FLOCK_S)
	var right := GroundMath.hash01(n, salt, 922) < 0.5
	var from := Vector2(-70.0 if right else CampLayout.WORLD.x + 70.0, lerpf(280.0, 1250.0, GroundMath.hash01(n, salt, 923)))
	var heading := Vector2(1.0 if right else -1.0, lerpf(-0.34, 0.34, GroundMath.hash01(n, salt, 924))).normalized()
	var out := []
	for i in 3 + int(GroundMath.hash01(n, salt, 925) * 4.0):
		# A loose arrow: each a little behind and to one side of the one before.
		var rank := (i + 1) / 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var back := heading * -26.0 * rank + heading.orthogonal() * side * 17.0 * rank
		var sway := Vector2(sin(t * 0.9 + i * 1.7) * 3.0, cos(t * 0.7 + i * 2.3) * 2.0)
		var at := from + heading * FLOCK_SPEED * t + back + sway
		if at.x > -60.0 and at.x < CampLayout.WORLD.x + 60.0:
			out.append({"at": at, "way": CampLife.way(heading), "phase": GroundMath.hash01(n, i, 926)})
	return out
