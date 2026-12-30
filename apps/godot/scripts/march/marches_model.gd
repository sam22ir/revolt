class_name MarchesModel
extends RefCounted
## Where each march is and what the list says about it, as `marchStage` (ui/marches-list.ts) and `marchPosition` (scene/world-layout.ts)
## work it out from the timestamps alone (golden cases in data/marches-fixtures.json). Pure functions of (march, now): nothing ticks.

## How long the battle marker shows at the target after a column arrives (Phaser's BATTLE_FLASH_MS).
const BATTLE_FLASH_MS := 5000

## A harvest march holds a resource site (`siteId`, docs/resource-sites-plan.md): no battle, its own stages and no result text.
static func is_harvest(m: Dictionary) -> bool:
	return String(m.get("siteId", "")) != ""

## Fighters lent to a friend's camp (`guard`: whose, and until when): they stand there and walk home, and never fight for the march's sake.
static func is_guard(m: Dictionary) -> bool:
	return m.get("guard") is Dictionary

## A march that stays at its goal for a while before it comes home.
static func stays(m: Dictionary) -> bool:
	return is_harvest(m) or is_guard(m) or is_work(m)

## Workers for a building of the alliance (`work`: which one): there until it is done.
static func is_work(m: Dictionary) -> bool:
	return m.get("work") is Dictionary

## Whether the map draws the march from what the phone holds: the server's map does not know guards and workers.
static func off_the_map(m: Dictionary) -> bool:
	return is_guard(m) or is_work(m)

## When a harvest leaves its site: `leaveSiteAt` from the map snapshot. The base's own march list has none, so it falls back to
## returnAt minus the travel leg (arriveAt - departAt), which is exact: the leg is the same both ways and a recall sets returnAt = now + leg.
static func leave_at(m: Dictionary) -> float:
	if WireCheck.is_num(m.get("leaveSiteAt")):
		return float(m["leaveSiteAt"])
	return float(m["returnAt"]) - (float(m["arriveAt"]) - float(m["departAt"]))

## "gathering" (a rally's march before its departure), "outbound", "fighting" (arrived, no result yet) or "returning" (has a result).
## A harvest is "outbound", then "at_site" until it leaves, then "returning" whatever its outcome says.
static func stage(m: Dictionary, now: float) -> String:
	if stays(m):
		if now < float(m["arriveAt"]):
			return "outbound"
		return "at_site" if now < leave_at(m) else "returning"
	if m.get("outcome") != null:
		return "returning"
	if m.get("rallyId") != null and now < float(m["departAt"]):
		return "gathering"
	return "outbound" if now < float(m["arriveAt"]) else "fighting"

static func _fraction(from: float, to: float, now: float) -> float:
	if to <= from:
		return 1.0
	return minf(1.0, maxf(0.0, (now - from) / (to - from)))

## {"leg": "outbound"|"at_site"|"returning"|"done", "x", "y", "f" (how far along its leg, 0..1)}: the column's tile coordinates (tile middles are +0.5) for a march with
## from, to, departAt, arriveAt and returnAt. Out until arriveAt, back until returnAt, then gone (at its start). A harvest waits at its
## site ("at_site", on the site tile) from arriveAt to leaveSiteAt, and walks back from there.
static func position(m: Dictionary, now: float) -> Dictionary:
	var fx := float(m["from"]["x"])
	var fy := float(m["from"]["y"])
	var tx := float(m["to"]["x"])
	var ty := float(m["to"]["y"])
	if now >= float(m["returnAt"]):
		return {"leg": "done", "x": fx, "y": fy, "f": 1.0}
	if now < float(m["arriveAt"]):
		var f := _fraction(float(m["departAt"]), float(m["arriveAt"]), now)
		return {"leg": "outbound", "x": fx + (tx - fx) * f, "y": fy + (ty - fy) * f, "f": f}
	var back_from := float(m["arriveAt"])
	if stays(m):
		back_from = leave_at(m)
		if now < back_from:
			return {"leg": "at_site", "x": tx, "y": ty, "f": 0.0}
	var g := _fraction(back_from, float(m["returnAt"]), now)
	return {"leg": "returning", "x": tx + (fx - tx) * g, "y": ty + (fy - ty) * g, "f": g}

## How far along what it does now a march is, 0 to 1: gathering, on the way, at its site or coming home. A fight fills it.
static func share(m: Dictionary, now: float) -> float:
	match stage(m, now):
		"outbound":
			return _fraction(float(m["departAt"]), float(m["arriveAt"]), now)
		"at_site":
			return _fraction(float(m["arriveAt"]), leave_at(m), now)
		"returning":
			return _fraction(leave_at(m) if stays(m) else float(m["arriveAt"]), float(m["returnAt"]), now)
		"fighting":
			return 1.0
	return 0.0

