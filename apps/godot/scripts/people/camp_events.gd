class_name CampEvents
extends RefCounted
## What just happened in the camp, from two CampSummary a moment apart: who speaks up about it, and what is heard. Pure, so the same two moments
## always tell the same story. A gap longer than STALE_MS (the camp was not on screen) tells nothing old.

const STALE_MS := 10000
## A column is seen coming this long before it is home.
const SEEN_MS := 12000

## Each event: {who, line (either may be ""), sound ("" for none)}, most pressing first; `home` ({at, result, lost}) on the one that says a
## column is coming in.
static func between(before: Dictionary, after: Dictionary, was_ms: int, now_ms: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if before.is_empty() or after.is_empty() or now_ms <= was_ms or now_ms - was_ms > STALE_MS:
		return out
	var seen := {}
	# A column that is home leaves the server's list: the last list that held it still knows how it went.
	for m: Dictionary in (after.get("marches", []) as Array) + (before.get("marches", []) as Array):
		if seen.has(m["id"]):
			continue
		seen[m["id"]] = true
		if _crossed(int(m["depart"]), was_ms, now_ms) or (not _has(before, m["id"]) and now_ms - int(m["depart"]) < STALE_MS and now_ms >= int(m["depart"])):
			out.append(_event("rabah", "leaving", "march"))
		var beaten := String(m["result"]) == "defeat"
		if _crossed(int(m["back"]) - SEEN_MS, was_ms, now_ms):
			var e := _event("rabah", "beaten" if beaten else "back", "" if beaten else "cheer")
			e["home"] = {"at": int(m["back"]), "result": String(m["result"]), "lost": int(m["lost"])}
			out.append(e)
		if _crossed(int(m["back"]), was_ms, now_ms):
			if int(m["lost"]) > 0:
				out.append(_event("kaddour", "lost", "defeat"))
			elif String(m["result"]) == "victory":
				out.append(_event("yamina", "feast", "youyou"))
	var was: Array = before.get("sites", [])
	var sites: Array = after.get("sites", [])
	if was.any(func(id: String) -> bool: return not sites.has(id)):
		out.append(_event("salah", "built", "built"))
	elif sites.any(func(id: String) -> bool: return not was.has(id)):
		out.append(_event("salah", "building", "build"))
	if int(after.get("wounded", 0)) > int(before.get("wounded", 0)):
		out.append(_event("zohra", "bring", ""))
	if after.get("food_low", false) and not before.get("food_low", false):
		out.append(_event("yamina", "low", ""))
	if (after.get("piles", {}) as Dictionary).get("food", "") == "full" and (before.get("piles", {}) as Dictionary).get("food", "") != "full":
		out.append(_event("yamina", "full", ""))
	return out

static func _event(who: String, line: String, sound: String) -> Dictionary:
	return {"who": who, "line": line, "sound": sound}

static func _crossed(at: int, was_ms: int, now_ms: int) -> bool:
	return was_ms < at and at <= now_ms

static func _has(summary: Dictionary, id: String) -> bool:
	for m: Dictionary in summary.get("marches", []):
		if m["id"] == id:
			return true
	return false
