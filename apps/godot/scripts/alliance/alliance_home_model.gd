class_name AllianceHomeModel
extends RefCounted
## What of the alliance wants the player now, as cards in the order they matter: chests, friends to help, a job friends could shorten, the
## village's builds, a lesson to give to. Pure functions of the alliance view, the open help requests and the base; the server decides.

## [{id, icon, title, sub, names (player names, drawn after `sub`), go (the button's words), what (what the button is about)}]
static func cards(alliance: Dictionary, help: Array, state: Dictionary, now: float) -> Array:
	var lang := Fmt.lang()
	var out: Array = []
	var leader := String(alliance.get("myRank", "")) == "leader"
	if not alliance.get("hq") is Dictionary:
		out.append(_card("hq", "base", Loc.t("together.noHq"), Loc.t("together.noHqLeader" if leader else "together.noHqMember"), Loc.t("together.place") if leader else ""))
	var raid := LanternModel.raid(alliance, now)
	if not raid.is_empty():
		out.append(_card("raid", "lantern", Loc.t("together.raidCard"), Loc.t("together.lantern.raidDone") if raid["held"] else Loc.t("together.lantern.raidWins", {"count": Fmt.amount(lang, raid["wins"]), "max": Fmt.amount(lang, raid["need"])}), Loc.t("goto.look"), String(raid["post"])))
	var chests := chests_of(alliance)
	if not chests.is_empty():
		var card := _card("chests", "gift", Loc.t("together.chests", {"count": Fmt.amount(lang, chests.size())}), Loc.t("together.chestsFrom"), Loc.t("together.chestsOpen"))
		card["names"] = winners(chests)
		out.append(card)
	var waiting := HelpModel.open_requests(help, int(now)).filter(HelpModel.can_give)
	if not waiting.is_empty():
		out.append(_card("help_all", "lend_hand", Loc.t("together.helpAll", {"count": Fmt.amount(lang, waiting.size())}), Loc.t("together.helpAllHint"), Loc.t("together.helpAllGo")))
	var jobs := askable(alliance, help, state, now)
	if not jobs.is_empty():
		out.append(_card("ask", "hourglass", jobs_text(jobs, state, now), Loc.t("together.askHint"), Loc.t("help.ask"), ",".join(PackedStringArray(jobs))))
	for b: Dictionary in builds_in_need(alliance, int((state.get("troops", {}) as Dictionary).get(AllianceBuildingsModel.worker_troop(Loc.era_id if Loc.era_id != "" else "liberation"), 0))):
		var id := String(b["building"])
		var met := bool(AllianceBuildingsModel.progress(b)["donation_met"])
		out.append(_card("build", "hammer", AllianceBuildingsModel.name_of(id),
			Loc.t("together.buildWorkers", {"count": Fmt.amount(lang, AllianceBuildingsModel.workers_wanted(b))}) if met else Loc.t("together.buildDonate"),
			Loc.t("alliance.buildings.sendWorkers" if met else "alliance.buildings.donate"), id))
	if leader:
		# One at a time: the lowest first, so the page stays short.
		var ready := _buildings(alliance).filter(func(b: Dictionary) -> bool: return AllianceBuildingsModel.raise_lock(b, int(alliance.get("level", 1))) == "")
		ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("level", 1)) < int(b.get("level", 1)))
		for b: Dictionary in ready.slice(0, 1):
			out.append(_card("raise", "upgrade", AllianceBuildingsModel.name_of(String(b["building"])), Loc.t("together.raiseReady", {"level": Fmt.amount(lang, int(b.get("level", 1)) + 1)}), Loc.t("goto.look"), String(b["building"])))
	var left := gives_left(alliance)
	if left > 0 and not open_lessons(alliance).is_empty():
		out.append(_card("give", "book", Loc.t("together.giveTitle"), Loc.t("together.giveHint", {"count": Fmt.amount(lang, left)}), Loc.t("together.giveGo")))
	return out

static func _card(id: String, icon: String, title: String, sub: String, go: String, what := "") -> Dictionary:
	return {"id": id, "icon": icon, "title": title, "sub": sub, "names": "", "go": go, "what": what}

## What a card shows, without the running time, so the list is only made again when something else changed.
static func key_of(cards_now: Array) -> String:
	return "|".join(cards_now.map(func(c: Dictionary) -> String: return "%s:%s:%s:%s" % [c["id"], c["what"], c["title"] if c["id"] != "ask" else "", c["sub"]]))

static func chests_of(alliance: Dictionary) -> Array:
	return (alliance["chests"] as Array).filter(func(c: Variant) -> bool: return c is Dictionary and c.get("reward") is Dictionary) if alliance.get("chests") is Array else []

## Whose wins the chests are from, each name once, three at most.
static func winners(chests: Array) -> String:
	var names: Array = []
	for c: Dictionary in chests:
		var who := Loc.t("together.chestLantern") if c.get("kind") == "lantern" else String(c.get("handle", ""))
		if not names.has(who):
			names.append(who)
	return ("، " if Fmt.lang() == "ar" else ", ").join(PackedStringArray(names.slice(0, 3))) + ("…" if names.size() > 3 else "")

