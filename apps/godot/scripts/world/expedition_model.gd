class_name ExpeditionModel
extends RefCounted
## The camp's one expedition abroad (rules: src/expedition.ts), as the phone shows it: a few tents in another land that fighters sail to, march
## from, and sail home from. Pure; every number is the server's (balance.json `lands.expedition`) and the server decides.

static func _rules() -> Dictionary:
	return Balance.data()["lands"]["expedition"]

## The expedition in the base's state, or {}.
static func of(state: Dictionary) -> Dictionary:
	return state["expedition"] if state.get("expedition") is Dictionary else {}

## "" without one, "sailing" there, "camped", or "returning".
static func phase(e: Dictionary, now: float) -> String:
	if e.is_empty():
		return ""
	if e.has("homeAt"):
		return "returning"
	return "sailing" if now < float(e["arriveAt"]) else "camped"

## Milliseconds until the boats land, here or at home.
static func left(e: Dictionary, now: float) -> float:
	return maxf(0.0, float(e.get("homeAt", e.get("arriveAt", 0.0))) - now)

static func fighters(e: Dictionary) -> int:
	var n := 0
	for id: String in e.get("troops", {}):
		n += int(e["troops"][id])
	return n

static func min_hq() -> int:
	return int(_rules()["minHq"])

static func room(hq: int) -> int:
	return int(_rules()["roomPerLevel"]) * maxi(1, hq)

static func sail_ms() -> float:
	return float(_rules()["sailMs"])

static func cost(hq: int) -> Dictionary:
	var out := {}
	for id: String in _rules()["costPerLevel"]:
		out[id] = int(_rules()["costPerLevel"][id]) * maxi(1, hq)
	return out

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
