class_name MarchesModel
extends RefCounted
## Where each march is and what the list says about it, as `marchStage` (ui/marches-list.ts) and `marchPosition` (scene/world-layout.ts)
## work it out from the timestamps alone (golden cases in data/marches-fixtures.json). Pure functions of (march, now): nothing ticks.

## How long the map shows the fight at the target after a column arrives, and the unloading at a village.
const FIGHT_MS := 7600.0
const UNLOAD_MS := 5200.0

## A harvest march holds a resource site (`siteId`, docs/resource-sites-plan.md): no battle, its own stages and no result text.
static func is_harvest(m: Dictionary) -> bool:
	return String(m.get("siteId", "")) != ""

## Fighters lent to a friend's camp (`guard`: whose, and until when): they stand there and walk home, and never fight for the march's sake.
static func is_guard(m: Dictionary) -> bool:
	return m.get("guard") is Dictionary

## Help on its way to a village (`aid`: what it needs, or in the base's own list what was sent): nobody fights there.
static func is_aid(m: Dictionary) -> bool:
	return m.get("aid") is Dictionary or String(m.get("aid", "") if m.get("aid") is String else "") != ""

## What the village needed: "food", "funds", "care" or "labor".
static func need_of(m: Dictionary) -> String:
	return String(m["aid"].get("need", "")) if m.get("aid") is Dictionary else String(m.get("aid", ""))

## A march that stays at its goal for a while before it comes home.
static func stays(m: Dictionary) -> bool:
	return is_harvest(m) or is_guard(m) or is_work(m) or is_tents(m) or is_aid(m)

## The fighters of the expedition on their way to their tents or home from them (ExpeditionModel.march): a march to one place, and no fight.
static func is_tents(m: Dictionary) -> bool:
	return String(m.get("id", "")).begins_with("tents")

## The id the player's own list knows a march of the map by: the expedition's road has one of its own there.
static func own_id(m: Dictionary) -> String:
	return ExpeditionModel.ID if is_tents(m) else String(m.get("id", ""))

## Called back on its way out: it never reached its goal.
static func turned(m: Dictionary) -> bool:
	return m.get("turned") == true

## Soldiers building for the alliance (`work`: which building): there until it is done.
static func is_work(m: Dictionary) -> bool:
	return m.get("work") is Dictionary

## Soldiers at a building whose work is not done: nobody knows yet when they come home, and `returnAt` only says "long after any build".
static func open_ended(m: Dictionary) -> bool:
	return is_work(m) and m.get("outcome") == null and not WireCheck.is_num(m.get("leaveSiteAt"))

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

## Whether its fighters are still in their camp: a rally that gathers leaves only when the gathering ends.
static func waits(m: Dictionary, now: float) -> bool:
	return now < float(m["departAt"])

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
	var back_from := leave_at(m) if stays(m) or WireCheck.is_num(m.get("leaveSiteAt")) else float(m["arriveAt"])
	if stays(m) and now < back_from:
		return {"leg": "at_site", "x": tx, "y": ty, "f": 0.0}
	var g := _fraction(back_from, float(m["returnAt"]), now)
	return {"leg": "returning", "x": tx + (fx - tx) * g, "y": ty + (fy - ty) * g, "f": g}

## How far along what it does now a march is, 0 to 1: gathering, on the way, at its site or coming home. A fight fills it.
static func share(m: Dictionary, now: float) -> float:
	# In their tents nothing runs out.
	if is_tents(m) and stage(m, now) == "at_site":
		return 1.0
	match stage(m, now):
		"outbound":
			return _fraction(float(m["departAt"]), float(m["arriveAt"]), now)
		"at_site":
			return _fraction(float(m["arriveAt"]), leave_at(m), now)
		"returning":
			return _fraction(leave_at(m) if stays(m) or WireCheck.is_num(m.get("leaveSiteAt")) else float(m["arriveAt"]), float(m["returnAt"]), now)
		"fighting":
			return 1.0
	return 0.0

## Whether the fight shows at the target now. Harvests, builders and help for a village fight nobody.
static func battle_flash(m: Dictionary, now: float) -> bool:
	if stays(m) or turned(m):
		return false
	return now >= float(m["arriveAt"]) and now < float(m["arriveAt"]) + hold_ms(m)

## How long a column is seen at its target before it is seen on the way home: the fight, or the unloading. A short way home keeps most of its time.
static func hold_ms(m: Dictionary) -> float:
	var leave := leave_at(m) if stays(m) else float(m["arriveAt"])
	return minf(FIGHT_MS if not stays(m) else UNLOAD_MS, maxf(0.0, (float(m["returnAt"]) - leave) * 0.45))

## Where the map shows a march: `position`, but a fight and an unloading take the time they are seen to take. It leaves a little late, walks a
## little faster and is home when the server says.
static func seen(m: Dictionary, now: float) -> Dictionary:
	var at := position(m, now)
	if at["leg"] != "returning" or turned(m) or is_harvest(m) or is_guard(m) or is_work(m) or is_tents(m):
		return at
	var leave := leave_at(m) if is_aid(m) else float(m["arriveAt"])
	var hold := hold_ms(m)
	if now < leave + hold:
		return {"leg": "at_site", "x": float(m["to"]["x"]), "y": float(m["to"]["y"]), "f": 0.0}
	var f := _fraction(leave + hold, float(m["returnAt"]), now)
	at["f"] = f
	at["x"] = lerpf(float(m["to"]["x"]), float(m["from"]["x"]), f)
	at["y"] = lerpf(float(m["to"]["y"]), float(m["from"]["y"]), f)
	return at

