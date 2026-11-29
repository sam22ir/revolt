class_name EraNoticeModel
extends RefCounted
## What the liberation notice shows (era plan, phase 3): from day 11 until the jump on day 14, a banner counts down to the
## modern era, and a card tells the story of the last days once per server. Pure: built from the server's timeline
## (`EraModel`) and `now`.

const DAY_MS := 86_400_000
const HOUR_MS := 3_600_000

## True while the countdown shows: the server says the notice is on and the jump has not been reached by `now_ms`.
static func showing(timeline: Dictionary, now_ms: int) -> bool:
	return bool(timeline.get("noticeActive", false)) and EraModel.ms_to_transition(timeline, now_ms) > 0

## Time left, coarse enough for a banner: days and hours from a day on, else the usual countdown (`Fmt.duration`).
static func countdown(ms: int) -> String:
	if ms < DAY_MS:
		return Fmt.duration(ms)
	var days := ms / DAY_MS
	var hours := (ms % DAY_MS) / HOUR_MS
	var parts: Array[String] = [Loc.t("time.d", {"count": days})]
	if hours > 0:
		parts.append(Loc.t("time.h", {"count": hours}))
	return " ".join(parts)

## How long after the jump the "A new era has begun" banner stays.
const NEW_ERA_BANNER_MS := DAY_MS

## The banner's line, or "" when it does not show. Before the jump: the days-and-hours countdown, and in the last 24 hours the
## second-by-second final-push countdown. After it: the shield time left, then "A new era has begun" for the rest of the day.
static func banner_text(timeline: Dictionary, now_ms: int) -> String:
	if EraModel.era_of(timeline) == "modern":
		var shield := EraModel.shield_ms_left(timeline, now_ms)
		if shield > 0:
			return Loc.t("era.shield", {"time": Fmt.duration(shield)})
		var since := EraModel.ms_since_transition(timeline, now_ms)
		return Loc.t("era.newBanner") if since >= 0 and since < NEW_ERA_BANNER_MS else ""
	if not showing(timeline, now_ms):
		return ""
	var left := EraModel.ms_to_transition(timeline, now_ms)
	if EraModel.final_push_active(timeline, now_ms):
		return Loc.t("era.final.countdown", {"time": Fmt.duration(left)})
	return Loc.t("era.countdown", {"time": countdown(left)})

## Which day of the countdown `ms_left` falls on: 11 with more than two days to go, 12 with more than one, else 13.
static func notice_day(ms_left: int) -> int:
	return 11 if ms_left > 2 * DAY_MS else (12 if ms_left > DAY_MS else 13)

## The card's body at `now_ms`: the story text of the day (the countdown itself is in the banner).
static func body_text(timeline: Dictionary, now_ms: int) -> String:
	return Loc.t("era.noticeDay%d" % notice_day(EraModel.ms_to_transition(timeline, now_ms)))

## The key that marks the card as seen for this server's jump: its date, so a new server shows it again.
static func seen_key(timeline: Dictionary) -> String:
	var at: Variant = timeline.get("transitionAt")
	return "" if at == null else str(int(at))

## Whether the card opens by itself now: the notice is on and this jump's card was not seen yet.
static func should_auto_open(timeline: Dictionary, now_ms: int, seen: String) -> bool:
	return showing(timeline, now_ms) and seen_key(timeline) != "" and seen_key(timeline) != seen

## Whether the welcome card opens by itself now: the server is in the modern era and this jump's welcome was not seen yet.
static func should_welcome(timeline: Dictionary, seen: String) -> bool:
	return EraModel.era_of(timeline) == "modern" and seen_key(timeline) != "" and seen_key(timeline) != seen
