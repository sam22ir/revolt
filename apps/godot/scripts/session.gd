class_name Session
extends RefCounted
## The player's base as the server last said it, and the server clock. Every reply that carries `now` syncs the clock;
## every reply that carries `state` replaces the base (the client never decides, it shows what the server returned).
## `api` is an Api (or anything with get_json, post_json and a `token`), `clock` a Clock.
##
## A 401 after the session started means the server no longer knows this token. That is reported (`auth_lost`) and nothing
## else: a new guest account would replace the player's base for good (see SessionPolicy), so only the start-up check may
## create one.

signal state_changed
## A battle report pushed on the map socket (newest first in `reports`).
signal report_received(report: Dictionary)
## The list changed (a fetch or a pushed report).
signal reports_changed
## The alliance view was fetched again (see refresh_alliance); emitted once per finished fetch round.
signal alliance_refreshed
signal auth_lost
## The server became unreachable or reachable again (see `online`).
signal connection_changed(online: bool)
## The alliance chat changed (history or a new line).
signal chat_changed
## Membership, ranks, HQ or help requests changed on the server: the alliance view should be fetched again.
signal alliance_changed
## A member asked for or gave help: a help may have shortened a job of the player's own, so the base is fetched again.
signal help_changed
## The player is in another alliance than before (or in none): the id, "" for none. The alliance feed follows this.
signal alliance_id_changed(id: String)
## Today's missions or the quest chain changed (a fetch or a claim answered).
signal missions_changed
## The store view (GET /v1/store) arrived or the wardrobe changed.
signal store_changed
## The player's account (their name) arrived or changed.
signal account_changed

const MAX_REPORTS := 20
const MAX_CHAT := 200
## A running job is asked about this long after its `endsAt`, in server time, so a reply stamped just before it is rare;
## when the server still reports the job, it is asked again every RETRY_MS, at most MAX_COMPLETION_ASKS times in all.
## While offline the base is asked for again this often (apps/client/src/main.ts RETRY_MS, last value).
const OFFLINE_RETRY_MS := 10_000
const COMPLETION_MARGIN_MS := 400
const COMPLETION_RETRY_MS := 2000
const MAX_COMPLETION_ASKS := 5

var api: Object
var clock: Clock
## Monotonic milliseconds; tests replace it.
var ticks: Callable = func() -> int: return Time.get_ticks_msec()

## The account's background (`algeria`, `vietnam`): names and texts can be overridden per background (Loc.t).
var background := ""
## Who the player is, as the server last said ({id, handle, nameChosen, nameChangeAt, background, google}); {} until then.
var account: Dictionary = {}
var _rename_pending := false
var _link_pending := false
## False after a state, intent or reports request failed (no answer, 429 or a server error); true again at the next answer, or at
## any well-formed socket frame. A 401 is `auth_lost`, not offline. The same rule as the Phaser store's status.
var online := true
var state: Dictionary = {}
var resources: Dictionary = {}
var levels: Dictionary = {}
var last_updated := 0
var liberations: Array = []
## The server's era timeline (`EraModel.parse`); {} until a state reply carries one.
var era: Dictionary = {}
## The Ash Legion raid warning ({warnAt, arriveAt, force}), or {} when none is announced (RaidModel).
var raid: Dictionary = {}
## The army sweep on its way ({warnAt, arriveAt, force, choice, moveCost, hideLoss, defeatLoss}), or {} (SweepModel).
var sweep: Dictionary = {}
## When the lookouts will see the next army they do not see yet (server ms), 0 for none in sight: only for the phone's notifications.
var sweep_notice := 0
## The camp story that waits for an answer today ({id, day}), or {} (TaleModel).
var tale: Dictionary = {}
var _sweep_asked := 0
var _sweep_pending := false
var _tale_pending := false
## The guided opening: {stage, loot}, or {} when the reply carried none (see GuideModel).
var guide: Dictionary = {}
var reports: Array = []
## The player's alliance (the view from GET /v1/alliance, or null) and the open help requests of its members (see HelpModel).
var alliance: Variant = null
var help: Array = []
## Alliance chat lines, oldest first (each {id, at, handle, rank, text}). Text is plain: render it as text, never as markup.
var chat: Array = []
## False until the first alliance answer, so the screen can say "loading" instead of "you are not in an alliance".
var alliance_known := false
## The highest chat line id the player has seen (-1 before the first history of a room: that one counts as seen, as the Phaser store).
var chat_seen := -1
var _chat_open := false

## The speed-up wallet ({speedupTokens, usedTodayMs, dailyCapMs, at}), or {} until the server has said (unknown is not zero tokens).
var wallet: Dictionary = {}
## The last StoreView (StoreModel.is_view): offers, wardrobe and whether the server can check receipts; {} until it arrives.
var store: Dictionary = {}
var _wallet_now := -1
var _speedup_pending := {}
## The gifts waiting (GiftModel), or {} until the server has said (an older one never does).
var gifts: Dictionary = {}
var _items_pending := false
var _gift_pending := false
var _hero_pending := {}
var _recruit_pending := false
var _story_pending := false
var _march_pending := false
var _rally_pending := false
var _harvest_pending := false
var _aid_pending := false
var _hq_pending := false
var _build_pending := {}
var _refreshing := false
var _alliance_refreshing := false
var _alliance_again := false
var _help_pending := {}
var _give_pending := {}
## Today's missions and the current beginner quest (the server's MissionsView), or {} until the server has said.
var missions: Dictionary = {}
var _missions_loading := false
var _missions_again := false
var _claim_pending := {}
var _refresh_again := false
var _offline_asked_at_ms := 0
var _watched := {}
## The server time of the reply that last set the base, and the one that last set the liberations. A reply stamped earlier
## than these is an older answer that arrived late (a /v1/state fetch overtaken by an intent reply) and is not applied.
var _base_now := -1
var _liberations_now := -1
var _era_now := -1
var _era_polled_ticks := -1

