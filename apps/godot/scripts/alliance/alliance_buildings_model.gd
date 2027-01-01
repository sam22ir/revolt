class_name AllianceBuildingsModel
extends RefCounted
## The alliance buildings as the server reported them (alliance.buildings and alliance.territory): what can be started, how far each
## build is, what a donation may give, how many workers may be sent and which buildings an HQ move would lose. Plain functions. The
## server decides every rule and checks each action again; the numbers come from Balance (balance.json), never typed here.

const STATUS_BUILDING := "building"
const STATUS_DONE := "done"
const MARKER_BUILDING := "building"
const MARKER_DONE := "done"
const MARKER_INACTIVE := "inactive"
const LOCK_NONE := ""
const LOCK_DONATE := "donate_first"
const LOCK_NOTHING := "nothing"
const LOCK_DONE := "done"

## Every building id, in the order the rules list them (the first era's first).
static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in Balance.data().get("allianceBuildingIds", []):
		out.append(String(id))
	return out

## A building's balance row (era, donation, workers, radius, perk), or {} for an unknown id.
static func def_of(building: String) -> Dictionary:
	var table: Dictionary = Balance.data().get("allianceBuildings", {})
	var row: Variant = table.get(LANTERN + "_1" if building == LANTERN else building, {})
	return row if row is Dictionary else {}

const LANTERN := "lantern"

## A lantern post: "lantern" is the next one to place, "lantern_3" one that has its place.
static func is_lantern(building: String) -> bool:
	return building.begins_with(LANTERN)

## The name of a building, or of the lantern by its number.
static func name_of(building: String) -> String:
	if is_lantern(building) and building != LANTERN:
		return Loc.t("together.lantern.post", {"count": Fmt.amount(Fmt.lang(), building.trim_prefix(LANTERN + "_").to_int())})
	return Loc.t("alliance.buildingDef.%s.name" % building)

## The kinds of an era that take a place in the village (all but the lanterns).
static func village_ids(era: String) -> Array[String]:
	return ids().filter(func(id: String) -> bool: return era_of(id) == era and not is_lantern(id))

## The era that offers a building ("liberation" or "modern"), or "" for an unknown id.
static func era_of(building: String) -> String:
	return String(def_of(building).get("era", ""))

## The buildings of `era` the alliance has not started yet. `built` is the view's buildings list (each has a `building` id).
static func startable(era: String, built: Array) -> Array[String]:
	var taken := {}
	for b: Variant in built:
		if b is Dictionary:
			taken[String(b.get("building", ""))] = true
	var out: Array[String] = []
	for id: String in ids():
		if era_of(id) == era and not taken.has(id) and not is_lantern(id):
			out.append(id)
	return out

## The worker troop of an era: the one that carries worker strength (infantry, or trucks in the modern era).
static func worker_troop(era: String) -> String:
	var table: Dictionary = Balance.data().get("allianceWorkerTroop", {})
	return String(table.get(era, "infantry"))

## The side of the square map (tiles run 0 to size - 1), for the spot steppers.
static func map_size() -> int:
	var map: Dictionary = Balance.data().get("map", {})
	return int(map.get("size", 0))

## A dictionary of whole numbers from a view's per-resource map; anything that is not a number is left out.
static func ints(source: Variant) -> Dictionary:
	var out := {}
	if source is Dictionary:
		for k: Variant in source:
			var v: Variant = source[k]
			if v is int or v is float:
				out[String(k)] = int(v)
	return out

