class_name HeroesModel
extends RefCounted
## What the Heroes screen shows: the background's heroes with their level, shards and why Level up is off, as `heroCards` in
## apps/client/src/state/hero-view.ts decides it (golden cases in data/heroes-fixtures.json). The tables come from the exported
## balance data (`heroes`, `heroesByBackground`, `heroProgression`), nothing is copied here. The server decides every change.

static func progression() -> Dictionary:
	return Balance.data()["heroProgression"]

## The hero ids of `background` ("" means the default one), in table order.
static func hero_ids(background: String) -> Array:
	var data := Balance.data()
	var key := background if data["heroesByBackground"].has(background) else String(data["defaultBackground"])
	return data["heroesByBackground"][key]

## Highest level the hero hall allows at `hall_level`.
static func level_cap(hall_level: int) -> int:
	var p := progression()
	return mini(int(p["maxLevel"]), hall_level * int(p["levelsPerHallLevel"]))

## Shards to go from `level` to the next, or -1 at the top level.
static func shards_to_next(level: int) -> int:
	var p := progression()
	var rows: Array = p["shardsPerLevel"]
	if level >= int(p["maxLevel"]) or level < 1 or level > rows.size():
		return -1
	return int(rows[level - 1])

## "" when Level up is allowed, else the reason, in the rules' order (`levelUpHero`): max_level, hall_cap, not_enough_shards.
## Only meaningful for an owned hero.
static func level_block(entry: Dictionary, hall_level: int) -> String:
	var need := shards_to_next(int(entry["level"]))
	if need < 0:
		return "max_level"
	if int(entry["level"]) >= level_cap(hall_level):
		return "hall_cap"
	if int(entry["shards"]) < need:
		return "not_enough_shards"
	return ""

## Heroes out on a march (lead or deputy of any march that carries heroes).
static func busy_ids(marches: Array) -> Dictionary:
	var busy := {}
	for m: Variant in marches:
		if m is Dictionary and m.get("heroes") is Dictionary:
			busy[String(m["heroes"]["lead"])] = true
			for d: Variant in m["heroes"].get("deputies", []):
				busy[String(d)] = true
	return busy

## The cards, owned first and then the rest, each group in table order. Each is
## {id, def, owned (the entry or null), busy, level_up ("" or a reason), next_shards (-1 at the top or when not owned), cap}.
static func cards(state: Dictionary, background: String) -> Array:
	var owned: Dictionary = state.get("heroes", {}).get("owned", {})
	var hall := int(state.get("levels", {}).get("hero_hall", 1))
	var busy := busy_ids(state.get("marches", []))
	var mine: Array = []
	var rest: Array = []
	for id: String in hero_ids(background):
		var entry: Variant = owned.get(id)
		var card := {
			"id": id, "def": Balance.data()["heroes"][id], "owned": entry, "busy": busy.has(id),
			"level_up": level_block(entry, hall) if entry is Dictionary else "",
			"next_shards": shards_to_next(int(entry["level"])) if entry is Dictionary else -1,
			"cap": level_cap(hall),
		}
		(mine if entry is Dictionary else rest).append(card)
	return mine + rest

## A skill's value in whole percent at `level`, as the card shows it: round(value x (1 + step x (level - 1)) x 100).
static func skill_pct(value: float, level: int) -> int:
	return roundi(value * (1.0 + float(progression()["levelEffectStep"]) * float(level - 1)) * 100.0)

## The skill lines of a card: [{slot ("command"|"passive"), id, stat, pct}], the command skill first.
static func skill_lines(card: Dictionary) -> Array:
	var level := int(card["owned"]["level"]) if card["owned"] is Dictionary else 1
	var def: Dictionary = card["def"]
	var out: Array = [{"slot": "command", "id": def["command"]["id"], "stat": def["command"]["stat"], "pct": skill_pct(float(def["command"]["value"]), level)}]
	for p: Dictionary in def["passives"]:
		out.append({"slot": "passive", "id": p["id"], "stat": p["stat"], "pct": skill_pct(float(p["value"]), level)})
	return out

