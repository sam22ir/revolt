class_name LandModel
extends RefCounted
## One world of several lands (GDD §2.4), as the phone needs it: what a voyage costs, what living far from home takes, and what the card of
## a land offers. Pure; the server decides every move (POST /v1/land/move) and these numbers come from its rules (balance.json `lands`).

## The lands round the one sea, as the chart lays them out: where each lies (shares of the chart), and how large.
const PLACES := {
	"algeria": {"at": Vector2(0.27, 0.23), "size": 0.215, "seed": 3},
	"vietnam": {"at": Vector2(0.74, 0.42), "size": 0.205, "seed": 11},
	"island": {"at": Vector2(0.29, 0.74), "size": 0.185, "seed": 24},
}

static func ids() -> Array:
	return Balance.data()["lands"]["ids"]

## The price of a voyage for a camp whose command post has `hq` levels: {resource id: amount}.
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

## Milliseconds until the camp may sail again (0: now).
static func rest_left(moved_at: Variant, now_ms: float) -> float:
	return maxf(0.0, float(moved_at) + float(Balance.data()["lands"]["restMs"]) - now_ms) if moved_at != null else 0.0

## The lands of a GET /v1/world reply that this build knows, in its order; [] for anything else.
static func lands(reply: Variant) -> Array:
	if not reply is Dictionary or not reply.get("lands") is Array:
		return []
	return (reply["lands"] as Array).filter(func(l: Variant) -> bool: return l is Dictionary and PLACES.has(l.get("land")))

static func of(list: Array, land: String) -> Dictionary:
	for l: Dictionary in list:
		if l["land"] == land:
			return l
	return {}

static func here(list: Array) -> String:
	for l: Dictionary in list:
		if l["here"]:
			return l["land"]
	return ""

## The outline of a land on the chart: a round shape with capes and bays, always the same for `seed`. `wide` is its half width; it is lower than wide.
static func outline(centre: Vector2, wide: float, seed: int, points := 84, low := 0.60) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		var a := TAU * i / points
		var r := 1.0
		for k in 5:
			r += (0.17 / (1.0 + k * 0.72)) * sin(a * (k + 2) + GroundMath.hash01(seed, k, 501) * TAU)
		out.append(centre + Vector2(cos(a), sin(a) * low) * wide * r)
	return out
