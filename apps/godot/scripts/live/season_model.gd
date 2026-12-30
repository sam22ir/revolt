class_name SeasonModel
extends RefCounted
## The season as the server tells it (GET /v1/season; rules: src/season.ts) and what an attack on the capital would do, for the Season page.
## Pure; the server decides.

const SHARES: Array[float] = [0.25, 0.5, 0.75, 1.0]
const PHASES: Array[String] = ["before", "regions", "capital", "free", "truce"]

static func is_view(v: Variant) -> bool:
	return v is Dictionary and v.get("phase") is String and PHASES.has(v["phase"]) and WireCheck.is_num(v.get("startsAt")) and WireCheck.is_num(v.get("index"))

## What the page counts down to: {"key": the words, "at": epoch ms}.
static func next(view: Dictionary) -> Dictionary:
	match String(view["phase"]):
		"before":
			return {"key": "season.before", "at": float(view["startsAt"])}
		"regions":
			return {"key": "season.opensIn", "at": float(view["capitalAt"])}
		"capital":
			return {"key": "season.closesIn", "at": float(view["closesAt"])}
	return {"key": "season.nextIn", "at": float(view["endsAt"])}

## How far the season is along its three stops, 0 to 1: regions, capital, freedom.
static func way(view: Dictionary, now: float) -> float:
	if view["phase"] == "before":
		return 0.0
	if view["phase"] in ["free", "truce"]:
		return 1.0
	var a := float(view["startsAt"])
	var b := float(view["capitalAt"])
	var c := float(view["closesAt"])
	return clampf((now - a) / (b - a), 0.0, 1.0) * 0.5 if now < b else 0.5 + clampf((now - b) / (c - b), 0.0, 1.0) * 0.5

static func walls_left(view: Dictionary) -> int:
	return maxi(0, int(view.get("walls", 0)) - int(view.get("damage", 0)))

## How much weaker the held regions make the walls, whole percent.
static func weaker(view: Dictionary) -> int:
	var s: Dictionary = Balance.data()["season"]
	return roundi(minf(float(s["regionCap"]), float(view.get("held", 0)) * float(s["regionShare"])) * 100.0)

## `share` of the fighters at home, by kind.
static func force(home: Dictionary, share: float) -> Dictionary:
	return ExpeditionModel.pick(home, ceili(KindModel.count(home) * share))

## {"damage", "hurt"}: about what `troops` do with `tactic` against a garrison that `stands` so, and how many of them are hurt. `worth` is
## what the best heroes at home are worth with that plan (DangerModel.strength).
static func expect(troops: Dictionary, tactic: String, stands: String, worth: float) -> Dictionary:
	var s: Dictionary = Balance.data()["season"]
	var e: Dictionary = Balance.data()["tactics"]["effect"][TacticModel.match_of(tactic, stands)]
	var strong := KindModel.force(troops, stands) * worth * sqrt(float(e["attack"]) / float(e["damageTaken"]))
	return {"damage": roundi(float(s["damage"]) * sqrt(maxf(0.0, strong))), "hurt": floori(KindModel.count(troops) * (float(s["wounded"]) + float(s["lost"])) * float(e["damageTaken"]))}

static func board(names: Array, which: String) -> Array:
	return names.filter(func(n: Dictionary) -> bool: return n["board"] == which)

## Whether something waits for the player: the reward, or an attack that can be sent now.
static func calls(view: Dictionary, now: float) -> bool:
	return is_view(view) and (view.get("claim") is Dictionary or (view["phase"] == "capital" and float(view.get("readyAt", 0)) <= now))
