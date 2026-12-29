class_name CampSummary
extends RefCounted
## What the camp needs to know of the player's game to show it (CampCast, docs/camp-life-plan.md), taken from the base state the
## session already has. Pure: the same state and amounts give the same summary.

## {upgrading, training, wounded, piles, food_low, marches, hq, support_fill, looks}:
## - `upgrading`: the building being upgraded, "" for none (the first, with two teams at work); `sites`: all of them; `training`: whether troops are training.
## - `wounded`: all wounded troops; `piles`: resource -> "near" or "full" (HudModel.chips(), so piles and HUD chips agree).
## - `food_low`: food under CampLayout.FOOD_LOW of its cap; `support_fill`: support over its cap, 0 to 1.
## - `marches`: [{depart, back, id, lead, result, lost}] server ms (a march still gathering for a rally has not left); `lead` is the hero in
##   front ("" for none), `result` how its battle went ("" until then) and `lost` how many of ours did not live through it.
## - `built`: the ids of the buildings that stand. The base screen adds what the server's state does not say: `people` (the camp's own people
##   live here), `story` ("news" or "ready") with `story_since`, and `home` (the column that just came in, CampEvents).
## - `troops`: troop id -> how many the player owns (the modern town drives that many tanks and trucks, ModernTraffic).
## - `hq`: the HQ level; `looks`: the look each building shows.
## `state` is the server's base state (training, wounded, marches), `queue` the upgrades under way (Builders), `amounts` accrued to now.
static func build(levels: Dictionary, queue: Variant, state: Dictionary, amounts: Dictionary) -> Dictionary:
	var hq := int(levels.get("hq", 1))
	var piles := {}
	var food_low := false
	var support_fill := 0.0
	for chip: Dictionary in HudModel.chips(amounts, hq):
		if chip["state"] != "normal":
			piles[chip["id"]] = chip["state"]
		if chip["id"] == "food":
			food_low = float(chip["fraction"]) < CampLayout.FOOD_LOW
		if chip["id"] == "support":
			support_fill = float(chip["fraction"])
	var wounded := 0
	var hurt: Variant = state.get("wounded")
	if hurt is Dictionary:
		for troop: String in hurt:
			wounded += int(hurt[troop])
	var marches := []
	var list: Variant = state.get("marches")
	if list is Array:
		for m: Variant in list:
			if m is Dictionary and m.has("departAt") and m.has("returnAt"):
				marches.append(_march(m))
	var troops := {}
	var owned: Variant = state.get("troops")
	if owned is Dictionary:
		for troop: String in owned:
			troops[troop] = int(owned[troop])
	var looks := {}
	for id: String in CampLayout.buildings():
		looks[id] = CampArt.look_for(int(levels.get(id, 1)))
	var sites := Builders.sites(queue)
	return {
		"built": CampLayout.buildings().filter(func(id: String) -> bool: return CampLayout.built(levels, id)),
		"upgrading": "" if sites.is_empty() else sites[0],
		"sites": sites,
		"training": state.get("training") != null,
		"wounded": wounded,
		"piles": piles,
		"food_low": food_low,
		"marches": marches,
		"hq": hq,
		"support_fill": support_fill,
		"looks": looks,
		"troops": troops,
	}

static func _march(m: Dictionary) -> Dictionary:
	var heroes: Variant = m.get("heroes")
	var outcome: Variant = m.get("outcome")
	var lost := 0
	if outcome is Dictionary and outcome.get("lost") is Dictionary:
		for troop: String in outcome["lost"]:
			lost += int(outcome["lost"][troop])
	return {
		"depart": int(m["departAt"]),
		"back": int(m["returnAt"]),
		"id": String(m.get("id", "%s" % m["departAt"])),
		"lead": String(heroes.get("lead", "")) if heroes is Dictionary else "",
		"result": String(outcome.get("result", "")) if outcome is Dictionary else "",
		"lost": lost,
	}
