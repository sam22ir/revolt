class_name LandModel
extends RefCounted
## The three lands of the map (GDD §2.4), as the phone needs them: what moving the camp costs and what living far from home takes. Pure; the server decides every move (POST /v1/land/move) and these numbers come from its rules (balance.json `lands`).

static func ids() -> Array:
	return Balance.data()["lands"]["ids"]

## The price of a move for a camp whose command post has `hq` levels: {resource id: amount}.
static func cost(hq: int) -> Dictionary:
	var out := {}
	var per: Dictionary = Balance.data()["lands"]["costPerLevel"]
	for id: String in per:
		out[id] = int(per[id]) * maxi(1, hq)
	return out

static func can_pay(price: Dictionary, resources: Dictionary) -> bool:
	return price.keys().all(func(id: String) -> bool: return float(resources.get(id, 0.0)) >= float(price[id]))

## What living abroad takes, in whole percent: {production, march, heal}.
static func losses() -> Dictionary:
	var l: Dictionary = Balance.data()["lands"]
	return {"production": roundi(float(l["production"]) * 100.0), "march": roundi(float(l["march"]) * 100.0), "heal": roundi(float(l["heal"]) * 100.0)}

static func rest_hours() -> int:
	return roundi(float(Balance.data()["lands"]["restMs"]) / 3600000.0)

## Milliseconds until the camp may move again (0: now).
static func rest_left(moved_at: Variant, now_ms: float) -> float:
	return maxf(0.0, float(moved_at) + float(Balance.data()["lands"]["restMs"]) - now_ms) if moved_at != null else 0.0