func _init(api_ref: Object, clock_ref: Clock) -> void:
	api = api_ref
	clock = clock_ref

## Takes a server reply: syncs the clock from its `now`, and the base from its `state` when it has one. A reply stamped
## earlier than the one that last set the base (or the liberations) leaves that part alone and emits nothing; a reply with
## no `now`, an equal one, or a newer one is taken.
func apply(reply: Dictionary) -> void:
	var stamped: bool = reply.has("now") and WireCheck.is_num(reply["now"])
	var reply_now := int(reply["now"]) if stamped else -1
	if stamped:
		clock.sync(reply_now, ticks.call())
	var changed := false
	if reply.get("account") is Dictionary and reply["account"].get("background") is String:
		background = reply["account"]["background"]
		Loc.background_id = background
	if reply.get("account") is Dictionary and reply["account"].get("handle") is String and reply["account"] != account:
		account = (reply["account"] as Dictionary).duplicate()
		if CampArt.use_land(background):
			EraSeen.save_seen(CampArt.home, "camp_home")
			changed = true
		account_changed.emit()
	if reply.has("liberations") and _newer_than(reply_now, stamped, _liberations_now):
		liberations = reply["liberations"]
		_liberations_now = maxi(_liberations_now, reply_now)
		changed = true
	var timeline := EraModel.parse(reply.get("era"))
	if not timeline.is_empty() and _newer_than(reply_now, stamped, _era_now):
		_era_now = maxi(_era_now, reply_now)
		if timeline != era:
			era = timeline
			Loc.era_id = EraModel.era_of(era)
			changed = true
	if SpeedupModel.is_wallet(reply.get("wallet")) and _newer_than(reply_now, stamped, _wallet_now):
		wallet = (reply["wallet"] as Dictionary).duplicate()
		wallet["at"] = reply_now if stamped else clock.now_ms(ticks.call())
		_wallet_now = maxi(_wallet_now, reply_now)
		changed = true
	if reply.get("state") is Dictionary and _newer_than(reply_now, stamped, _base_now):
		var s: Dictionary = reply["state"]
		state = s
		raid = RaidModel.parse(reply.get("raid"))
		# As with the guide, only a reply that speaks of them changes them; an intent's answer is followed by a fetch (see send_intent).
		if reply.has("sweep"):
			sweep = SweepModel.parse(reply.get("sweep"))
			sweep_notice = int(reply["sweepNotice"]) if WireCheck.is_num(reply.get("sweepNotice")) else 0
		if reply.has("gifts"):
			gifts = GiftModel.parse(reply.get("gifts"))
		if reply.has("tale"):
			tale = TaleModel.parse(reply.get("tale"))
		# Only a reply that carries the guide sets it: a build or a march answers with the base alone, and must not end the opening.
		if reply.has("guide"):
			guide = GuideModel.parse(reply.get("guide"))
		Balance.lessons = s.get("lessons", []) if s.get("lessons") is Array else []
		Balance.abroad = s.get("abroad") == true
		Balance.perks = s.get("perks", {}) if s.get("perks") is Dictionary else {}
		resources = s.get("resources", {})
		levels = s.get("levels", {})
		last_updated = int(s.get("lastUpdated", 0))
		_base_now = maxi(_base_now, reply_now)
		changed = true
	if changed:
		state_changed.emit()

## The first team's upgrade ({building, toLevel, startedAt, endsAt}) or null.
func queue() -> Variant:
	return state.get("queue")

## Every upgrade under way, each with the `kind` its team is known by (Builders).
func upgrades() -> Array:
	return Builders.of_state(state)

## Call every frame. When a running job (upgrade, training or healing) is over (server time), asks the server for the base once, so
## the new level or the new troops come from the server and not from the client. If the answer still holds the job (the
## server's clock is a little behind), it asks again after COMPLETION_RETRY_MS, up to MAX_COMPLETION_ASKS times for that job.
func tick() -> void:
	_retry_when_offline()
	_poll_era()
	_watch_job("upgrade", queue())
	_watch_job("upgrade2", state.get("queue2"))
	_watch_job("training", state.get("training"))
	_watch_job("healing", state.get("healing"))
	_watch_job("study", state.get("study"))
	_watch_sweep()
	_watch_village()

## Asks the server for the base now and then even when nothing else would, so a phone left open on the camp learns by itself that
## the server made the jump (EraModel.poll_interval_ms: every minute, every few seconds around the jump).
func _poll_era() -> void:
	if era.is_empty():
		return
	var now_ticks: int = ticks.call()
	if _era_polled_ticks < 0:
		_era_polled_ticks = now_ticks
		return
	if not online or now_ticks - _era_polled_ticks < EraModel.poll_interval_ms(era, clock.now_ms(now_ticks)):
		return
	_era_polled_ticks = now_ticks
	refresh()

## Workers reach a building, or are done with it: the server settles that when the alliance is read, so it is read when the moment comes.
func _watch_village() -> void:
	if alliance == null or _alliance_refreshing or not online:
		return
	var due := AllianceBuildingsModel.next_due(alliance, _village_seen)
	if due < 0.0 or clock.now_ms(ticks.call()) < due + COMPLETION_MARGIN_MS:
		return
	_village_seen = due
	refresh_alliance()

## The village as the server last told it, by its clock.
var _village_seen := 0.0

## The army has arrived: the server settles it when the base is read, so the base is asked for once, and then the report it left.
func _watch_sweep() -> void:
	if sweep.is_empty() or _sweep_asked == int(sweep["arriveAt"]) or clock.now_ms(ticks.call()) < int(sweep["arriveAt"]) + COMPLETION_MARGIN_MS:
		return
	_sweep_asked = int(sweep["arriveAt"])
	var held: Array = reports.map(func(r: Dictionary) -> String: return String(r["id"]))
	await refresh()
	await load_reports()
	for r: Dictionary in reports:
		if r.get("sweep") is Dictionary and not held.has(String(r["id"])):
			report_received.emit(r)
			return

