class_name NoticeModel
extends RefCounted
## What the phone will tell the player while the game is closed: the ends of the jobs that run, the columns on their way home, the army when
## the lookouts will see it, and full stores. Pure: the base's state and the time in, a short list out, soonest first.

## Something over sooner than this is not worth calling a player back for: they have only just left.
const SOONEST_MS := 60_000
## Full stores are told only when they take this long to fill, so it is news.
const FULL_LEAST_MS := 2 * 3_600_000
## At most this many (the plugin's own limit).
const MOST := 8
## Nobody is woken: what falls between these hours of the player's day waits until the morning.
const NIGHT_FROM_H := 23
const MORNING_H := 8
const DAY_MS := 86_400_000

## [{"kind", "in_ms", "vars"}] for `state` (the server's base) at server time `now_ms`. `sweep_at` is when the lookouts will see the army (0 for
## none), `amounts` and `rates` the stores now and what they gain an hour, `minute_of_day` the player's own clock.
static func plan(state: Dictionary, now_ms: int, sweep_at: int, amounts: Dictionary, rates: Dictionary, minute_of_day: int) -> Array:
	var out: Array = []
	for job: Dictionary in Builders.of_state(state):
		_add(out, "upgrade", int(job["endsAt"]) - now_ms, {"building": String(job["building"]), "level": int(job["toLevel"])})
	var training: Variant = state.get("training")
	if training is Dictionary:
		_add(out, "training", int(training["endsAt"]) - now_ms, {"count": int(training["count"])})
	for pair: Array in [["healing", "healing"], ["study", "study"]]:
		if state.get(pair[0]) is Dictionary:
			_add(out, pair[1], int(state[pair[0]]["endsAt"]) - now_ms, {})
	for m: Variant in state.get("marches", []):
		if m is Dictionary and not m.has("aid"):
			if not MarchesModel.open_ended(m):
				_add(out, "march", int(m["returnAt"]) - now_ms, {})
	var full := full_in_ms(state, amounts, rates)
	if full >= FULL_LEAST_MS:
		_add(out, "full", full, {})
	out = _by_day(out, minute_of_day)
	# The army is told in time or not at all: by the morning it has come and gone.
	if sweep_at > now_ms and not _is_night(minute_of_day, sweep_at - now_ms):
		_add(out, "sweep", sweep_at - now_ms, {})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["in_ms"] < b["in_ms"])
	return out.slice(0, MOST)

static func _add(out: Array, kind: String, in_ms: int, vars: Dictionary) -> void:
	if in_ms >= SOONEST_MS:
		out.append({"kind": kind, "in_ms": in_ms, "vars": vars})

static func _hour_at(minute_of_day: int, in_ms: int) -> int:
	return posmod(minute_of_day + in_ms / 60_000, 24 * 60) / 60

static func _is_night(minute_of_day: int, in_ms: int) -> bool:
	var hour := _hour_at(minute_of_day, in_ms)
	return hour >= NIGHT_FROM_H or hour < MORNING_H

## The night's news in the morning, one of each kind.
static func _by_day(list: Array, minute_of_day: int) -> Array:
	var out: Array = []
	var held := {}
	for n: Dictionary in list:
		if not _is_night(minute_of_day, n["in_ms"]):
			out.append(n)
		elif not held.has(n["kind"]):
			held[n["kind"]] = true
			var minute := posmod(minute_of_day + int(n["in_ms"]) / 60_000, 24 * 60)
			out.append(n.merged({"in_ms": int(n["in_ms"]) + posmod(MORNING_H * 60 - minute, 24 * 60) * 60_000}, true))
	return out

## When the last of the three stores that fill by themselves is full, or -1 when one never is (nothing makes it) or all are full already.
static func full_in_ms(state: Dictionary, amounts: Dictionary, rates: Dictionary) -> int:
	var cap := Balance.storage_cap(maxi(1, int((state.get("levels", {}) as Dictionary).get("hq", 1))))
	var last := 0.0
	for id: String in ["food", "materiel", "funds"]:
		var room := float(cap[id]) - float(amounts.get(id, 0.0))
		if room <= 0.0:
			continue
		if float(rates.get(id, 0.0)) <= 0.0:
			return -1
		last = maxf(last, room / float(rates[id]) * 3_600_000.0)
	return ceili(last) if last > 0.0 else -1

## One notice in the player's language, as the plugin takes it.
static func worded(n: Dictionary, background: String) -> Dictionary:
	var lang := Fmt.lang()
	var vars := {}
	for k: String in n["vars"]:
		vars[k] = Loc.t("building.%s.name" % n["vars"][k], {}, background) if k == "building" else Fmt.amount(lang, n["vars"][k])
	return {"inMs": int(n["in_ms"]), "title": Loc.t("notice.%s.title" % n["kind"], vars), "body": Loc.t("notice.%s.body" % n["kind"], vars)}
