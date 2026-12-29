class_name BattleModel
extends RefCounted
## A battle report as a short fight to watch: how many figures stand for each side, who leads them, who falls and when, what is thrown and
## what gives way, and who holds the ground at the end. The server decided all of it; this only spreads the report's numbers over a few
## seconds, the same way every time (seeded by the report). Pure.

const MIN_DRAWN := 3
const MAX_DRAWN := 15
## Seconds: both sides come on, the fight, the way it ends.
const COME_S := 2.0
const ROUND_S := 1.7
const END_S := 2.6
const MAX_ROUNDS := 4
## Where the two lines stand, in the units of the picture (BattlePlaces).
const OURS_X := Vector2(120.0, 338.0)
const THEIRS_X := Vector2(430.0, 648.0)
## Where each side comes from, and how far a figure lunges as it fights.
const OFF := 330.0
## The two who lead stand in front of the middle, this far apart.
const DUEL_GAP := 54.0
## How long a thrown stone flies, and when in the throw it leaves the hand.
const FLIGHT_S := 0.75
const RELEASE_S := 0.42
const THROW_S := 0.85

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
	return clampi(roundi(2.0 + 1.6 * log(float(troops)) / log(2.0)), mini(troops, MIN_DRAWN), mini(troops, MAX_DRAWN))

## How many of `figures` fall when `out` of `total` troops were put out of the fight. Someone falls if anyone did, and someone stands if anyone did.
static func falling(figures: int, out: int, total: int) -> int:
	if out <= 0 or total <= 0:
		return 0
	var n := clampi(roundi(float(figures) * float(out) / float(total)), 1, figures)
	return mini(n, figures - 1) if out < total and figures > 1 else n

