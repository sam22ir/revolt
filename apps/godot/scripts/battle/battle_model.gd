class_name BattleModel
extends RefCounted
## A battle report as a short fight to watch: how many figures stand for each side, who falls and when, and who holds the ground at the end. The
## server decided all of it; this only spreads the report's numbers over a few seconds, the same way every time (seeded by the report). Pure.

const MIN_DRAWN := 3
const MAX_DRAWN := 12
## Seconds: both sides come on, the fight, the way it ends.
const COME_S := 2.0
const ROUND_S := 1.7
const END_S := 2.6
const MAX_ROUNDS := 4
## The ground the fight is on, in the units of the picture (768 x 1336, the camp's scale).
const OURS_X := Vector2(132.0, 344.0)
const THEIRS_X := Vector2(424.0, 636.0)
const FIELD_Y := Vector2(700.0, 950.0)
## Where each side comes from, and how far a figure lunges as it fights.
const OFF := 330.0

## Whether there is a fight to show (nobody was there: no fight).
static func can_show(report: Dictionary) -> bool:
	return String(report.get("result", "")) in ["victory", "defeat"] and _count(report.get("sent")) > 0 and _count(report.get("defenders")) > 0

static func _count(troops: Variant) -> int:
	var n := 0
	if troops is Dictionary:
		for id: Variant in troops:
			n += maxi(0, int(troops[id]))
	return n

## How many figures stand for `troops`: every one of a few, and more slowly after that.
static func drawn(troops: int) -> int:
	if troops <= 0:
		return 0
	return clampi(roundi(2.0 + 1.35 * log(float(troops)) / log(2.0)), mini(troops, MIN_DRAWN), mini(troops, MAX_DRAWN))

## How many of `figures` fall when `out` of `total` troops were put out of the fight. Someone falls if anyone did, and someone stands if anyone did.
static func falling(figures: int, out: int, total: int) -> int:
	if out <= 0 or total <= 0:
		return 0
	var n := clampi(roundi(float(figures) * float(out) / float(total)), 1, figures)
	return mini(n, figures - 1) if out < total and figures > 1 else n

## {win, seconds, fight_at, end_at, fighters: [{side ("ours" or "theirs"), kind, at, falls (seconds, or -1), wait}], flashes: [{at (seconds), pos}],
## lost, wounded, defeated}. {} when there is nothing to show.
static func plan(report: Dictionary) -> Dictionary:
	if not can_show(report):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = String(report.get("id", "")).hash()
	var sent := _count(report["sent"])
	var theirs := _count(report["defenders"])
	var lost := _count(report.get("lost"))
	var wounded := _count(report.get("wounded"))
	var defeated := _count(report.get("defendersKilled"))
	var rounds := clampi(int(report.get("rounds", 1)), 2, MAX_ROUNDS)
	var end_at := COME_S + ROUND_S * rounds
	var fighters := []
	for side: Array in [["ours", drawn(sent), falling(drawn(sent), lost + wounded, sent), OURS_X], ["theirs", drawn(theirs), falling(drawn(theirs), defeated, theirs), THEIRS_X]]:
		var n := int(side[1])
		var order := range(n)
		for i in range(n - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var keep: int = order[i]
			order[i] = order[j]
			order[j] = keep
		for i in n:
			# A loose crowd, not a parade: front and back by turns with room between, spread down the field.
			var span: Vector2 = side[3]
			var across := (0.2 if i % 2 == 0 else 0.78) + rng.randf_range(-0.2, 0.2)
			if side[0] == "theirs":
				across = 1.0 - across
			var at := Vector2(lerpf(span.x, span.y, across), lerpf(FIELD_Y.x, FIELD_Y.y, (i + 0.5) / n) + rng.randf_range(-10.0, 10.0))
			var rank := order.find(i)
			var falls := -1.0
			if rank < int(side[2]):
				falls = COME_S + 0.5 + (ROUND_S * rounds - 0.9) * (float(rank) + rng.randf_range(0.2, 0.8)) / float(side[2])
			fighters.append({"side": side[0], "kind": "fighter" if side[0] == "ours" else "legion", "at": at, "falls": falls, "wait": rng.randf_range(0.0, 0.45)})
	var heroes: Variant = report.get("heroes")
	if heroes is Array and not (heroes as Array).is_empty():
		fighters[0]["lead"] = true
	var flashes := []
	var t := COME_S * 0.8
	while t < end_at - 0.2:
		var ours := rng.randf() < 0.5
		flashes.append({"at": t, "pos": Vector2(rng.randf_range(OURS_X.x, OURS_X.y) if ours else rng.randf_range(THEIRS_X.x, THEIRS_X.y), rng.randf_range(FIELD_Y.x, FIELD_Y.y) - 30.0)})
		t += rng.randf_range(0.12, 0.34)
	return {
		"win": String(report["result"]) == "victory", "raid": report.get("raid") is Dictionary, "sweep": ReportsModel.sweep_of(report), "tactic": String(ReportsModel.plan_of(report).get("tactic", "")), "fight_at": COME_S, "end_at": end_at, "seconds": end_at + END_S,
		"fighters": fighters, "flashes": flashes, "lost": lost, "wounded": wounded, "defeated": defeated,
	}

## Where a fighter is at `t` seconds and what they do: {at, clip, seconds (into the clip), dir, alpha}.
static func pose(plan_: Dictionary, fighter: Dictionary, t: float) -> Dictionary:
	var ours: bool = fighter["side"] == "ours"
	var ahead := 1.0 if ours else -1.0
	var facing := 0 if ours else 4
	var at: Vector2 = fighter["at"]
	var falls := float(fighter["falls"])
	if falls >= 0.0 and t >= falls:
		# The fallen lie where they fell and fade, no more than that is shown.
		return {"at": at + Vector2(ahead * 14.0, 0), "clip": "fall", "seconds": t - falls, "dir": facing, "alpha": clampf(1.0 - (t - falls - 1.6) / 1.2, 0.0, 1.0)}
	var come := clampf((t - float(fighter["wait"])) / (COME_S - 0.45), 0.0, 1.0)
	if come < 1.0:
		return {"at": at - Vector2(ahead * OFF * (1.0 - come), 0), "clip": "walk", "seconds": t, "dir": facing, "alpha": 1.0}
	var end_at := float(plan_["end_at"])
	if t < end_at:
		# Closing in and giving ground, each in their own time.
		return {"at": at + Vector2(ahead * (22.0 + 14.0 * sin(t * 2.1 + at.y)), 0), "clip": "push", "seconds": t + at.x * 0.01, "dir": facing, "alpha": 1.0}
	var since := t - end_at
	if ours == bool(plan_["win"]):
		return {"at": at + Vector2(ahead * minf(since * 40.0, 40.0), 0), "clip": "walk" if since < 1.0 else "push", "seconds": t if since < 1.0 else 0.0, "dir": facing, "alpha": 1.0}
	# Those who lost the ground leave it.
	return {"at": at - Vector2(ahead * maxf(0.0, since - float(fighter["wait"])) * 190.0, 0), "clip": "walk", "seconds": t, "dir": 4 - facing, "alpha": clampf(2.2 - since, 0.0, 1.0)}
