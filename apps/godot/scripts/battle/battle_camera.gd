class_name BattleCamera
extends RefCounted
## Where the battle picture is looked at from, moment by moment: first what is attacked, then both lines, closer as they move up, onto the
## gate as it blows, into the charge, and up to the flag. Pure.

## Screens show the picture's height whole at zoom 1. How far down the screen the middle of the view is (the names and faces are at the top).
const LOOK_Y := 0.5
## Seconds: the picture slows as the gate blows and as it is decided, this much.
const SLOW := 0.38
const SLOW_GATE_S := 0.45
const SLOW_END_S := 0.5

## [[seconds, look, zoom]] in order.
static func keys(plan: Dictionary) -> Array:
	var ground: Dictionary = BattlePlaces.facts(plan["ground"])
	var theirs := float(ground["theirs"])
	var mid := float(ground["mid"])
	var ours := float(ground["ours"])
	var x := BattlePlaces.MID_X
	var fight := float(plan["fight_at"])
	var charge := float(plan["charge_at"])
	var end := float(plan["end_at"])
	var held: bool = plan["held"]
	var front := ours if held else theirs
	var both := (theirs + ours) * 0.5
	var out := [
		[0.0, Vector2(x + (-10.0 if held else 46.0), front + (-20.0 if held else 10.0)), 1.55],
		[0.55, Vector2(x + (-6.0 if held else 40.0), front), 1.50],
		[fight - 0.1, Vector2(x, both), 1.1],
		[fight + 2.2, Vector2(x + 14.0, both - 10.0), 1.16],
		[fight + 3.6, Vector2(x - 10.0, lerpf(both, mid, 0.6)), 1.24],
		[charge - 1.4, Vector2(x + 12.0, lerpf(theirs, mid, 0.5) if not held else lerpf(mid, ours, 0.5)), 1.28],
	]
	for b: Dictionary in plan["blasts"]:
		if b["gate"]:
			out = out.filter(func(k: Array) -> bool: return float(k[0]) < float(b["at"]) - 1.6)
			out.append([float(b["at"]) - 1.5, Vector2(x, lerpf(theirs, mid, 0.5)), 1.25])
			out.append([float(b["at"]) - 0.25, (b["pos"] as Vector2) + Vector2(0, 70), 1.7])
			out.append([float(b["at"]) + 0.35, (b["pos"] as Vector2) + Vector2(0, 90), 1.62])
	var clash := front + (62.0 if not held else -62.0)
	out.append([maxf(charge + 0.9, float(out[-1][0]) + 0.5), Vector2(x + 8.0, clash), 1.5])
	out.append([maxf(end - 0.1, float(out[-1][0]) + 0.3), Vector2(x - 8.0, clash), 1.72])
	var flag: Vector2 = ground["flag"]
	if plan["win"] and not held:
		# Far enough back to see what was blown open behind the flag.
		out.append([end + 1.5, Vector2(lerpf(x, flag.x, 0.5), flag.y + 120.0), 1.05])
	elif plan["win"]:
		# Low on the picture, and the card will cover the lower part of the screen.
		out.append([end + 1.5, Vector2(lerpf(x, flag.x, 0.3), ours + 60.0), 1.6])
	else:
		out.append([end + 1.5, Vector2(x, both), 1.0])
	return out

## [look, zoom] at a time.
static func at(keys_: Array, t: float) -> Array:
	if t <= float(keys_[0][0]):
		return [keys_[0][1], keys_[0][2]]
	for i in range(1, keys_.size()):
		var b: Array = keys_[i]
		if t <= float(b[0]):
			var a: Array = keys_[i - 1]
			var k := smoothstep(0.0, 1.0, (t - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])))
			return [(a[1] as Vector2).lerp(b[1], k), lerpf(a[2], b[2], k)]
	return [keys_[-1][1], keys_[-1][2]]

## The picture's place on a screen: it always covers it, and `jolt` (-1 to 1 each way) never shows its edge.
static func view(keys_: Array, t: float, screen: Vector2, world: Vector2, jolt := Vector2.ZERO) -> Transform2D:
	var cover := maxf(screen.x / world.x, screen.y / world.y)
	var now := at(keys_, t)
	var look: Vector2 = now[0]
	look += Vector2(5.0 * sin(t * 0.9), 3.0 * sin(t * 1.3))
	# A wide screen shows less of the height as it is: it closes in less, so both lines stay in the picture.
	var tall := clampf((screen.y / cover / world.y - 0.5) / 0.4, 0.0, 1.0)
	var fit := cover * lerpf(1.0, float(now[1]), tall)
	var offset := (screen * Vector2(0.5, LOOK_Y) - look * fit + jolt).clamp(screen - world * fit, Vector2.ZERO)
	return Transform2D(0.0, Vector2.ONE * fit, 0.0, offset)

## How fast the picture runs at a time, 1 as it was fought.
static func pace(plan: Dictionary, t: float) -> float:
	for b: Dictionary in plan["blasts"]:
		if b["gate"] and t > float(b["at"]) and t < float(b["at"]) + SLOW_GATE_S:
			return SLOW
	var end := float(plan["end_at"])
	return SLOW if t > end - SLOW_END_S and t < end + 0.05 else 1.0