## Whether the fight marker shows at the target now. A harvest is no fight.
static func battle_flash(m: Dictionary, now: float) -> bool:
	if stays(m):
		return false
	return now >= float(m["arriveAt"]) and now < float(m["arriveAt"]) + BATTLE_FLASH_MS

## The list's rows for the base's own marches, without one that is already home (`now` is past its return: the server brings a march home
## lazily, so the base the client holds can still list it; Phaser advances the state itself, a thin client just leaves it out): {id, kind ("" when the level is unknown; a site kind for a harvest), level, heroes (ids, lead first), stage,
## result ("" until the battle, always "" for a harvest), time_key ("" for fighting), ms (to departure, arrival, leaving the site or return),
## harvest (bool), resource (the id a harvest brings in, "" otherwise), recallable (a harvest at its site before its leave time)}.
static func rows(marches: Array, now: float) -> Array:
	var out: Array = []
	for m: Dictionary in marches:
		if now >= float(m["returnAt"]):
			continue
		var st := stage(m, now)
		if is_harvest(m):
			out.append(_harvest_row(m, st, now))
			continue
		if is_guard(m):
			out.append(_guard_row(m, st, now))
			continue
		if is_work(m):
			out.append(_work_row(m, st, now))
			continue
		var def: Variant = TileModel.npc_def(int(m["target"]["level"]))
		var heroes: Array = []
		if m.get("heroes") is Dictionary:
			heroes.append(String(m["heroes"]["lead"]))
			for d: Variant in m["heroes"].get("deputies", []):
				heroes.append(String(d))
		var time_key := ""
		var ms := 0.0
		match st:
			"gathering":
				time_key = "march.departsIn"
				ms = float(m["departAt"]) - now
			"outbound":
				time_key = "march.arrivesIn"
				ms = float(m["arriveAt"]) - now
			"returning":
				time_key = "march.returnsIn"
				ms = float(m["returnAt"]) - now
		out.append({
			"id": String(m["id"]), "kind": String(def["kind"]) if def != null else "", "level": int(m["target"]["level"]),
			"heroes": heroes, "stage": st,
			"result": String(m["outcome"]["result"]) if m.get("outcome") is Dictionary else "",
			"time_key": time_key, "ms": ms, "harvest": false, "resource": "", "recallable": false,
		}.merged({"capital": true} if m.get("capital") == true else {}))
	return out

## A harvest's row: the site's kind (its name is the title), the resource it brings, no result and no hero line.
static func _harvest_row(m: Dictionary, st: String, now: float) -> Dictionary:
	var kind := String(m["siteId"]).get_slice(":", 0)
	var time_key := ""
	var ms := 0.0
	match st:
		"outbound":
			time_key = "march.arrivesIn"
			ms = float(m["arriveAt"]) - now
		"at_site":
			time_key = "march.leavesSiteIn"
			ms = leave_at(m) - now
		_:
			time_key = "march.returnsIn"
			ms = float(m["returnAt"]) - now
	return {
		"id": String(m["id"]), "kind": kind, "level": 0, "heroes": [], "stage": st, "result": "",
		"time_key": time_key, "ms": ms, "harvest": true, "resource": SitesModel.kind_resource(kind),
		"recallable": st == "at_site" and now < leave_at(m),
	}

## A guard's row: whose camp it stands in (`friend`), and the time until it is there or home.
static func _guard_row(m: Dictionary, st: String, now: float) -> Dictionary:
	return {
		"id": String(m["id"]), "kind": "", "level": 0, "heroes": [], "stage": st, "result": "", "friend": String(m["guard"].get("handle", "")),
		"time_key": "march.arrivesIn" if st == "outbound" else "march.returnsIn", "ms": float(m["arriveAt" if st == "outbound" else "returnAt"]) - now,
		"harvest": false, "resource": "", "recallable": false,
	}

## A row for workers: which building, and the time until they are there, done, or home (none while they wait for others).
static func _work_row(m: Dictionary, st: String, now: float) -> Dictionary:
	var done := float(m["work"].get("finishAt", -1.0))
	var key := "march.arrivesIn"
	var ms := float(m["arriveAt"]) - now
	if st == "at_site":
		key = "together.doneIn" if done > 0.0 else ""
		ms = done - now
	elif st == "returning":
		key = "march.returnsIn"
		ms = float(m["returnAt"]) - now
	return {
		"id": String(m["id"]), "kind": "", "level": 0, "heroes": [], "stage": st, "result": "", "work": String(m["work"]["building"]),
		"time_key": key, "ms": ms, "harvest": false, "resource": "", "recallable": false,
	}