func _watch_job(kind: String, job: Variant) -> void:
	if job == null:
		_watched.erase(kind)
		return
	var key := "%s:%s:%s" % [job.get("building", job.get("troop", "")), job.get("toLevel", job.get("count", 0)), job["endsAt"]]
	var w: Dictionary = _watched.get(kind, {})
	if w.get("key", "") != key:
		w = {"key": key, "asked": 0, "asked_at_ms": 0}
	_watched[kind] = w
	var now_ticks: int = ticks.call()
	if clock.now_ms(now_ticks) < int(job["endsAt"]) + COMPLETION_MARGIN_MS or w["asked"] >= MAX_COMPLETION_ASKS:
		return
	if w["asked"] > 0 and now_ticks - w["asked_at_ms"] < COMPLETION_RETRY_MS:
		return
	w["asked"] += 1
	w["asked_at_ms"] = now_ticks
	refresh()

## A well-formed socket frame proves the server is reachable. Coming back from offline this way, the base is fetched once:
## the request that failed may still have been applied by the server (an upgrade whose answer was lost), and nothing else
## would correct the view.
func mark_reachable() -> void:
	if online:
		return
	_set_online(true)
	refresh()

func _set_online(value: bool) -> void:
	if online != value:
		online = value
		connection_changed.emit(value)

## While offline, asks again every OFFLINE_RETRY_MS (and the answer, if it comes, brings the session back online).
func _retry_when_offline() -> void:
	if online:
		return
	var now_ticks: int = ticks.call()
	if now_ticks - _offline_asked_at_ms >= OFFLINE_RETRY_MS:
		_offline_asked_at_ms = now_ticks
		refresh()

## Takes the liberations of a map snapshot (`now` is the snapshot's), which can be newer than the last state reply.
func set_liberations(list: Array, now: int) -> void:
	if now >= _liberations_now and list != liberations:
		liberations = list
		state_changed.emit()
	_liberations_now = maxi(_liberations_now, now)

static func _newer_than(reply_now: int, stamped: bool, last: int) -> bool:
	return not stamped or reply_now >= last

## A report pushed on the map socket. Only a report not held yet is announced (a reconnect may replay one).
func add_report(report: Dictionary) -> void:
	if not MapMessages.is_report(report) or _holds(String(report["id"])):
		return
	merge_reports([report])
	report_received.emit(report)

## Merges reports into the list (by id, newest first, at most MAX_REPORTS). Used by the fetch and by the socket.
func merge_reports(incoming: Array) -> void:
	var next := ReportsModel.merged(reports, incoming, MAX_REPORTS)
	if next == reports:
		return
	reports = next
	reports_changed.emit()

## Fetches `/v1/reports` (the server's list, newest first) and merges it, so a push that arrived meanwhile is kept. Called at
## start-up, on resume and when the Reports screen opens; a failed fetch changes nothing.
func load_reports() -> void:
	var result: Dictionary = await api.get_json("/v1/reports")
	_take(result)
	if result["ok"] and result["data"] is Dictionary and result["data"].get("reports") is Array:
		merge_reports(result["data"]["reports"])

## Fetches `GET /v1/alliance` (the alliance and the help requests). Calls during a fetch are folded into one more fetch afterwards,
## and a caller that arrives during a fetch waits until the round is done (so a caller can rely on what the alliance is).
func refresh_alliance() -> void:
	if _alliance_refreshing:
		_alliance_again = true
		await alliance_refreshed
		return
	_alliance_refreshing = true
	while true:
		_alliance_again = false
		var result: Dictionary = await api.get_json("/v1/alliance")
		_take(result)
		if result["ok"] and result["data"] is Dictionary:
			alliance_known = true
			var before := AllianceBuildingsModel.news_key(alliance)
			if WireCheck.is_num(result["data"].get("now")):
				_village_seen = maxf(_village_seen, float(result["data"]["now"]))
			_set_alliance(result["data"].get("alliance"))
			help = []
			_take_blocked(result["data"])
			var requests: Variant = result["data"].get("help")
			for r: Variant in (requests if requests is Array else []):
				if HelpModel.is_request(r):
					help = HelpModel.with_request(help, r)
			if before != "" and before != AllianceBuildingsModel.news_key(alliance):
				refresh()
		if not _alliance_again:
			break
	_alliance_refreshing = false
	alliance_refreshed.emit()

## The alliance as an action's answer carries it. Anything newer that is being fetched meanwhile still comes after it.
func _take_alliance(data: Dictionary) -> void:
	alliance_known = true
	var before := AllianceModel.alliance_id(alliance)
	var news := AllianceBuildingsModel.news_key(alliance)
	if WireCheck.is_num(data.get("now")):
		_village_seen = maxf(_village_seen, float(data["now"]))
	_set_alliance(data["alliance"])
	if AllianceModel.alliance_id(alliance) != before:
		help = []
		refresh_alliance()
	elif news != "" and news != AllianceBuildingsModel.news_key(alliance):
		refresh()
	alliance_refreshed.emit()

## Asks the alliance for help with the running job of `kind` ("upgrade" or "training"). Returns {"ok", "reason"} like an intent;
## "" as the reason means nothing was sent (a request of this kind is already out). The answer's request replaces the one of the
## same id in `help`, which is what hides the button; an `already_requested` refusal fetches the alliance again.
func request_help(kind: String) -> Dictionary:
	if _help_pending.has(kind):
		return {"ok": false, "reason": ""}
	_help_pending[kind] = true
	var result: Dictionary = await api.post_json("/v1/help/request", {"kind": kind})
	_help_pending.erase(kind)
	_take(result)
	var data: Variant = result["data"]
	if data is Dictionary and data.has("ok"):
		var ok := bool(data["ok"])
		var reason := String(data.get("reason", ""))
		if ok and HelpModel.is_request(data.get("request")):
			help = HelpModel.with_request(help, data["request"])
		elif reason == "already_requested":
			refresh_alliance()
		return {"ok": ok, "reason": reason}
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}