## Progress of one building as the screen shows it: donation given against needed (per resource and in total), the donation share
## (0 to 1), the worker strength delivered, needed and on the way, and the switches the buttons follow.
static func progress(b: Dictionary) -> Dictionary:
	var need := ints(b.get("donationNeed", {}))
	var donated := ints(b.get("donated", {}))
	var total := 0
	var given := 0
	for r: String in need:
		total += need[r]
		given += mini(int(donated.get(r, 0)), need[r])
	var workers := int(b.get("workers", 0))
	var workers_need := int(b.get("workersNeed", 0))
	return {
		"donation_given": given,
		"donation_total": total,
		"donation_fraction": 1.0 if total <= 0 else float(given) / float(total),
		"donation_met": given >= total,
		"workers": workers,
		"workers_need": workers_need,
		"workers_on_way": int(b.get("workersOnWay", 0)),
		"workers_fraction": 1.0 if workers_need <= 0 else clampf(float(workers) / float(workers_need), 0.0, 1.0),
		"done": String(b.get("status", "")) == STATUS_DONE,
	}

## What is still missing of a building's donation, per resource (never below zero).
static func donation_left(b: Dictionary) -> Dictionary:
	var need := ints(b.get("donationNeed", {}))
	var donated := ints(b.get("donated", {}))
	var out := {}
	for r: String in need:
		out[r] = maxi(0, need[r] - int(donated.get(r, 0)))
	return out

## What a donation of `offer` gives, per resource: cut to what the build still needs and to what the donor `held`. Zero where nothing goes.
static func donate_amounts(b: Dictionary, offer: Dictionary, held: Dictionary) -> Dictionary:
	var left := donation_left(b)
	var out := {}
	for r: String in left:
		out[r] = maxi(0, mini(int(offer.get(r, 0)), mini(left[r], int(held.get(r, 0)))))
	return out

## The sum of the amounts of a per-resource dictionary.
static func total_of(amounts: Dictionary) -> int:
	var sum := 0
	for r: String in amounts:
		sum += int(amounts[r])
	return sum

## Members may give while the building is being built and its donation is not complete.
static func can_donate(b: Dictionary) -> bool:
	return String(b.get("status", "")) == STATUS_BUILDING and not bool(progress(b)["donation_met"])

## How many more soldiers find work on it: the most it has room for (more than it asks, and quicker with them), less those there and on the way.
static func workers_wanted(b: Dictionary) -> int:
	var p := progress(b)
	return maxi(0, int(b.get("workersMax", p["workers_need"])) - int(p["workers"]) - int(p["workers_on_way"]))

## How much of the work is done by `now`, 0 to 1 (rules alliance-work.ts): what was counted last, and what those at the site did since.
static func work_share(b: Dictionary, now: float) -> float:
	var whole := float(b.get("work", 0.0))
	if whole <= 0.0:
		return 0.0
	var since := maxf(0.0, now - float(b["workAt"])) if WireCheck.is_num(b.get("workAt")) else 0.0
	return clampf((float(b.get("workDone", 0.0)) + int(b.get("workers", 0)) * since) / whole, 0.0, 1.0)

## How long the rest of the work takes with `soldiers` at it, in ms; INF with nobody.
static func time_with(b: Dictionary, soldiers: int, now: float) -> float:
	return INF if soldiers <= 0 else (1.0 - work_share(b, now)) * float(b.get("work", 0.0)) / minf(soldiers, float(b.get("workersMax", soldiers)))

## What a building under way wants next: "supplies", "soldiers" (nobody is at it or coming), "coming" or "building"; "done" once it stands.
static func step_of(b: Dictionary) -> String:
	if String(b.get("status", "")) == STATUS_DONE:
		return "done"
	if can_donate(b):
		return "supplies"
	if int(b.get("workers", 0)) > 0:
		return "building"
	return "coming" if int(b.get("workersOnWay", 0)) > 0 else "soldiers"

## The squares a building stands on (rules alliance-footprint.ts): `building` two by two with its own tile the first corner, a lantern one.
static func span_of(building: String) -> int:
	return 1 if is_lantern(building) else int(Balance.data()["map"]["allianceBuildingSpan"])

static func ground_of(building: String, tile: Vector2i) -> Rect2i:
	return Rect2i(tile, Vector2i.ONE * span_of(building))

