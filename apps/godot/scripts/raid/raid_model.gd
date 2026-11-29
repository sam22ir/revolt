class_name RaidModel
extends RefCounted
## The Ash Legion raid warning (modern era): the server sends `raid` in /v1/state from 30 minutes before a raid arrives, with the
## force that is coming. Pure: built from that dictionary and `now`.

## The warning as the server sent it, or {} when there is none (or the shape is wrong).
static func parse(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var d: Dictionary = v
	if not (WireCheck.is_num(d.get("arriveAt")) and WireCheck.is_num(d.get("warnAt")) and d.get("force") is Dictionary):
		return {}
	return {"arriveAt": int(d["arriveAt"]), "warnAt": int(d["warnAt"]), "force": (d["force"] as Dictionary).duplicate()}

## Time left until the Legion arrives, never below zero.
static func ms_left(raid: Dictionary, now_ms: int) -> int:
	return maxi(0, int(raid.get("arriveAt", 0)) - now_ms)

## True while the countdown shows: a warning is held and the Legion has not arrived by `now_ms` on this clock.
static func showing(raid: Dictionary, now_ms: int) -> bool:
	return not raid.is_empty() and ms_left(raid, now_ms) > 0

## "12 Infantry, 4 Sniper": the troops of the force, in the balance order, those above zero.
static func force_line(force: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in Balance.data()["troopIds"]:
		if int(force.get(id, 0)) > 0:
			parts.append("%s %s" % [Fmt.amount(Fmt.lang(), int(force[id])), Loc.t("troop.%s.name" % id)])
	return ", ".join(parts)

## The banner's line, or "" when it does not show.
static func banner_text(raid: Dictionary, now_ms: int) -> String:
	if not showing(raid, now_ms):
		return ""
	return Loc.t("raid.banner", {"time": Fmt.duration(ms_left(raid, now_ms)), "force": force_line(raid["force"])})
