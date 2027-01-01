class_name ExpeditionModel
extends RefCounted
## The camp's one expedition (rules: src/expedition.ts), as the phone shows it: a few tents anywhere on the map that fighters walk to, march
## from, and walk home from. Pure; every number is the server's (balance.json `lands.expedition`) and the server decides.

static func _rules() -> Dictionary:
	return Balance.data()["lands"]["expedition"]

## The expedition in the base's state, or {}.
static func of(state: Dictionary) -> Dictionary:
	return state["expedition"] if state.get("expedition") is Dictionary else {}

## "" without one, "leaving" on the way there, "camped", or "returning".
static func phase(e: Dictionary, now: float) -> String:
	if e.is_empty():
		return ""
	if e.has("homeAt"):
		return "returning"
	return "leaving" if now < float(e["arriveAt"]) else "camped"

## Milliseconds until they are there, or home.
static func left(e: Dictionary, now: float) -> float:
	return maxf(0.0, float(e.get("homeAt", e.get("arriveAt", 0.0))) - now)

## The expedition as a march of the player's (MarchesModel), or {}: walking to its tents, staying in them, or walking home (`homeward`).
const ID := "tents"
## Longer than anyone camps.
const STAY_MS := 3.0e10

static func march(e: Dictionary) -> Dictionary:
	if e.is_empty() or not e.get("at") is Dictionary:
		return {}
	var from: Dictionary = e["from"] if e.get("from") is Dictionary else e["at"]
	var out := {"id": ID, "mine": true, "from": from, "to": e["at"], "target": (e["at"] as Dictionary).merged({"npcId": ID, "level": 0}), "troops": e.get("troops", {}), "departAt": float(e.get("sentAt", 0.0)), "outcome": null}
	if e.has("homeAt"):
		return out.merged({"from": e["at"], "to": from, "homeward": true, "arriveAt": float(e["homeAt"]), "returnAt": float(e["homeAt"])}, true)
	return out.merged({"arriveAt": float(e["arriveAt"]), "leaveSiteAt": float(e["arriveAt"]) + STAY_MS, "returnAt": float(e["arriveAt"]) + STAY_MS})

static func fighters(e: Dictionary) -> int:
	var n := 0
	for id: String in e.get("troops", {}):
		n += int(e["troops"][id])
	return n

static func min_hq() -> int:
	return int(_rules()["minHq"])

static func room(hq: int) -> int:
	return int(_rules()["roomPerLevel"]) * maxi(1, hq)

## The road to the tents: a march's own, as long as the slowest of them needs.
static func trip_ms(from := Vector2i(-1, -1), to := Vector2i(-1, -1), troops := {}) -> float:
	if from.x < 0 or KindModel.count(troops) <= 0:
		return float(_rules()["tripMs"])
	return float(MarchModel.travel_ms(from.x, from.y, to.x, to.y, troops))

static func cost(hq: int) -> Dictionary:
	var out := {}
	for id: String in _rules()["costPerLevel"]:
		out[id] = int(_rules()["costPerLevel"][id]) * maxi(1, hq)
	return out

## The tile of the tents, once they stand and until they are called home; (-1, -1) otherwise.
static func tile(e: Dictionary, now: float) -> Vector2i:
	return Vector2i(int(e["at"]["x"]), int(e["at"]["y"])) if phase(e, now) == "camped" and e.get("at") is Dictionary else Vector2i(-1, -1)

## Whether fighters sent to `target` leave from the tents: when those stand nearer to it than the camp, and someone is in them.
static func leaves_from_tents(e: Dictionary, now: float, camp: Vector2i, target: Vector2i) -> bool:
	var tents := tile(e, now)
	return tents.x >= 0 and fighters(e) > 0 and Vector2(tents).distance_to(Vector2(target)) < Vector2(camp).distance_to(Vector2(target))

## `count` fighters picked from those at home, each kind by its share, the last ones from the kinds with most left.
static func pick(home: Dictionary, count: int) -> Dictionary:
	var out := {}
	var all := 0
	for id: String in home:
		all += int(home[id])
	var left_over := mini(count, all)
	for id: String in home:
		out[id] = floori(float(mini(count, all)) * float(home[id]) / float(maxi(1, all)))
		left_over -= int(out[id])
	for id: String in home:
		var more := mini(left_over, int(home[id]) - int(out[id]))
		out[id] = int(out[id]) + more
		left_over -= more
	return out

## The base as the march sheet sees it when the fighters leave from the tents: the same camp, with those of the tents instead of those at home.
static func field_state(state: Dictionary) -> Dictionary:
	return state.merged({"troops": of(state).get("troops", {})}, true)

## The tents of `snap` as camps among the others, so everything that finds, draws or taps a camp finds them too. `tents` marks them.
static func with_tents(snap: Dictionary) -> Dictionary:
	if not snap.get("outposts") is Array:
		return snap
	var out := snap.duplicate()
	var bases: Array = (snap["bases"] as Array).duplicate()
	for o: Variant in snap["outposts"]:
		if o is Dictionary:
			bases.append((o as Dictionary).merged({"tents": true, "look": 1}))
	out["bases"] = bases
	return out