## Everything in the chests put together, as reward items (LiveModel.items).
static func chest_items(chests: Array) -> Array:
	var out: Array = []
	for c: Dictionary in chests:
		for item: Dictionary in LiveModel.items(c["reward"]):
			var same := out.filter(func(o: Dictionary) -> bool: return o["kind"] == item["kind"] and o.get("id") == item.get("id"))
			if same.is_empty():
				out.append(item.duplicate())
			else:
				same[0]["amount"] = int(same[0]["amount"]) + int(item["amount"])
	return out

## The jobs friends could shorten, with the time each still takes.
static func jobs_text(jobs: Array, state: Dictionary, now: float) -> String:
	return "\n".join(PackedStringArray(jobs.map(func(kind: String) -> String: return "%s · %s" % [Loc.t("help.kind." + kind), Fmt.duration(float(_job(state, kind)["endsAt"]) - now)])))

const JOBS := {"upgrade": "queue", "upgrade2": "queue2", "training": "training", "healing": "healing"}
## A job this near its end is not worth a call.
const ASK_FROM_MS := 60_000.0

static func _job(state: Dictionary, kind: String) -> Variant:
	return state.get(JOBS[kind])

## The running jobs the alliance was not asked about yet.
static func askable(alliance: Dictionary, help: Array, state: Dictionary, now: float) -> Array:
	return JOBS.keys().filter(func(kind: String) -> bool:
		var job: Variant = _job(state, kind)
		return job is Dictionary and float(job["endsAt"]) - now > ASK_FROM_MS and HelpModel.can_ask(alliance, help, kind, int(now)))

static func _buildings(alliance: Dictionary) -> Array:
	return (alliance["buildings"] as Array).filter(func(b: Variant) -> bool: return b is Dictionary) if alliance.get("buildings") is Array else []

## The builds this player can do something for: one that wants supplies, or workers while there are fighters at home.
static func builds_in_need(alliance: Dictionary, home: int) -> Array:
	return _buildings(alliance).filter(func(b: Dictionary) -> bool: return AllianceBuildingsModel.can_donate(b) or (AllianceBuildingsModel.can_send_workers(b) and home > 0))

static func _today(alliance: Dictionary) -> Dictionary:
	return alliance["today"] if alliance.get("today") is Dictionary else {}

## How often the player may still give to a lesson today.
static func gives_left(alliance: Dictionary) -> int:
	if not alliance.get("lessons") is Dictionary:
		return 0
	return maxi(0, int((Balance.data()["allianceGive"] as Dictionary)["perDay"]) - int(_today(alliance).get("gives", 0)))

## What a member whose command post is at `hq` may still send today.
static func send_left(alliance: Dictionary, hq: int) -> int:
	return maxi(0, int((Balance.data()["allianceAid"] as Dictionary)["sendPerLevel"]) * maxi(1, hq) - int(_today(alliance).get("sent", 0)))

## A lesson as the page shows it: its level, the points it has, those its next level takes (-1 when learned to the end), what it gives now
## and next.
static func lesson(alliance: Dictionary, id: String) -> Dictionary:
	var points := int((alliance.get("lessons", {}) as Dictionary).get(id, 0)) if alliance.get("lessons") is Dictionary else 0
	var steps: Array = Balance.data()["allianceLessonLevels"]
	var level := steps.filter(func(p: float) -> bool: return points >= int(p)).size()
	var def: Dictionary = Balance.data()["allianceLessons"][id]
	var lock := "done" if level >= steps.size() else ("academy" if level >= lesson_top(alliance) else "")
	return {
		"lock": lock, "branch": String(def["branch"]), "first": alliance.get("firstLesson") == id,
		"id": id, "level": level, "max": steps.size(), "points": points, "from": int(steps[level - 1]) if level > 0 else 0, "next": int(steps[level]) if level < steps.size() else -1,
		"stat": String(def["stat"]), "value": float(def["perLevel"]) * level, "then": float(def["perLevel"]) * (level + 1),
	}

## The level the academy teaches to: one without an academy, one more with each level of it.
static func lesson_top(alliance: Dictionary) -> int:
	var level := 0
	for b: Dictionary in _buildings(alliance):
		if String(b.get("building", "")) == "academy":
			level = int(b.get("level", 0))
	return mini((Balance.data()["allianceLessonLevels"] as Array).size(), int(Balance.data()["allianceLessonFree"]) + level)

static func open_lessons(alliance: Dictionary) -> Array:
	return (Balance.data()["allianceLessonIds"] as Array).filter(func(id: String) -> bool: return lesson(alliance, id)["lock"] == "")

## What one giving costs, per resource, at this command post.
static func give_cost(hq: int) -> Dictionary:
	var per: Dictionary = (Balance.data()["allianceGive"] as Dictionary)["costPerLevel"]
	var out := {}
	for r: String in per:
		out[r] = int(per[r]) * maxi(1, hq)
	return out

static func can_pay(cost: Dictionary, held: Dictionary) -> bool:
	return cost.keys().all(func(r: String) -> bool: return float(held.get(r, 0.0)) >= float(cost[r]))
