class_name EraModel
extends RefCounted
## Where the player's server stands in its eras (era plan), as the server reports it in `GET /v1/state` under `era`:
## {era, openedAt, noticeAt, transitionAt, noticeActive}. The server computes it (`eraTimeline`); the client only reads it.

const ERAS: Array[String] = ["liberation", "modern"]
const FIRST_ERA := "liberation"

## The reply's era timeline, or {} if it is missing or malformed (the client then keeps the first era).
static func parse(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var d: Dictionary = v
	if not (d.get("era") is String) or not ERAS.has(String(d["era"])) or not (d.get("noticeActive") is bool):
		return {}
	for key: String in ["openedAt", "noticeAt", "transitionAt"]:
		if d.get(key) != null and not WireCheck.is_num(d.get(key)):
			return {}
	return d.duplicate()

## The era id of a parsed timeline; the first era when there is none.
static func era_of(timeline: Dictionary) -> String:
	return String(timeline.get("era", FIRST_ERA))

## The troop types a screen lists in `era` ("" counts as the first era): the ones that era trains (`eraTroops` in the
## balance data), plus any other type `have` holds, so units kept from another era never disappear. In `troopIds` order.
static func troop_ids(era: String, have: Dictionary = {}) -> Array[String]:
	var data: Dictionary = Balance.data()
	var trains: Array = data["eraTroops"].get(era if ERAS.has(era) else FIRST_ERA, data["troopIds"])
	var out: Array[String] = []
	for id: String in data["troopIds"]:
		if trains.has(id) or int(have.get(id, 0)) > 0:
			out.append(id)
	return out

## Milliseconds left before the jump to the modern era at `now_ms`, never below 0; -1 when there is no date.
static func ms_to_transition(timeline: Dictionary, now_ms: int) -> int:
	var at: Variant = timeline.get("transitionAt")
	if at == null:
		return -1
	return maxi(0, int(at) - now_ms)

## Whether the screens drawn for era `drawn` must be built again for era `now`: only the modern era has its own look and names,
## so the first era and none ("" on a fresh install) draw the same.
static func redraw_needed(drawn: String, now: String) -> bool:
	return (drawn == "modern") != (now == "modern")