## Helps another member's request. Returns {"ok", "reason"}; "" as the reason means nothing was sent (a press on this request is
## already out). The answer's request replaces the one of the same id in `help`; a request that is gone or already helped is
## dropped by fetching the alliance again.
func give_help(request_id: String) -> Dictionary:
	if _give_pending.has(request_id):
		return {"ok": false, "reason": ""}
	_give_pending[request_id] = true
	var result: Dictionary = await api.post_json("/v1/help/give", {"requestId": request_id})
	_give_pending.erase(request_id)
	_take(result)
	var data: Variant = result["data"]
	if data is Dictionary and data.has("ok"):
		var ok := bool(data["ok"])
		var reason := String(data.get("reason", ""))
		if ok and HelpModel.is_request(data.get("request")):
			help = HelpModel.with_request(help, data["request"])
		elif reason == "request_gone" or reason == "already_helped" or reason == "help_full":
			refresh_alliance()
		return {"ok": ok, "reason": reason}
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}

## Fetches `GET /v1/missions`. A call during a fetch is folded into one more fetch afterwards; a failed fetch keeps what is held.
func load_missions() -> void:
	if _missions_loading:
		_missions_again = true
		return
	_missions_loading = true
	while true:
		_missions_again = false
		var result: Dictionary = await api.get_json("/v1/missions")
		_take(result)
		if result["ok"] and MissionsModel.is_view(result["data"]):
			missions = result["data"]
			missions_changed.emit()
		if not _missions_again:
			break
	_missions_loading = false

## Claims a daily mission (`kind` "daily") or the current beginner quest (`kind` "quest"). Returns {"ok", "reason"}; "" as the reason
## means nothing was sent (a claim of that one is already out). The base in the answer is applied, then the missions are fetched again.
func claim_mission(kind: String, id: String) -> Dictionary:
	var key := kind + ":" + id
	if _claim_pending.has(key):
		return {"ok": false, "reason": ""}
	_claim_pending[key] = true
	var path := "/v1/quests/claim" if kind == "quest" else "/v1/missions/claim"
	var result: Dictionary = await api.post_json(path, {"quest": id} if kind == "quest" else {"mission": id})
	_claim_pending.erase(key)
	_take(result)
	var data: Variant = result["data"]
	if data is Dictionary and data.has("ok"):
		if bool(data["ok"]):
			missions = MissionsModel.with_claimed(missions, kind, id)
			missions_changed.emit()
		# What comes next is fetched while the reward is already theirs.
		load_missions()
		return {"ok": bool(data["ok"]), "reason": String(data.get("reason", ""))}
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}
## Asks the watchtower for a forecast (`POST /v1/scout` with ForecastModel.request's body). Returns the ScoutView, or {} when the
## request failed or was refused (a hero away since the sheet was drawn); nothing in the base changes.
func scout(body: Dictionary) -> Dictionary:
	var result: Dictionary = await api.post_json("/v1/scout", body)
	_take(result)
	return result["data"] if result["ok"] and ForecastModel.is_view(result["data"]) else {}

## The march the lookouts advise against a target (`POST /v1/scout/best`): {tactic, heroes, troops, needed, forecast, watchtower}, or {} when the
## server cannot say (an older one has no such answer).
func scout_best(level: int, target: String) -> Dictionary:
	var result: Dictionary = await api.post_json("/v1/scout/best", {"level": level, "target": target}.merged({"tents": true} if from_tents else {}))
	_take(result)
	return result["data"] if result["ok"] and MarchModel.is_best(result["data"]) else {}

## Fetches `GET /v1/store`: the wallet is taken through `apply`, like every reply, and the whole view is kept for the Store page.
func load_wallet() -> void:
	var result: Dictionary = await api.get_json("/v1/store")
	_take(result)
	if result["ok"] and StoreModel.is_view(result["data"]):
		store = result["data"]
		store_changed.emit()

## Wears an owned look in its slot, or empties the slot with "" (`POST /v1/cosmetics/equip`). The server's wardrobe replaces ours.
func equip(slot: String, cosmetic: String) -> Dictionary:
	var result: Dictionary = await api.post_json("/v1/cosmetics/equip", {"slot": slot, "cosmetic": null if cosmetic == "" else cosmetic})
	var verdict := _take_verdict(result)
	var data: Variant = result["data"]
	if verdict["ok"] and data is Dictionary and data.get("cosmetics") is Dictionary and not store.is_empty():
		store["cosmetics"] = data["cosmetics"]
		store_changed.emit()
	return verdict

## Spends one token on the running job of `kind` ("upgrade" or "training"). Returns the server's verdict like an intent; "" as
## the reason means nothing was sent (a press on this job is already out: one press spends one token). The wallet and the base
## in the answer are applied, a refusal included.
func speed_up(kind: String) -> Dictionary:
	if _speedup_pending.has(kind):
		return {"ok": false, "reason": ""}
	_speedup_pending[kind] = true
	var verdict: Dictionary = await send_intent({"type": "speedup", "job": kind, "tokens": 1})
	_speedup_pending.erase(kind)
	return verdict

## Spends shards to raise an owned hero one level (the intent `hero_level`). Returns the server's verdict like an intent; "" as the
## reason means nothing was sent (a level-up of this hero is already out). The base in the answer is applied, a refusal included.
func level_up_hero(hero_id: String) -> Dictionary:
	if _hero_pending.has(hero_id):
		return {"ok": false, "reason": ""}
	_hero_pending[hero_id] = true
	var verdict: Dictionary = await send_intent({"type": "hero_level", "hero": hero_id})
	_hero_pending.erase(hero_id)
	return verdict

