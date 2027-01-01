class_name BuildingPanelModel
extends RefCounted
## What the building panel shows for one building, as plain data (ui/building-panel.ts): level, production, and either the
## running upgrade (countdown, progress), the next level (cost with the lacking resources marked, time, production, the
## upgrade check) or the maximum-level note. Pure: the panel Controls only render it, and tests read it directly.
## `resources` are the amounts accrued to now (see UpgradeView), `queue` the upgrades under way (Builders), `rates` what each resource makes an
## hour (for how long what is missing takes).

## {"id", "level", "hq", "production": {"resource", "perHour"} | null, "storage": int | null, "mode": "upgrading" | "next" | "max",
##  "job": {"toLevel", "remainingMs", "fraction"} | null,
##  "next": {"toLevel", "cost": [{"id", "amount", "lacking"}], "durationMs", "production": perHour | null, "storage": int | null,
##           "ok", "reason", "enough_ms": until the stores hold the cost (0 when they do, NEVER when they cannot), "team": a second team comes with it, "march": how many marches at once it brings (0: no more than now)} | null,
##  "key": String}
## `key` changes exactly when the panel's structure has to be rebuilt; the countdown and the bar are updated without a rebuild.
static func build(id: String, levels: Dictionary, resources: Dictionary, queue: Variant, now_ms: int, rates: Dictionary = {}) -> Dictionary:
	var level := int(levels[id])
	var def: Dictionary = Balance.data()["buildings"][id]
	var produces: Variant = def["produces"]
	var model := {
		"id": id,
		"level": level,
		"hq": int(levels["hq"]),
		"production": null,
		"storage": null,
		"mode": "next",
		"job": null,
		"next": null,
	}
	if produces != null:
		model["production"] = {"resource": produces, "perHour": rate_at(id, level)}
	if id == "hq":
		model["storage"] = int(Balance.storage_cap(level)["food"])
	var check := UpgradeView.check(levels, resources, queue, id)
	var job: Variant = Builders.at(queue, id)
	if job != null:
		var started := int(job["startedAt"])
		var ends := int(job["endsAt"])
		model["mode"] = "upgrading"
		model["job"] = {
			"toLevel": int(job["toLevel"]),
			"kind": String(job.get("kind", "upgrade")),
			"remainingMs": maxi(0, ends - now_ms),
			"fraction": clampf(float(now_ms - started) / float(maxi(1, ends - started)), 0.0, 1.0),
		}
	elif not check.has("toLevel"):
		model["mode"] = "max"
	else:
		var cost: Array = []
		for r: String in Balance.data()["resourceIds"]:
			var amount := float(check["cost"].get(r, 0))
			if amount > 0.0:
				cost.append({"id": r, "amount": amount, "lacking": float(resources.get(r, 0.0)) < amount})
		model["next"] = {
			"toLevel": int(check["toLevel"]),
			"cost": cost,
			"durationMs": int(check["durationMs"]),
			"production": rate_at(id, int(check["toLevel"])) if produces != null else null,
			"storage": int(Balance.storage_cap(int(check["toLevel"]))["food"]) if id == "hq" else null,
			"ok": bool(check["ok"]),
			"reason": String(check.get("reason", "")),
			"enough_ms": enough_ms(check["cost"], resources, rates, Balance.storage_cap(int(levels["hq"]))),
			"march": MarchModel.places(int(check["toLevel"])) if id == "hq" and MarchModel.places(int(check["toLevel"])) > MarchModel.places(int(levels["hq"])) else 0,
			"team": id == "hq" and int(check["toLevel"]) == Builders.second_from(),
		}
	model["effect"] = effect(id, level, int(model["next"]["toLevel"]) if model["next"] != null else level)
	model["key"] = _key(model)
	return model

## The stores cannot hold it, or nothing makes it.
const NEVER := -1

## How long until the stores hold `cost`: the slowest of what is missing, at what is made an hour now. 0 when nothing is missing, NEVER when
## it is over what the stores can hold or nothing makes it.
static func enough_ms(cost: Dictionary, resources: Dictionary, rates: Dictionary, cap: Dictionary) -> int:
	var longest := 0.0
	for r: String in cost:
		var short := float(cost[r]) - float(resources.get(r, 0.0))
		if short <= 0.0:
			continue
		var rate := float(rates.get(r, 0.0))
		if rate <= 0.0 or float(cost[r]) > float(cap.get(r, 0.0)):
			return NEVER
		longest = maxf(longest, short / rate * 3_600_000.0)
	return ceili(longest)

## What a level of a building that makes nothing gives: {"icon", "key" (effect.*), "kind" "count" or "time", "now", "next"}, or null for the
## ones whose production says it. A level that changes nothing (a lesson tier not yet reached) reads the same twice.
static func effect(id: String, level: int, to_level: int) -> Variant:
	var data := Balance.data()
	match id:
		"barracks":
			var per := int(data["trainingBatchPerLevel"])
			return {"icon": "train", "key": "effect.batch", "kind": "count", "now": per * level, "next": per * to_level}
		"infirmary":
			var per := int(data["healing"]["batchPerLevel"])
			return {"icon": "wounded", "key": "effect.nurse", "kind": "count", "now": per * level, "next": per * to_level}
		"hero_hall":
			return {"icon": "heroes", "key": "effect.heroCap", "kind": "count", "now": HeroesModel.level_cap(level), "next": HeroesModel.level_cap(to_level)}
		"watchtower":
			var warn := func(l: int) -> int: return int(data["sweeps"]["warnMs"]) + int(data["sweeps"]["warnPerTowerMs"]) * maxi(0, l - 1)
			return {"icon": "search", "key": "effect.warning", "kind": "time", "now": warn.call(level), "next": warn.call(to_level)}
		"academy":
			var tier := func(l: int) -> int:
				var best := 0
				for t: String in data["study"]["academyLevel"]:
					if l >= int(data["study"]["academyLevel"][t]):
						best = maxi(best, int(t))
				return best
			return {"icon": "book", "key": "effect.lessons", "kind": "count", "now": tier.call(level), "next": tier.call(to_level)}
	return null

## Output per hour at `level`: none at level 0 (not built), as productionPerHour in the rules.
static func rate_at(id: String, level: int) -> float:
	if level < 1:
		return 0.0
	return float(Balance.level_row(Balance.data()["buildings"][id]["levels"], level)["ratePerHour"])

static func _key(m: Dictionary) -> String:
	var parts: Array = [m["id"], m["level"], m["hq"], m["mode"]]
	if m["job"] != null:
		parts.append(m["job"]["toLevel"])
	if m["next"] != null:
		parts.append(m["next"]["ok"])
		parts.append(m["next"]["reason"])
		parts.append(m["next"]["enough_ms"] == NEVER)
		for c: Dictionary in m["next"]["cost"]:
			parts.append(c["lacking"])
	return "|".join(parts.map(func(p: Variant) -> String: return str(p)))
