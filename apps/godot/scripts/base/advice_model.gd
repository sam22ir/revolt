class_name AdviceModel
extends RefCounted
## What idle builders could do next: the building to open when their sign is tapped. Pure.

## The building to upgrade next, or "" when every one is at its top. One that can start now comes first (the lowest level, the command post
## before the others at the same level, since it holds them back), else the one that lacks the least, else the command post.
static func next_upgrade(levels: Dictionary, amounts: Dictionary, queue: Variant) -> String:
	var best := ""
	var best_level := 1000
	var close := ""
	var close_share := -1.0
	for id: String in Balance.data()["buildingIds"]:
		if not levels.has(id):
			continue
		var check := UpgradeView.check(levels, amounts, queue, id)
		if not check.has("cost") or Builders.at(queue, id) != null:
			continue
		var level := int(levels[id])
		if check["ok"]:
			if level < best_level or (level == best_level and id == "hq"):
				best = id
				best_level = level
		elif String(check["reason"]) == "insufficient":
			var share := _share(check["cost"], amounts)
			if share > close_share:
				close = id
				close_share = share
	if best != "":
		return best
	if close != "":
		return close
	return "hq" if UpgradeView.quote("hq", int(levels.get("hq", 1))) != null else ""

## How much of the scarcest cost is there, 0 to 1.
static func _share(cost: Dictionary, amounts: Dictionary) -> float:
	var least := 1.0
	for id: String in cost:
		if float(cost[id]) > 0.0:
			least = minf(least, float(amounts.get(id, 0.0)) / float(cost[id]))
	return least

## The building that holds another back ("" for none): what `reason` on `id` asks for.
static func held_by(reason: String) -> String:
	return {"hq_gate": "hq", "academy_level": "academy", "infirmary_level": "infirmary", "barracks_level": "barracks", "hero_hall_level": "hero_hall", "hall_cap": "hero_hall"}.get(reason, "")
