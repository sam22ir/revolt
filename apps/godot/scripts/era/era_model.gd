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

## The troop ids this era trains, from the generated balance data; an unknown era (or none yet) is the first era.
static func troops_of(era: String) -> Array:
	var by_era: Dictionary = Balance.data()["eraTroops"]
	return by_era.get(era if by_era.has(era) else "liberation", ["infantry"])