## The headquarters' squares round its own tile.
static func hq_ground(tile: Vector2i) -> Rect2i:
	var span := int(Balance.data()["map"]["hqSpan"])
	return Rect2i(tile - Vector2i.ONE * (span / 2), Vector2i.ONE * span)

## The middle of some squares, in the map's world px.
static func middle_of(ground: Rect2i) -> Vector2:
	return Iso.tile_to_world(ground.position.x + ground.size.x * 0.5, ground.position.y + ground.size.y * 0.5)

static func centre_of(b: Dictionary) -> Vector2:
	return middle_of(ground_of(String(b["building"]), Vector2i(int(b["x"]), int(b["y"]))))

## Workers may be sent once the donation is complete, while the build still wants some.
static func can_send_workers(b: Dictionary) -> bool:
	return send_lock(b) == LOCK_NONE

## Why workers cannot be sent to a build now: LOCK_DONE, LOCK_DONATE (donation not complete), LOCK_NOTHING (none wanted), or LOCK_NONE
## when they can. The Send button is always shown; a lock is its disabled reason (locale alliance.buildings.sendLock.<lock>).
static func send_lock(b: Dictionary) -> String:
	if String(b.get("status", "")) == STATUS_DONE:
		return LOCK_DONE
	if not bool(progress(b)["donation_met"]):
		return LOCK_DONATE
	if workers_wanted(b) <= 0:
		return LOCK_NOTHING
	return LOCK_NONE

## The most workers one member may send now: what the build wants, and the worker troops at home.
static func workers_max(b: Dictionary, troops_home: int) -> int:
	return mini(workers_wanted(b), maxi(0, troops_home))

## The alliance level, its donation points, the points the next level needs (-1 at the top level) and the building slots used and
## allowed. The server sends level, donationPoints and buildingSlots; the next threshold is the balance table's, never typed here.
static func level_summary(alliance: Dictionary) -> Dictionary:
	var levels: Array = Balance.data().get("allianceLevels", [])
	var level := int(alliance.get("level", 1))
	var built: Array = alliance.get("buildings") if alliance.get("buildings") is Array else []
	var next := -1
	if level >= 1 and level < levels.size():
		next = int(levels[level]["donationPoints"])
	return {
		"level": level,
		"points": int(alliance.get("donationPoints", 0)),
		"next_points": next,
		"slots_used": built.filter(func(b: Variant) -> bool: return b is Dictionary and not is_lantern(String(b.get("building", "")))).size(),
		"slots_total": int(alliance.get("buildingSlots", 1)),
	}

## The state a building's marker and row show: "inactive" while cut off from the HQ, else "done" or "building".
static func marker_state(b: Dictionary) -> String:
	if not bool(b.get("active", true)):
		return MARKER_INACTIVE
	return MARKER_DONE if String(b.get("status", "")) == STATUS_DONE else MARKER_BUILDING

## When the soldiers at a build will be done (epoch ms), or -1 while nobody is there.
static func finish_at(b: Dictionary) -> float:
	return float(b["finishAt"]) if WireCheck.is_num(b.get("finishAt")) and String(b.get("status", "")) == STATUS_BUILDING else -1.0

## The workers out for the alliance's builds as marches (MarchesModel): on their way, then at the site until it is done, then home. `work`
## names the building and says when they will be done (-1 while others are still awaited).
static func work_marches(alliance: Variant) -> Array:
	var out: Array = []
	for b: Variant in alliance.get("buildings", []) if alliance is Dictionary and alliance.get("buildings") is Array else []:
		if not b is Dictionary or not b.get("marches") is Array:
			continue
		var done := finish_at(b)
		for m: Dictionary in b["marches"]:
			var leg := float(m["arriveAt"]) - float(m["departAt"])
			var site := {"x": int(b["x"]), "y": int(b["y"])}
			out.append({
				"id": String(m["id"]), "mine": bool(m["mine"]), "from": m["from"], "to": site, "target": {"npcId": "", "level": 0, "x": site["x"], "y": site["y"]}, "troops": {"infantry": int(m["count"])},
				"departAt": float(m["departAt"]), "arriveAt": float(m["arriveAt"]), "returnAt": (done if done > 0.0 else float(m["arriveAt"]) + WAIT_MS) + leg,
				"work": {"building": String(b["building"]), "finishAt": done}, "outcome": null,
			})
	return out