## One recruit draw (the intent `recruit`; the server picks the seed, the client cannot predict the result). Returns the verdict like an
## intent, with `draw` ({heroId, rarity, duplicate, forced}) on success; "" as the reason means nothing was sent (a draw is already out).
func recruit() -> Dictionary:
	if _recruit_pending:
		return {"ok": false, "reason": ""}
	_recruit_pending = true
	var verdict: Dictionary = await send_intent({"type": "recruit"})
	_recruit_pending = false
	return verdict

## Claims the current story chapter's reward (the intent `story_claim`; the server checks the objectives). Returns the verdict like an
## intent; "" as the reason means nothing was sent (a claim is already out). The base in the answer is applied, a refusal included.
func claim_story() -> Dictionary:
	if _story_pending:
		return {"ok": false, "reason": ""}
	_story_pending = true
	var verdict: Dictionary = await send_intent({"type": "story_claim"})
	_story_pending = false
	return verdict

## What to do when the army comes: "defend", "hide" or "move" (the intent `sweep_order`; moving costs resources and happens at once).
func order_sweep(choice: String) -> Dictionary:
	if _sweep_pending:
		return {"ok": false, "reason": ""}
	_sweep_pending = true
	var verdict: Dictionary = await send_intent({"type": "sweep_order", "choice": choice})
	_sweep_pending = false
	return verdict

## Answers today's camp story with one of its two options (the intent `tale_answer`); what came of it is in the new base (TaleModel.told).
## Spends speed-ups from the bag on the running `job` (the intent `use_items`): `items` is {item id: how many}. The verdict as an intent's.
func use_items(job: String, items: Dictionary) -> Dictionary:
	if _items_pending:
		return {"ok": false, "reason": ""}
	_items_pending = true
	var verdict: Dictionary = await send_intent({"type": "use_items", "job": job, "items": items})
	_items_pending = false
	return verdict

## Opens gifts, all of them at once (GiftModel.openable's picks). Good when at least one was opened: one taken meanwhile on another phone does
## not spoil the rest.
func open_gifts(picks: Array) -> Dictionary:
	if _gift_pending:
		return {"ok": false, "reason": ""}
	_gift_pending = true
	var verdict: Dictionary = await send_intent({"type": "open_gifts", "picks": picks})
	if verdict["ok"]:
		gifts = GiftModel.without(gifts, picks, clock.now_ms(ticks.call()))
		state_changed.emit()
	_gift_pending = false
	# When the next ones come is the server's to say.
	refresh()
	return verdict

func answer_tale(option: String) -> Dictionary:
	if _tale_pending:
		return {"ok": false, "reason": ""}
	_tale_pending = true
	var verdict: Dictionary = await send_intent({"type": "tale_answer", "option": option})
	_tale_pending = false
	return verdict

## Sends a march at an NPC target (the intent `march`): `troops` are counts per troop id, `loadout` is {lead, deputies} or null. Returns
## the verdict like an intent; "" as the reason means nothing was sent (a march is already out). The base in the answer is applied, a
## refusal included, so the troops at home and the marches list are the server's.
func march(npc_id: String, troops: Dictionary, loadout: Variant, tactic := "") -> Dictionary:
	if _march_pending:
		return {"ok": false, "reason": ""}
	_march_pending = true
	var intent := {"type": "march", "target": npc_id, "troops": troops, "heroes": loadout}
	if from_tents:
		intent["tents"] = true
	if tactic != "":
		intent["tactic"] = tactic
	var verdict: Dictionary = await send_intent(intent)
	_march_pending = false
	return verdict

## Starts an alliance rally at an NPC target (the intent `rally_start`): the troops leave home now and gather for `gather_ms` (one of the
## published options, sent as a whole number). Returns the verdict like an intent; "" as the reason means a rally intent is already out.
func rally_start(npc_id: String, troops: Dictionary, gather_ms: int) -> Dictionary:
	return await _rally_intent({"type": "rally_start", "target": npc_id, "troops": troops, "gather": gather_ms})

## Joins a gathering rally of the player's alliance with these troops (the intent `rally_join`). Same verdict as `rally_start`.
func rally_join(rally_id: String, troops: Dictionary) -> Dictionary:
	return await _rally_intent({"type": "rally_join", "rally": rally_id, "troops": troops})

func _rally_intent(intent: Dictionary) -> Dictionary:
	if _rally_pending:
		return {"ok": false, "reason": ""}
	_rally_pending = true
	var verdict: Dictionary = await send_intent(intent)
	_rally_pending = false
	return verdict

## Sends an aid march to a village (the intent `aid`, docs/villages-plan.md): `troops` are counts per troop id. Returns the verdict like an
## intent; "" as the reason means an aid intent is already out.
func aid(village_id: String, troops: Dictionary) -> Dictionary:
	if _aid_pending:
		return {"ok": false, "reason": ""}
	_aid_pending = true
	var verdict: Dictionary = await send_intent({"type": "aid", "village": village_id, "troops": troops})
	_aid_pending = false
	return verdict

## Sends a harvest march to a resource site (the intent `harvest_start`): `troops` are counts per troop id. Returns the verdict like an
## intent; "" as the reason means a harvest intent is already out.
func harvest_start(site_id: String, troops: Dictionary) -> Dictionary:
	return await _harvest_intent({"type": "harvest_start", "site": site_id, "troops": troops}, false)

## Calls one of the player's marches home: on its way out it turns round, at its goal it leaves (the intent `march_recall`; the expedition's
## tents have a request of their own). A 404 (`not_found`) means there is nothing to recall: it came home meanwhile.
func recall_march(march_id: String) -> Dictionary:
	if march_id == ExpeditionModel.ID:
		return await call_expedition_home()
	return _after_order(await _harvest_intent({"type": "march_recall", "march": march_id}, true))

## Spends the rare march speed-up: half of the way still ahead is gone (the intent `march_hasten`).
func hasten_march(march_id: String) -> Dictionary:
	return _after_order(await _harvest_intent({"type": "march_hasten", "march": march_id}, true))