## Every march of the player's: those of the base's `state`, its soldiers at the alliance's buildings with what `crews` (the alliance's view of
## them) says of when they will be done, and the expedition.
static func own(state: Dictionary, crews: Array, now: float) -> Array:
	var done := {}
	for c: Dictionary in crews:
		if c["mine"]:
			done[String(c["id"])] = c
	var out: Array = []
	for m: Dictionary in state.get("marches", []):
		var crew: Dictionary = done.get(String(m["id"]), {})
		done.erase(String(m["id"]))
		out.append(m if crew.is_empty() or m.get("outcome") != null else m.merged({"work": crew["work"]}, true))
	# Sent before soldiers at a building were a march of the camp.
	out.append_array(done.values())
	var tents := ExpeditionModel.march(ExpeditionModel.of(state))
	if not tents.is_empty() and now < float(tents["returnAt"]):
		out.append(tents)
	return out

## The list's rows for the base's own marches, without one that is already home (`now` is past its return: the server brings a march home
## lazily, so the base the client holds can still list it; Phaser advances the state itself, a thin client just leaves it out): {id, kind ("" when the level is unknown; a site kind for a harvest), level, heroes (ids, lead first), stage,
## result ("" until the battle, always "" for a harvest), time_key ("" for fighting), ms (to departure, arrival, leaving the site or return),
## harvest (bool), resource (the id a harvest brings in, "" otherwise), recallable (a harvest at its site before its leave time)}.
static func rows(marches: Array, now: float) -> Array:
	return _rows(marches, now).map(func(r: Dictionary) -> Dictionary: return _with_orders(r, _of(marches, String(r["id"])), now))

static func _of(marches: Array, id: String) -> Dictionary:
	for m: Dictionary in marches:
		if String(m["id"]) == id:
			return m
	return {}

## What the player may tell the march now: `can_hasten` while it walks, `can_recall` while it can still turn back or leave its goal. A rally, a
## strike on the capital and the fighters lent to a friend take no orders on their way out (rules: march-orders.ts). `fighters` is how many walk.
static func _with_orders(r: Dictionary, m: Dictionary, now: float) -> Dictionary:
	var fixed: bool = m.get("rallyId") != null or m.get("capital") == true or is_guard(m)
	var st := String(r["stage"])
	var fighters := 0
	for n: Variant in (m.get("troops", {}) as Dictionary).values():
		fighters += int(n)
	r["fighters"] = fighters
	r["turned"] = turned(m)
	if r["turned"]:
		# It met nobody: no news of a fight.
		r["result"] = ""
	r["can_hasten"] = st == "returning" or (st == "outbound" and not fixed)
	r["can_recall"] = not fixed and (st == "outbound" and m.get("homeward") != true or (st == "at_site" and (is_work(m) or is_tents(m) or (is_harvest(m) and now < leave_at(m)))))
	return r

static func _rows(marches: Array, now: float) -> Array:
	var out: Array = []
	for m: Dictionary in marches:
		if now >= float(m["returnAt"]):
			continue
		var st := stage(m, now)
		if is_tents(m):
			out.append(_tents_row(m, st, now))
			continue
		if is_harvest(m):
			out.append(_harvest_row(m, st, now))
			continue
		if is_guard(m):
			out.append(_guard_row(m, st, now))
			continue
		if is_work(m):
			out.append(_work_row(m, st, now))
			continue
		if is_aid(m):
			out.append(_aid_row(m, st, now))
			continue
		var def: Variant = TileModel.npc_def(int(m["target"]["level"]))
		var heroes := _heroes_of(m)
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

## The expedition's row: on the way to the tents, in them, or on the way home.
static func _tents_row(m: Dictionary, st: String, now: float) -> Dictionary:
	var home: bool = m.get("homeward") == true
	return {
		"id": String(m["id"]), "kind": "", "level": 0, "heroes": [], "stage": "returning" if home and st == "outbound" else st, "result": "", "tents": true,
		"time_key": "" if st == "at_site" else ("march.returnsIn" if home else "march.arrivesIn"), "ms": float(m["arriveAt"]) - now,
		"harvest": false, "resource": "", "recallable": false,
	}

## A row for help on its way to a village: which village (`village`, its kind) and what it brings (`need`), and no word of a fight.
static func _aid_row(m: Dictionary, st: String, now: float) -> Dictionary:
	var key := {"outbound": "march.arrivesIn", "at_site": "march.leavesVillageIn"}.get(st, "march.returnsIn") as String
	var until := float(m["arriveAt"]) if st == "outbound" else (leave_at(m) if st == "at_site" else float(m["returnAt"]))
	return {
		"id": String(m["id"]), "kind": "", "level": 0, "heroes": _heroes_of(m), "stage": st, "result": "", "village": _village_of(m), "need": need_of(m),
		"time_key": key, "ms": until - now, "harvest": false, "resource": "", "recallable": false,
	}

## The kind of the village a march helps: a village's id ends with its number, and the kinds go round (rules village-map.ts).
static func _village_of(m: Dictionary) -> String:
	var n := String(m["aid"].get("village", "")).get_slice(":", 1) if m.get("aid") is Dictionary else ""
	var kinds: Array = Balance.data()["villages"]["kinds"]
	return String(kinds[int(n) % kinds.size()]) if n.is_valid_int() else ""

static func _heroes_of(m: Dictionary) -> Array:
	var heroes: Array = []
	if m.get("heroes") is Dictionary:
		heroes.append(String(m["heroes"]["lead"]))
		for d: Variant in m["heroes"].get("deputies", []):
			heroes.append(String(d))
	return heroes

## A row for soldiers who build: which building, and the time until they are there, done, or home (none while they wait for others).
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