## Longer than anyone waits for the last worker.
const WAIT_MS := 3.0e10

## The next moment after `since` at which something of the village is due (workers arrive, a build is done), or -1.
static func next_due(alliance: Variant, since: float) -> float:
	var due := -1.0
	var raid: Variant = alliance.get("raid") if alliance is Dictionary else null
	if raid is Dictionary and WireCheck.is_num(raid.get("at")) and float(raid["at"]) > since:
		due = float(raid["at"])
	for b: Variant in alliance.get("buildings", []) if alliance is Dictionary and alliance.get("buildings") is Array else []:
		if not b is Dictionary:
			continue
		var times: Array = [finish_at(b)]
		for m: Variant in b.get("marches", []) if b.get("marches") is Array else []:
			times.append(float(m["arriveAt"]))
		for t: float in times:
			if t > since and (due < 0.0 or t < due):
				due = t
	return due

## What of the buildings changes the player's own camp: when it does, the camp is read again (workers home, a new bonus).
static func news_key(alliance: Variant) -> String:
	if not alliance is Dictionary or not alliance.get("buildings") is Array:
		return ""
	return "|".join(PackedStringArray((alliance["buildings"] as Array).map(func(b: Variant) -> String: return "%s:%s:%d" % [b.get("building"), b.get("status"), int(b.get("level", 0))])))

## The highest level a building can be raised to.
static func max_level(building := "") -> int:
	var own: Variant = def_of(building).get("maxLevel")
	if WireCheck.is_num(own):
		return int(own)
	return int((Balance.data().get("allianceBuildingGrowth", {}) as Dictionary).get("maxLevel", 1))

static func _perk(building: String) -> Dictionary:
	var perk: Variant = def_of(building).get("perk")
	return perk if perk is Dictionary else {}

## What a building gives at `level` (its perk's value), 0 for level 0.
static func gives(building: String, level: int) -> float:
	var values: Array = _perk(building).get("values", [])
	return 0.0 if level < 1 or values.is_empty() else float(values[mini(level, values.size()) - 1])

## A building's sentence at `level`: what every member gets from it.
static func effect_text(building: String, level: int) -> String:
	return Loc.t("alliance.buildingDef.%s.effect" % (LANTERN if is_lantern(building) else building), {} if _perk(building).is_empty() else PerkText.vars(String(_perk(building).get("stat", "")), gives(building, level)))

## The resources and workers level 1 of a building asks.
static func first_need(building: String) -> Dictionary:
	return ints(def_of(building).get("donation", {}))

## Why a standing building cannot be raised now: "" when the leader may, "top" at the highest level, "alliance" while the alliance's own
## level is not above it, "busy" while it is being built or raised.
static func raise_lock(b: Dictionary, alliance_level: int) -> String:
	if String(b.get("status", "")) != STATUS_DONE:
		return "busy"
	var level := int(b.get("level", 1))
	if level >= max_level(String(b.get("building", ""))):
		return "top"
	return "alliance" if level >= alliance_level else ""

## The building ids an HQ move would lose, from a `buildings_will_be_lost` refusal (`buildings`, ids), in the server's order.
static func lost_ids(refusal: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var list: Variant = refusal.get("buildings", [])
	if list is Array:
		for id: Variant in list:
			if id is String:
				out.append(id)
	return out

## The territory tiles of the alliance view as Vector2i; malformed entries are dropped.
static func territory_tiles(territory: Variant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if territory is Array:
		for t: Variant in territory:
			if t is Dictionary and (t.get("x") is int or t.get("x") is float) and (t.get("y") is int or t.get("y") is float):
				out.append(Vector2i(int(t["x"]), int(t["y"])))
	return out