## Soldiers building for the alliance are shown from its view, so that is read again.
func _after_order(verdict: Dictionary) -> Dictionary:
	if verdict["ok"] and alliance != null:
		refresh_alliance()
	return verdict

func _harvest_intent(intent: Dictionary, not_found_is_gone: bool) -> Dictionary:
	if _harvest_pending:
		return {"ok": false, "reason": ""}
	_harvest_pending = true
	var result: Dictionary = await api.post_json("/v1/intent", intent)
	_harvest_pending = false
	if not_found_is_gone and int(result["status"]) == 404:
		_take(result)
		return {"ok": false, "reason": "not_found"}
	return _take_verdict(result)

## Asks the server to put the alliance HQ on a tile (the leader only; the first placement is free, a move waits out a cooldown). Returns
## {"ok", "reason"} like an alliance action; "" as the reason means a placement is already out. The map socket brings the new HQ.
## A move that would lose alliance buildings is refused with `buildings_will_be_lost` and their ids in `buildings`: the caller asks the
## leader and calls again with `confirm` true.
func place_hq(x: int, y: int, confirm := false) -> Dictionary:
	if _hq_pending:
		return {"ok": false, "reason": ""}
	_hq_pending = true
	var body := {"x": x, "y": y}
	if confirm:
		body["confirm"] = true
	var verdict: Dictionary = await _alliance_post("/v1/alliance/hq", body)
	_hq_pending = false
	return verdict

## Starts an alliance building on a spot (the leader only; `POST /v1/alliance/building/start`). Returns {"ok", "reason"} like an
## alliance action; "" as the reason means a start of that building is already out.
func start_build(building: String, x: int, y: int) -> Dictionary:
	return await _build_post("start:" + building, "/v1/alliance/building/start", {"building": building, "x": x, "y": y})

## Donates resources to a building (any member; `POST /v1/alliance/building/donate`). `offer` is per resource; the server clamps it to what
## the build still needs and to what the donor holds. Returns {"ok", "reason"}; "" means a donation to it is already out.
func donate_to_build(building: String, offer: Dictionary) -> Dictionary:
	return await _build_post("donate:" + building, "/v1/alliance/building/donate", {"building": building, "offer": offer})

## Sends worker troops to a building whose donation is complete (`POST /v1/alliance/building/workers`). The server counts the troops it
## sends, never more than the build still wants. Returns {"ok", "reason"}; "" means a send to it is already out.
func send_workers(building: String, count: int) -> Dictionary:
	return await _build_post("workers:" + building, "/v1/alliance/building/workers", {"building": building, "count": count})

## Begins the next level of a standing building (the leader only; `POST /v1/alliance/building/raise`).
func raise_building(building: String) -> Dictionary:
	return await _build_post("raise:" + building, "/v1/alliance/building/raise", {"building": building})

## Gives one share to an alliance lesson (`POST /v1/alliance/give`); the camp in the answer has paid for it.
func give_lesson(lesson: String) -> Dictionary:
	return await _build_post("give", "/v1/alliance/give", {"lesson": lesson})

## Marks the lesson everyone gives to first (`POST /v1/alliance/first`; leader and officers); "" takes the mark away.
func mark_first_lesson(lesson: String) -> Dictionary:
	return await _build_post("first", "/v1/alliance/first", {"lesson": lesson if lesson != "" else null})

## Buys from the alliance's shop with sparks (`POST /v1/alliance/shop`); the camp in the answer has paid and holds what was bought.
func buy_with_sparks(offer: String) -> Dictionary:
	return await _build_post("shop", "/v1/alliance/shop", {"offer": offer})

## Sends resources to another member (`POST /v1/alliance/send`): they wait with that player's gifts.
func send_supplies(handle: String, offer: Dictionary) -> Dictionary:
	return await _build_post("send", "/v1/alliance/send", {"handle": handle, "offer": offer})

## Lends fighters to another member's camp (`POST /v1/alliance/guard`).
func send_guard(handle: String, fighters: int) -> Dictionary:
	return await _build_post("send", "/v1/alliance/guard", {"handle": handle, "troops": {"infantry": fighters}})

## Opens every chest the members' wins left (`POST /v1/alliance/chests`). `rewards` in the verdict is what was in them.
func open_chests() -> Dictionary:
	return await _build_post("chests", "/v1/alliance/chests", {})

