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

const DAY_MS := 86_400_000
## How often an idle client asks the server whether its era changed, and how often around the jump itself (30 s either side).
const POLL_IDLE_MS := 60_000
const POLL_NEAR_MS := 3_000
const POLL_NEAR_WINDOW_MS := 30_000

## How long to wait before asking the server for the base again, so a phone left open on the camp notices the jump by itself
## (era plan: live switch). Close to the jump date it asks often; the rest of the time once a minute.
static func poll_interval_ms(timeline: Dictionary, now_ms: int) -> int:
	var at: Variant = timeline.get("transitionAt")
	if at == null:
		return POLL_IDLE_MS
	return POLL_NEAR_MS if absi(int(at) - now_ms) <= POLL_NEAR_WINDOW_MS else POLL_IDLE_MS

## True in the last 24 hours before the jump (from the clock, so it flips without a fresh reply).
static func final_push_active(timeline: Dictionary, now_ms: int) -> bool:
	var left := ms_to_transition(timeline, now_ms)
	return left > 0 and left <= DAY_MS

## Milliseconds of post-jump shield left at `now_ms` (0 when none): the shield runs from the jump to the timeline's `shieldUntil`.
static func shield_ms_left(timeline: Dictionary, now_ms: int) -> int:
	var until: Variant = timeline.get("shieldUntil")
	var at: Variant = timeline.get("transitionAt")
	if until == null or at == null or now_ms < int(at):
		return 0
	return maxi(0, int(until) - now_ms)

## Milliseconds since the jump (0 before it, -1 when there is no date).
static func ms_since_transition(timeline: Dictionary, now_ms: int) -> int:
	var at: Variant = timeline.get("transitionAt")
	return -1 if at == null else maxi(0, now_ms - int(at))
