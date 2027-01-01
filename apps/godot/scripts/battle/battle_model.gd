class_name BattleModel
extends RefCounted
## A battle report as a fight to watch: a firefight from cover to cover, a charge, and who holds the ground at the end. Who is there
## comes from the report (BattleCast), what they do from BattleSim, and this answers what is seen at any moment. The server decided all of
## it; the same report is the same fight every time. Pure.

## Seconds from the decision to the end of the picture, and to the card with the result.
const END_S := 3.6
const CARD_S := 2.7
## How long a fallen one of theirs is seen, and the time they take to fade.
const LIE_S := 2.2
const FADE_S := 0.9

## Whether there is a fight to show (nobody was there: no fight).
static func can_show(report: Dictionary) -> bool:
	return String(report.get("result", "")) in ["victory", "defeat"] and BattleCast.count(report.get("sent")) > 0 and BattleCast.count(report.get("defenders")) > 0

## Everything the picture needs: {place, ground (BattlePlaces.key), win, seconds, fight_at, charge_at, end_at, soldiers, covers, shots, blasts, throws, smokes, blows,
## shouts (lists of BattleSim's, in the order they happen), kinds ([[troop, sent, out]]), heroes, lost, wounded, defeated, sent, faced,
## hero, foe_kind, foe_level, loot}. {} when there is nothing to show. `land`: BattlePlaces.of.
static func plan(report: Dictionary, land: Dictionary = {}) -> Dictionary:
	if not can_show(report):
		return {}
	var place := BattlePlaces.of(report, land)
	var ground := BattlePlaces.key(place, String(land.get("land", "")))
	var win := String(report["result"]) == "victory"
	var sent := BattleCast.count(report["sent"])
	var faced := BattleCast.count(report["defenders"])
	var drawn := BattleCast.sides(sent, faced)
	var how := ReportsModel.plan_of(report)
	var sim := BattleSim.new()
	sim.place = ground
	sim.ground = BattlePlaces.facts(ground)
	sim.win = win
	sim.held = bool(sim.ground.get("home", false))
	sim.tactic = String(how.get("tactic", ""))
	sim.posture = String(how.get("posture", ""))
	sim.run(BattleCast.ours(report, drawn.x) + BattleCast.theirs(report, drawn.y), String(report.get("id", "")).hash())
	for list: Array in [sim.shots, sim.blasts, sim.throws, sim.smokes, sim.blows]:
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	sim.shouts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for s: Dictionary in sim.soldiers:
		var starts := PackedFloat32Array()
		for m: Dictionary in s["moves"]:
			starts.append(m["at"])
		s["starts"] = starts
	var target: Variant = report.get("target")
	var heroes := []
	for s: Dictionary in sim.soldiers:
		if String(s["hero"]) != "":
			heroes.append(s["hero"])
	var loot: Variant = report.get("loot")
	return {
		"place": place, "ground": ground, "win": win, "raid": report.get("raid") is Dictionary, "sweep": ReportsModel.sweep_of(report), "tactic": sim.tactic, "held": sim.held,
		"fight_at": float(sim.at["fight"]), "charge_at": float(sim.at["charge"]), "end_at": float(sim.at["end"]), "seconds": float(sim.at["end"]) + END_S,
		"soldiers": sim.soldiers, "covers": sim.covers, "shots": sim.shots, "blasts": sim.blasts, "throws": sim.throws, "smokes": sim.smokes, "blows": sim.blows, "shouts": sim.shouts,
		"lost": BattleCast.count(report.get("lost")), "wounded": BattleCast.count(report.get("wounded")), "defeated": BattleCast.count(report.get("defendersKilled")), "sent": sent, "faced": faced,
		"kinds": _kinds(report), "sent_of": report["sent"], "heroes": heroes, "hero": String(heroes[0]) if not heroes.is_empty() else "", "loot": loot if loot is Dictionary else {},
		"foe_kind": String(target["kind"]) if target is Dictionary and target.get("kind") != null else "patrol", "foe_level": int(target.get("level", 0)) if target is Dictionary else 0,
	}

