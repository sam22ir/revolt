class_name DangerModel
extends RefCounted
## How dangerous a target is for the fighters at home now, at a glance: the ring round it on the map and the "you and them" bar on its card.
## An estimate from the numbers, the heroes at home and the plan that suits the target; the watchtower's forecast, from the server, is the
## exact word before a march leaves. Pure.

## Behind its cover a target holds out against 1.18 times its number (battleOdds in the rules, at every level; golden cases in
## data/display-fixtures.json).
const COVER := 1.18
const EASY := 1.15
const EVEN := 0.97
const COLORS := {"easy": Color("7fb245"), "even": Color("f0b43c"), "hard": Color("e0452c")}

## What one fighter is worth with the best three heroes at home, by plan: {tactic: factor}. Worked out once per change of the base.
static func strength(state: Dictionary, background: String) -> Dictionary:
	var out := {}
	for tactic: String in TacticModel.ids():
		out[tactic] = _best(state, background, tactic)["worth"]
	return out

## The heroes at home that suit `tactic` best, as a march takes them ({lead, deputies}), or null with none.
static func best_heroes(state: Dictionary, background: String, tactic: String) -> Variant:
	var picks: Array = _best(state, background, tactic)["picks"]
	return null if picks.is_empty() else {"lead": picks[0], "deputies": picks.slice(1)}

static func _best(state: Dictionary, background: String, tactic: String) -> Dictionary:
	var picks: Array = []
	var best := 1.0
	for i in 3:
		var add := ""
		for id: String in MarchModel.available_heroes(state, background):
			if picks.has(id):
				continue
			var worth := _worth(MarchModel.hero_bonus(state, {"lead": (picks + [id])[0], "deputies": (picks + [id]).slice(1)}, tactic))
			if worth > best:
				best = worth
				add = id
		if add == "":
			break
		picks.append(add)
	return {"worth": best, "picks": picks}

static func _worth(bonus: Dictionary) -> float:
	return sqrt((1.0 + float(bonus["attack"]) / 100.0) / maxf(0.2, 1.0 - float(bonus["defense"]) / 100.0))

## {"tone" ("easy", "even" or "hard"), "home", "them", "needed", "share" (0 to 1: how much of the bar is the player's)} for a target, or {}
## for one nobody can go at alone (a region's fortress) or without defenders. `worth` is from `strength`.
## `home` is the fighters by kind, or a plain number of mountain fighters.
static func of(npc: Dictionary, home: Variant, worth: Dictionary) -> Dictionary:
	var level := int(npc["level"])
	var def: Variant = TileModel.npc_def(level)
	if def == null or LadderModel.is_fort(level) or Loc.era_id == "modern":
		return {}
	var them := int(def["defenders"].get("infantry", 0))
	if them <= 0:
		return {}
	var stands := TacticModel.posture(String(npc["id"]), String(npc["kind"]))
	var tactic := TacticModel.best(stands)
	var needed := needed_for(them, TacticModel.match_of(tactic, stands), float(worth.get(tactic, 1.0)))
	var troops: Dictionary = home if home is Dictionary else {"infantry": home}
	var count := KindModel.count(troops)
	var force := KindModel.force(troops, stands)
	var share := force / float(needed)
	# In heads of the kinds at home: a scout is worth more on the road than behind walls.
	if force > 0.0:
		needed = ceili(needed * count / force)
	return {
		"tone": "easy" if share >= EASY else ("even" if share >= EVEN else "hard"),
		"home": count, "them": them, "needed": needed, "share": clampf(share / (1.0 + share), 0.04, 0.96), "tactic": tactic, "posture": stands,
	}

static func needed_for(them: int, found: String, worth := 1.0) -> int:
	var e: Dictionary = Balance.data()["tactics"]["effect"][found]
	return ceili(float(them) * COVER / (sqrt(float(e["attack"]) / float(e["damageTaken"])) * worth) + (1.0 if them < 40 else 0.0))
