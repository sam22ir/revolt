class_name SignModel
extends RefCounted
## The four signs that hang from the top bar: both teams of builders, the barracks and the marches. Each says what its people do now, or that
## they wait for an order, so nothing that could work is forgotten. Pure: the server's base state in, plain data out.

const IDS: Array[String] = ["upgrade", "upgrade2", "training", "march"]
const ICONS := {"upgrade": "hammer", "upgrade2": "hammer", "training": "train", "march": "marches"}

## [{"id", "icon", "state": "idle" | "busy" | "working" | "help" | "locked", "left" (ms), "fraction" (0 to 1), "count" (marches), "level" (what opens a
## locked one)}] in IDS' order. `askable` are the jobs the alliance may still be asked about (HelpModel.can_ask).
static func signs(state: Dictionary, levels: Dictionary, now: int, askable: Array = []) -> Array:
	var out: Array = []
	for id in IDS:
		out.append(_march(state, now) if id == "march" else _job(id, state, levels, now, askable))
	return out

static func _blank(id: String) -> Dictionary:
	return {"id": id, "icon": ICONS[id], "state": "idle", "left": 0, "fraction": 0.0, "count": 0, "level": 0}

static func _job(id: String, state: Dictionary, levels: Dictionary, now: int, askable: Array) -> Dictionary:
	var out := _blank(id)
	var job: Variant = state.get(ItemModel.FIELDS[id])
	if job is Dictionary and int(job["endsAt"]) > now:
		var from := int(job.get("startedAt", job["endsAt"]))
		var ends := int(job["endsAt"])
		out["state"] = "help" if askable.has(id) else "busy"
		out["left"] = ends - now
		out["fraction"] = 1.0 if ends <= from else clampf(float(now - from) / float(ends - from), 0.0, 1.0)
	elif id == "upgrade2" and Builders.count(levels) < 2:
		out["state"] = "locked"
		out["level"] = Builders.second_from()
	elif id == "training" and int(levels.get("barracks", 0)) < 1:
		out["state"] = "locked"
		out["level"] = 1
	return out

## The marches' sign follows the next thing that happens on the road.
static func _march(state: Dictionary, now: int) -> Dictionary:
	var out := _blank("march")
	var next := INF
	for m: Variant in state.get("marches", []):
		if not m is Dictionary or now >= int(m["returnAt"]):
			continue
		out["count"] += 1
		if MarchesModel.open_ended(m) and now >= float(m["arriveAt"]):
			continue
		var arrive := float(m["arriveAt"])
		var from := float(m["departAt"]) if now < arrive else arrive
		var to := arrive if now < arrive else float(m["returnAt"])
		if to < next:
			next = to
			out["left"] = int(to) - now
			out["fraction"] = 1.0 if to <= from else clampf((float(now) - from) / (to - from), 0.0, 1.0)
	if out["count"] > 0:
		# Only soldiers who build are out: they stay until it is done, and nobody waits for them at the gate.
		out["state"] = "busy" if next < INF else "working"
	return out

## What the sign says under its picture: the time in its biggest unit, or its word.
static func text(sign_: Dictionary) -> String:
	match sign_["state"]:
		"locked":
			return Loc.t("sign.level", {"level": Fmt.amount(Fmt.lang(), sign_["level"])})
		"help":
			return Loc.t("sign.help")
		"working":
			return Loc.t("together.atWork")
		"busy":
			return short_time(float(sign_["left"]))
	return Loc.t("sign.idle")

## "2 h", "21 min" or "45 s": rounded up, so it never says nothing is left while something is.
static func short_time(ms: float) -> String:
	var s := ceili(maxf(0.0, ms) / 1000.0)
	var lang := Fmt.lang()
	if s >= 48 * 3600:
		return Fmt.days(ceili(s / 86400.0))
	if s > 90 * 60:
		return Loc.t("time.h", {"count": Fmt.amount(lang, ceili(s / 3600.0))})
	if s >= 60:
		return Loc.t("time.m", {"count": Fmt.amount(lang, ceili(s / 60.0))})
	return Loc.t("time.s", {"count": Fmt.amount(lang, s)})