## Helps every open request (`POST /v1/help/all`), asking again while some are left: one call answers only so many.
func help_everyone() -> Dictionary:
	if _give_pending.has("all"):
		return {"ok": false, "reason": ""}
	_give_pending["all"] = true
	var verdict := {"ok": false, "reason": "error"}
	for i in 6:
		var result: Dictionary = await api.post_json("/v1/help/all", {})
		_take(result)
		var data: Variant = result["data"]
		if not data is Dictionary or not data.has("ok"):
			verdict = {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"} if i == 0 else verdict
			break
		if bool(data["ok"]) or i == 0:
			verdict = {"ok": bool(data["ok"]), "reason": String(data.get("reason", ""))}
		if data.get("help") is Array:
			help = (data["help"] as Array).filter(HelpModel.is_request)
		if not bool(data["ok"]) or int(data.get("left", 0)) <= 0:
			break
	_give_pending.erase("all")
	alliance_refreshed.emit()
	return verdict

## Disbands the alliance (the leader only; `POST /v1/alliance/disband`). Every member leaves; the view clears on success.
func disband_alliance() -> Dictionary:
	return await _alliance_post("/v1/alliance/disband", {})

func _build_post(key: String, path: String, body: Dictionary) -> Dictionary:
	if _build_pending.has(key):
		return {"ok": false, "reason": ""}
	_build_pending[key] = true
	var verdict: Dictionary = await _alliance_post(path, body)
	_build_pending.erase(key)
	return verdict

func _holds(id: String) -> bool:
	for r: Dictionary in reports:
		if String(r["id"]) == id:
			return true
	return false

## Fetches `/v1/state`. Calls that arrive while a fetch is in flight are folded into one more fetch afterwards, so a push
## that lands just after the server answered is never lost and a burst costs at most two requests.
func refresh() -> void:
	if _refreshing:
		_refresh_again = true
		return
	_refreshing = true
	while true:
		_refresh_again = false
		_take(await api.get_json("/v1/state"))
		if not _refresh_again:
			break
	_refreshing = false

## Tells the server this device's push token and language, so the era announcements reach it.
func register_push(token: String, locale: String) -> void:
	if PushRegistration.usable(token):
		await api.post_json("/v1/push/register", {"token": token, "locale": locale})

## Sends an intent. Returns the server's verdict: {"ok": true} or {"ok": false, "reason": String}; the reason
## "unreachable" means no answer arrived. A refused intent still carries the base, which is applied either way.
func send_intent(intent: Dictionary) -> Dictionary:
	var result: Dictionary = await api.post_json("/v1/intent", intent)
	return _take_verdict(result)

## Takes an intent's reply: the base and clock it carries, then the verdict (see send_intent).
func _take_verdict(result: Dictionary) -> Dictionary:
	_take(result)
	var data: Variant = result["data"]
	if data is Dictionary and data.has("ok"):
		var verdict := {"ok": bool(data["ok"]), "reason": String(data.get("reason", ""))}
		if data.get("draw") is Dictionary:
			verdict["draw"] = data["draw"]
		# The guided opening's first raid, on the raid step only: the server's battle (GuideRaidModel plays the picture).
		if data.get("raid") is Dictionary:
			verdict["raid"] = data["raid"]
		return verdict
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}

## Takes one parsed alliance socket frame (AllianceMessages.parse). Returns true for "kicked", after which the caller
## stops the socket. "history" replaces the chat; a "chat" line already in the history (same id) is not added twice.
func apply_alliance_message(msg: Dictionary) -> bool:
	match msg["type"]:
		"history":
			chat = (msg["messages"] as Array).duplicate()
			_trim_chat()
			if chat_seen < 0 or _chat_open:
				chat_seen = AllianceModel.top_id(chat)
			chat_changed.emit()
		"chat":
			var line: Dictionary = msg["message"]
			if chat.is_empty() or int(line["id"]) > int(chat[chat.size() - 1]["id"]):
				chat.append(line)
				_trim_chat()
				if _chat_open:
					chat_seen = AllianceModel.top_id(chat)
				chat_changed.emit()
		"members_changed", "buildings_changed":
			alliance_changed.emit()
		"help_changed":
			alliance_changed.emit()
			help_changed.emit()
		"kicked":
			_set_alliance(null)
			if not chat.is_empty():
				chat = []
				chat_seen = -1
				chat_changed.emit()
			help = []
			alliance_changed.emit()
			return true
	return false

## Takes a new alliance view. When the alliance is another one (or none), the chat and what was seen of it start over and
## `alliance_id_changed` is emitted; the same alliance keeps its chat. Idempotent, so a leave reply and a `kicked` frame can come in either order.
func _set_alliance(view: Variant) -> void:
	var before := AllianceModel.alliance_id(alliance)
	alliance = view if view is Dictionary else null
	var after := AllianceModel.alliance_id(alliance)
	if before == after:
		return
	chat = []
	chat_seen = -1
	chat_changed.emit()
	alliance_id_changed.emit(after)

## The chat is on screen (or not). Opening it marks everything seen.
func set_chat_open(open: bool) -> void:
	_chat_open = open
	if open and chat_seen != AllianceModel.top_id(chat):
		chat_seen = AllianceModel.top_id(chat)
		chat_changed.emit()

## Chat lines from others that the player has not seen.
func unread() -> int:
	if chat_seen < 0:
		return 0
	return AllianceModel.unread(chat, chat_seen, AllianceModel.my_handle(alliance))

## `GET /v1/alliances?q=`: the matching alliances (up to 20), or null when the request failed.
func search_alliances(query: String) -> Variant:
	var result: Dictionary = await api.get_json("/v1/alliances?q=" + query.uri_encode())
	_take(result)
	if result["ok"] and result["data"] is Dictionary and result["data"].get("alliances") is Array:
		return result["data"]["alliances"]
	return null

## Founds an alliance. Returns {"ok", "reason"} like an intent; the reason "unreachable" means no answer arrived.
func create_alliance(alliance_name: String, tag: String) -> Dictionary:
	return await _alliance_post("/v1/alliance", {"name": alliance_name, "tag": tag})

func join_alliance(id: String) -> Dictionary:
	return await _alliance_post("/v1/alliance/join", {"id": id})

## Leaves (the last member disbands). A leader with other members is refused with `leader_must_transfer`.
func leave_alliance() -> Dictionary:
	return await _alliance_post("/v1/alliance/leave", {})

## Kick, promote, demote or hand over leadership (`action` is one of those four).
func member_action(action: String, handle: String) -> Dictionary:
	return await _alliance_post("/v1/alliance/" + action, {"handle": handle})

## A refusal is HTTP 200 with {ok: false, reason}. A success carries the alliance as it is now, which is shown at once; only an answer without it
## is followed by a fetch. Help requests are not in it, and nothing here changes them but joining or leaving.
## A refusal that names alliance buildings (`buildings_will_be_lost`) carries their ids as `buildings`.
func _alliance_post(path: String, body: Dictionary) -> Dictionary:
	var result: Dictionary = await api.post_json(path, body)
	_take(result)
	var data: Variant = result["data"]
	if data is Dictionary and data.has("ok"):
		var ok := bool(data["ok"])
		if ok and data.has("alliance"):
			_take_alliance(data)
		elif ok:
			await refresh_alliance()
		var verdict := {"ok": ok, "reason": String(data.get("reason", ""))}
		if data.get("buildings") is Array:
			verdict["buildings"] = data["buildings"]
		if data.get("rewards") is Array:
			verdict["rewards"] = data["rewards"]
		return verdict
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}