## What a skill does, in the player's words.
static func skill_text(line: Dictionary, specialty: String) -> String:
	return Loc.t("hero.skill.%s_pct" % line["stat"], {"troop": Loc.t("kind.all") if specialty == "infantry" and Loc.era_id != "modern" else Loc.t("troop.%s.name" % specialty), "pct": Fmt.amount(Fmt.lang(), line["pct"])})

## A hero's job in a few words: what they do when they lead.
static func job_text(id: String, level: int) -> String:
	var def: Dictionary = Balance.data()["heroes"][id]
	return skill_text({"stat": def["command"]["stat"], "pct": skill_pct(float(def["command"]["value"]), level)}, String(def["specialty"]))

## The icon that says what a skill is for.
const STAT_ICONS := {"attack": "power", "defense": "alliance", "speed": "marches", "carry": "storage", "care": "wounded", "assault": "hammer", "ambush": "search", "night": "hourglass"}

## The sum of one skill over a loadout ({lead, deputies} or null), as `heroStat` in the rules: a fraction, 0.36 for 36%.
static func loadout_stat(state: Dictionary, loadout: Variant, stat: String) -> float:
	if not loadout is Dictionary:
		return 0.0
	var owned: Dictionary = state.get("heroes", {}).get("owned", {})
	var ids: Array = [loadout["lead"]]
	ids.append_array(loadout["deputies"])
	var total := 0.0
	for i in ids.size():
		var def: Dictionary = Balance.data()["heroes"][ids[i]]
		var level := int(owned[ids[i]]["level"]) if owned.has(ids[i]) else 1
		var skills: Array = [def["command"]] if i == 0 else []
		skills.append_array(def["passives"])
		for skill: Dictionary in skills:
			if skill["stat"] == stat:
				total += float(skill["value"]) * (1.0 + float(progression()["levelEffectStep"]) * float(level - 1))
	for id: String in ids:
		total += GearModel.bonus(state, id, stat)
	return total

## "" when a recruit draw may be made, else the reason (`recruitBlock`, golden cases in data/heroes-fixtures.json): hero_hall_level, then
## insufficient. `amounts` are the resources accrued to now, as the counters show them.
static func recruit_block(state: Dictionary, amounts: Dictionary) -> String:
	var p := progression()
	if int(state.get("levels", {}).get("hero_hall", 1)) < int(p["drawMinHall"]):
		return "hero_hall_level"
	for id: String in p["drawCost"]:
		if float(amounts.get(id, 0.0)) < float(p["drawCost"][id]):
			return "insufficient"
	return ""

## The draw's cost as [{id, amount, lacking}] for the resources it takes.
static func recruit_cost(amounts: Dictionary) -> Array:
	var out: Array = []
	var cost: Dictionary = progression()["drawCost"]
	for id: String in cost:
		if float(cost[id]) > 0.0:
			out.append({"id": id, "amount": int(cost[id]), "lacking": float(amounts.get(id, 0.0)) < float(cost[id])})
	return out

## The published odds in whole percent per rarity, from the weights ({common, rare, legendary}). They sum to 100 for the current data.
static func odds_percent() -> Dictionary:
	var weights: Dictionary = progression()["drawOdds"]
	var total := 0.0
	for r: String in weights:
		total += float(weights[r])
	var out := {}
	for r: String in weights:
		out[r] = roundi(float(weights[r]) * 100.0 / total)
	return out

## Draws until the guarantee: the draw after `pity` draws in a row without a rare or better is the forced one when the counter has
## reached the run's length minus one, so a fresh counter has the full run to go and the next draw is the guarantee at 1
## (checked against the real `drawHero` in data/heroes-fixtures.json). `pity` is `state.heroes.pity`.
static func pity_left(pity: int) -> int:
	return maxi(1, int(progression()["pityDraws"]) - pity)