static func _kinds(report: Dictionary) -> Array:
	var out := []
	for id: String in report["sent"]:
		if int(report["sent"][id]) > 0:
			out.append(id)
	return out

## How many of a side still stand at `t` seconds, in troops: it goes down as its figures fall and ends on the report's own number.
## `troop`: only that kind.
static func standing(plan_: Dictionary, side: String, t: float, troop := "") -> int:
	var n := 0
	var out := 0
	for s: Dictionary in plan_["soldiers"]:
		if s["side"] == side and (troop == "" or s["troop"] == troop):
			if float(s["down"]) >= 0.0 and t >= float(s["down"]):
				out += int(s["worth"])
	if troop == "":
		n = int(plan_["sent"] if side == "ours" else plan_["faced"])
	else:
		n = int(plan_.get("sent_of", {}).get(troop, 0))
	return n - out

## How hard the ground shakes at `t`, 0 to 1.
static func shake(plan_: Dictionary, t: float) -> float:
	var most := 0.0
	for b: Dictionary in plan_["blasts"]:
		var since := t - float(b["at"])
		if since >= 0.0 and since < 0.9:
			most = maxf(most, (1.0 if b["gate"] or b.get("big", false) else 0.5) * pow(1.0 - since / 0.9, 2.0))
	return most

## Whether a gate has been blown open by `t`.
static func gate_open(plan_: Dictionary, t: float) -> bool:
	return (plan_["blasts"] as Array).any(func(b: Dictionary) -> bool: return b["gate"] and t >= float(b["at"]))

## What a soldier is doing at `t` seconds: {at, clip, seconds (into the clip), walked (units gone in this run), way (1 up the field, 5 down it), alpha}.
static func pose(plan_: Dictionary, s: Dictionary, t: float) -> Dictionary:
	var moves: Array = s["moves"]
	var i := clampi((s["starts"] as PackedFloat32Array).bsearch(t, false) - 1, 0, moves.size() - 1)
	var m: Dictionary = moves[i]
	var ours: bool = s["side"] == "ours"
	var at := BattleSim.place_in(m, t)
	var clip: String = m["clip"]
	var seconds := maxf(0.0, t - float(m["at"])) + float(m["into"])
	var way := 1 if ours else 5
	var alpha := 1.0
	var walked := 0.0
	if clip == "walk":
		walked = (m["from"] as Vector2).distance_to(at)
		way = 5 if m["back"] else 1
	if t > float(m["end"]) and i == moves.size() - 1:
		clip = "stand"
	var end_at := float(plan_["end_at"])
	if s.has("rise_at") and t >= float(s["rise_at"]):
		# The wounded get up when it is over, and go home with the others.
		var since := t - float(s["rise_at"])
		if since < BattleSim.RISE_S:
			return {"at": at, "clip": "rise", "seconds": since, "walked": 0.0, "way": 1, "alpha": 1.0}
		if plan_["win"]:
			return {"at": at, "clip": "stand", "seconds": since, "walked": 0.0, "way": 1, "alpha": 1.0}
		var gone := (since - BattleSim.RISE_S) * BattleSim.CREEP
		return {"at": at + Vector2(-0.3, 1.0) * gone, "clip": "walk", "seconds": since, "walked": gone, "way": 5, "alpha": 1.0}
	if clip == "fall" and not s["rises"]:
		# The others are not shown for long, no more than that.
		alpha = clampf(1.0 - (t - float(s["down"]) - LIE_S) / FADE_S, 0.0, 1.0)
	elif ours != bool(plan_["win"]) and clip == "walk" and t > end_at + 0.5:
		alpha = clampf((end_at + 2.4 - t) / 0.7, 0.0, 1.0)
	elif ours != bool(plan_["win"]) and t > end_at + 2.4 and clip != "fall":
		alpha = 0.0
	return {"at": at, "clip": clip, "seconds": seconds, "walked": walked, "way": way, "alpha": alpha}

## The part of a list of things that happen, in order, between `from` and `to` seconds.
static func between(list: Array, from: float, to: float) -> Array:
	return list.filter(func(e: Dictionary) -> bool: return float(e["at"]) > from and float(e["at"]) <= to)