## Asks the server for the name `name` (POST /v1/account/name). {"ok": true} when the account now has it; else {"ok": false,
## "reason", "nameChangeAt"}, the reason one of PlayerNameModel.REASONS, or "unreachable"/"error" without a verdict, or "busy"
## while another rename is on its way. The account (and `account_changed`) follows the reply.
func rename(name: String) -> Dictionary:
	if _rename_pending:
		return {"ok": false, "reason": "busy", "nameChangeAt": 0}
	_rename_pending = true
	var result: Dictionary = await api.post_json("/v1/account/name", {"name": name})
	_rename_pending = false
	_take(result)
	var data: Variant = result["data"]
	if data is Dictionary and data.has("ok"):
		var ok := bool(data["ok"])
		# The roster shows the new name too (the room also says members_changed, but the socket may be closed).
		if ok and alliance != null:
			refresh_alliance()
		return {"ok": ok, "reason": String(data.get("reason", "")), "nameChangeAt": int(data.get("nameChangeAt", 0)) if WireCheck.is_num(data.get("nameChangeAt")) else 0}
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error", "nameChangeAt": 0}

## Links this device to the Google account behind `id_token` (POST /v1/auth/google). {"ok": true, "switched": bool}: switched
## means that Google account already had a base, so this device now plays that one (the token changed and the caller should
## reload everything). Else {"ok": false, "reason"}: "invalid" (the server refused the token), "unreachable" or "error".
func link_google(id_token: String) -> Dictionary:
	if _link_pending:
		return {"ok": false, "reason": "busy"}
	_link_pending = true
	var result: Dictionary = await api.post_json("/v1/auth/google", {"idToken": id_token})
	_link_pending = false
	var data: Variant = result["data"]
	if not result["ok"] or not data is Dictionary:
		var status := int(result["status"])
		return {"ok": false, "reason": "unreachable" if status == 0 else ("invalid" if status == 401 or status == 400 else "error")}
	var reply: Dictionary = data
	var switched := bool(reply.get("switched", false))
	if switched and reply.get("token") is String:
		api.save_token(String(reply["token"]))
	else:
		apply(reply)
	return {"ok": true, "switched": switched}

## Names of the players this one does not want to read (the server keeps them; GET /v1/alliance brings them).
var blocked: Array[String] = []

func _take_blocked(data: Variant) -> void:
	if data is Dictionary and data.get("blocked") is Array:
		blocked.assign((data["blocked"] as Array).filter(func(h: Variant) -> bool: return h is String))

## Hides a player's messages on this phone and every other of the account, or shows them again (`POST /v1/chat/block`).
func block_player(handle: String, block: bool) -> Dictionary:
	return _safety_reply(await api.post_json("/v1/chat/block", {"handle": handle, "block": block}))

## Reports a message of the alliance's chat (`POST /v1/chat/report`); its author is hidden with it.
func report_message(id: int) -> Dictionary:
	return _safety_reply(await api.post_json("/v1/chat/report", {"id": id}))

func _safety_reply(result: Dictionary) -> Dictionary:
	var data: Variant = result["data"]
	_take_blocked(data)
	if data is Dictionary and data.has("ok"):
		return {"ok": bool(data["ok"]), "reason": String(data.get("reason", ""))}
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}

## Moves the whole camp to a tile of the map, or with `alliance` onto the ground of the player's alliance. Returns {ok, reason}.
func move_camp(tile: Vector2i, to_alliance := false) -> Dictionary:
	return _take_verdict(await api.post_json("/v1/land/move", {"alliance": true} if to_alliance else {"x": tile.x, "y": tile.y}))

## The next march leaves from the expedition's tents (ExpeditionModel.leaves_from_tents), not from the camp.
var from_tents := false

## The base whose fighters march now: the camp's, or the expedition's (ExpeditionModel.field_state).
func field_state() -> Dictionary:
	return ExpeditionModel.field_state(state) if from_tents else state

## Sends `troops` to pitch tents at a tile, and calls them home. Both return {ok, reason}.
func send_expedition(tile: Vector2i, troops: Dictionary) -> Dictionary:
	return _take_verdict(await api.post_json("/v1/expedition", {"x": tile.x, "y": tile.y, "troops": troops}))

func call_expedition_home() -> Dictionary:
	return _take_verdict(await api.post_json("/v1/expedition/home", {}))

## The land the camp stands in now (LandLook), "" until the server has said.
func land() -> String:
	return String(account.get("land", background))

## Ends the account for good (POST /v1/account/delete) and forgets it on this phone.
func delete_account() -> bool:
	var result: Dictionary = await api.post_json("/v1/account/delete", {"confirm": "delete"})
	if not result["ok"]:
		return false
	api.forget_token()
	return true

## Signs out of this phone: ends the server session (POST /v1/logout, best effort) and forgets the token, so the next start is a
## new guest. Only for a signed-in account: a guest's base cannot be recovered. Returns false for a guest (nothing done).
func sign_out() -> bool:
	if not account.get("google") is Dictionary:
		return false
	await api.post_json("/v1/logout", {})
	api.forget_token()
	return true

func _trim_chat() -> void:
	if chat.size() > MAX_CHAT:
		chat = chat.slice(chat.size() - MAX_CHAT)

func _take(result: Dictionary) -> void:
	var status := int(result["status"])
	if status == 401:
		auth_lost.emit()
		return
	# No answer, rate limited or a server error: offline. Other refusals (400s) say nothing about the connection.
	if status == 0 or status == 429 or status >= 500:
		if online:
			_offline_asked_at_ms = ticks.call()
		_set_online(false)
		return
	if result["data"] is Dictionary:
		apply(result["data"])
		_set_online(true)