## {place, win, seconds, fight_at, end_at, fighters: [{side ("ours" or "theirs"), kind, at, falls (seconds, or -1), wait, lead, throws
## (seconds, or -1)}], flashes: [{at (seconds), pos}], throws: [{at, from, to}], blasts: [{at, pos, gate}], lost, wounded, defeated, and
## the two sides' numbers}. {} when there is nothing to show. `land`: BattlePlaces.of.
static func plan(report: Dictionary, land: Dictionary = {}) -> Dictionary:
	if not can_show(report):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = String(report.get("id", "")).hash()
	var place := BattlePlaces.of(report, land)
	var ground: Dictionary = BattlePlaces.PLACES[place]
	var field: Vector2 = ground["y"]
	var win := String(report["result"]) == "victory"
	var sent := _count(report["sent"])
	var theirs := _count(report["defenders"])
	var lost := _count(report.get("lost"))
	var wounded := _count(report.get("wounded"))
	var defeated := _count(report.get("defendersKilled"))
	var rounds := clampi(int(report.get("rounds", 1)), 2, MAX_ROUNDS)
	var end_at := COME_S + ROUND_S * rounds
	var heroes: Variant = report.get("heroes")
	var hero := String(heroes[0]) if heroes is Array and not (heroes as Array).is_empty() else ""
	var fighters := []
	var throws := []
	for side: Array in [["ours", drawn(sent), falling(drawn(sent), lost + wounded, sent), OURS_X, hero != ""], ["theirs", drawn(theirs), falling(drawn(theirs), defeated, theirs), THEIRS_X, drawn(theirs) >= MIN_DRAWN]]:
		var n := int(side[1])
		var ours: bool = side[0] == "ours"
		var leads: bool = side[4] and n > 1
		var order := range(n)
		for i in range(n - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var keep: int = order[i]
			order[i] = order[j]
			order[j] = keep
		if leads:
			# Who leads falls last, if at all.
			order.erase(0)
			order.append(0)
		for i in n:
			var lead := leads and i == 0
			# A loose crowd, not a parade: front and back by turns with room between, spread down the field.
			var span: Vector2 = side[3]
			var across := (0.2 if i % 2 == 0 else 0.78) + rng.randf_range(-0.2, 0.2)
			if not ours:
				across = 1.0 - across
			var at := Vector2(lerpf(span.x, span.y, across), lerpf(field.x, field.y - 24.0, (i + 0.5) / n) + rng.randf_range(-10.0, 10.0))
			if lead:
				at = Vector2(384.0 + (-DUEL_GAP if ours else DUEL_GAP), field.y + 16.0)
			var falls := -1.0
			var rank := order.find(i)
			if rank < int(side[2]):
				falls = COME_S + 0.5 + (ROUND_S * rounds - 0.9) * (float(rank) + rng.randf_range(0.2, 0.8)) / float(side[2])
				if lead:
					falls = end_at - 0.12
			var throw := -1.0
			# Those at the back throw: stones and torches, never at the leaders.
			if not lead and n > 3 and (i % 3 == 1) and across_back(ours, across):
				throw = COME_S + rng.randf_range(0.1, ROUND_S * rounds - 1.7)
				if falls >= 0.0 and falls < throw + THROW_S + 0.1:
					throw = -1.0
			if throw >= 0.0:
				var foe := THEIRS_X if ours else OURS_X
				throws.append({"at": throw + RELEASE_S, "from": at + Vector2(12.0 if ours else -12.0, -92.0), "to": Vector2(rng.randf_range(foe.x, foe.y), rng.randf_range(field.x, field.y - 20.0)), "fire": rng.randf() < 0.5})
			fighters.append({"side": side[0], "kind": ("champion" if ours else "officer") if lead else ("fighter" if ours else "legion"), "at": at, "falls": falls, "wait": rng.randf_range(0.0, 0.45), "lead": lead, "throws": throw,
				"size": 1.12 if lead else rng.randf_range(0.95, 1.05)})
	var flashes := []
	var t := COME_S * 0.8
	while t < end_at - 0.2:
		var ours := rng.randf() < 0.5
		flashes.append({"at": t, "pos": Vector2(rng.randf_range(OURS_X.x, OURS_X.y) if ours else rng.randf_range(THEIRS_X.x, THEIRS_X.y), rng.randf_range(field.x, field.y) - 30.0)})
		t += rng.randf_range(0.12, 0.34)
	# The ground shakes now and then; what stood in the way gives way only to a victory.
	var blasts := [{"at": COME_S + 0.7, "pos": Vector2(rng.randf_range(430.0, 620.0), field.x - 4.0), "gate": false}, {"at": COME_S + ROUND_S * rounds * 0.52, "pos": Vector2(rng.randf_range(160.0, 330.0), rng.randf_range(field.x, field.x + 90.0)), "gate": false}]
	if win and ground.has("blast"):
		blasts.append({"at": end_at - 0.55, "pos": ground["blast"], "gate": bool(ground.get("gate", false))})
	var target: Variant = report.get("target")
	return {
		"place": place, "win": win, "raid": report.get("raid") is Dictionary, "sweep": ReportsModel.sweep_of(report), "tactic": String(ReportsModel.plan_of(report).get("tactic", "")), "fight_at": COME_S, "end_at": end_at, "seconds": end_at + END_S,
		"fighters": fighters, "flashes": flashes, "throws": throws, "blasts": blasts, "lost": lost, "wounded": wounded, "defeated": defeated, "sent": sent, "faced": theirs, "hero": hero,
		"foe_kind": String(target["kind"]) if target is Dictionary and target.get("kind") != null else "patrol", "foe_level": int(target.get("level", 0)) if target is Dictionary else 0,
	}

## Whether a place across a side's ground is at its back.
static func across_back(ours: bool, across: float) -> bool:
	return across < 0.5 if ours else across > 0.5

## How many of a side still stand at `t` seconds, in troops: it goes down as its figures fall and ends on the report's own number.
static func standing(plan_: Dictionary, side: String, t: float) -> int:
	var all := int(plan_["sent"] if side == "ours" else plan_["faced"])
	var out := int(plan_["lost"]) + int(plan_["wounded"]) if side == "ours" else int(plan_["defeated"])
	var falls := 0
	var fallen := 0
	for f: Dictionary in plan_["fighters"]:
		if f["side"] == side and float(f["falls"]) >= 0.0:
			falls += 1
			fallen += 1 if t >= float(f["falls"]) else 0
	if falls == 0:
		return all - (out if t >= float(plan_["end_at"]) else 0)
	return all - roundi(float(out) * fallen / falls)

## How hard the ground shakes at `t`, 0 to 1.
static func shake(plan_: Dictionary, t: float) -> float:
	var most := 0.0
	for b: Dictionary in plan_["blasts"]:
		var since := t - float(b["at"])
		if since >= 0.0 and since < 0.9:
			most = maxf(most, (1.0 if b["gate"] else 0.55) * pow(1.0 - since / 0.9, 2.0))
	return most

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
		var throw := float(fighter.get("throws", -1.0))
		if throw >= 0.0 and t >= throw and t < throw + THROW_S:
			return {"at": at, "clip": "throw", "seconds": t - throw, "dir": facing, "alpha": 1.0}
		# Closing in and giving ground, each in their own time; the two who lead circle each other close.
		var reach := 9.0 if fighter.get("lead", false) else 14.0
		return {"at": at + Vector2(ahead * ((6.0 if fighter.get("lead", false) else 22.0) + reach * sin(t * 2.1 + at.y)), 0), "clip": "push", "seconds": t + at.x * 0.01, "dir": facing, "alpha": 1.0}
	var since := t - end_at
	if ours == bool(plan_["win"]):
		if since < 1.0:
			return {"at": at + Vector2(ahead * since * 40.0, 0), "clip": "walk", "seconds": t, "dir": facing, "alpha": 1.0}
		return {"at": at + Vector2(ahead * 40.0, 0), "clip": "cheer", "seconds": since + at.y * 0.013, "dir": 7 if ours else 5, "alpha": 1.0}
	# Those who lost the ground leave it.
	return {"at": at - Vector2(ahead * maxf(0.0, since - float(fighter["wait"])) * 190.0, 0), "clip": "walk", "seconds": t, "dir": 4 - facing, "alpha": clampf(2.2 - since, 0.0, 1.0)}
