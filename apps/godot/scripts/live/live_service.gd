class_name LiveService
extends RefCounted
## The live side of the game as the server last said it: events, the season's pass and the alliance's great fort. It fetches and claims through
## the session's api, and hands every answer to the session, which keeps the base and the clock.

signal changed

var events: Dictionary = {}
var season: Dictionary = {}
## The fort of the week, or {} without an alliance; `fort_known` says whether the server has answered.
var fort: Dictionary = {}
var fort_known := false
## The war's season (SeasonModel), and the race of the alliances ({} without an alliance).
var war: Dictionary = {}
var contest: Dictionary = {}
## True after a fetch that failed, until one succeeds.
var failed := false
var _session: Session
var _busy := {}

func _init(session: Session) -> void:
	_session = session

func _fetch(path: String) -> Variant:
	if _busy.has(path):
		return null
	_busy[path] = true
	var result: Dictionary = await _session.api.get_json(path)
	_busy.erase(path)
	failed = not bool(result["ok"])
	if failed or not result["data"] is Dictionary:
		changed.emit()
		return null
	_session.apply(result["data"])
	return result["data"]

func load_events() -> void:
	var data: Variant = await _fetch("/v1/events")
	if LiveModel.is_events(data):
		events = data
		changed.emit()

func load_pass() -> void:
	var data: Variant = await _fetch("/v1/pass")
	if LiveModel.is_pass(data):
		season = data
		changed.emit()

func load_fort() -> void:
	var data: Variant = await _fetch("/v1/alliance/fort")
	if data is Dictionary and data.has("fort"):
		fort = data["fort"] if FortModel.is_view(data["fort"]) else {}
		fort_known = true
		changed.emit()

func load_war() -> void:
	var data: Variant = await _fetch("/v1/season")
	if SeasonModel.is_view(data):
		war = data
		changed.emit()

func load_contest() -> void:
	var data: Variant = await _fetch("/v1/alliance/contest")
	if data is Dictionary and data.has("contest"):
		contest = data["contest"] if data["contest"] is Dictionary else {}
		changed.emit()

## Attacks the capital: {ok, reason, damage, fell}.
func assault(troops: Dictionary, heroes: Variant, tactic: String) -> Dictionary:
	var result: Dictionary = await _session.api.post_json("/v1/season/assault", {"troops": troops, "heroes": heroes, "tactic": tactic})
	var data: Variant = result["data"]
	if not data is Dictionary or not data.has("ok"):
		return {"ok": false, "reason": "unreachable"}
	_session.apply(data)
	await load_war()
	return {"ok": bool(data["ok"]), "reason": String(data.get("reason", "")), "damage": int(data.get("damage", 0)), "fell": bool(data.get("fell", false))}

func claim_season() -> Dictionary:
	var verdict := await _claim("/v1/season/claim", {})
	await load_war()
	return verdict

func claim_contest() -> Dictionary:
	var verdict := await _claim("/v1/alliance/contest/claim", {})
	await load_contest()
	return verdict

func _claim(path: String, body: Dictionary) -> Dictionary:
	var key := path + JSON.stringify(body)
	if _busy.has(key):
		return {"ok": false, "reason": ""}
	_busy[key] = true
	var result: Dictionary = await _session.api.post_json(path, body)
	_busy.erase(key)
	var data: Variant = result["data"]
	if data is Dictionary:
		_session.apply(data)
		if data.has("ok"):
			return {"ok": bool(data["ok"]), "reason": String(data.get("reason", ""))}
	return {"ok": false, "reason": "unreachable" if int(result["status"]) == 0 else "error"}

func claim_event(key: String) -> Dictionary:
	var verdict := await _claim("/v1/events/claim", {"event": key})
	await load_events()
	return verdict

func claim_fort(part: String) -> Dictionary:
	var verdict := await _claim("/v1/alliance/fort/claim", {"part": part})
	await load_fort()
	return verdict

## Claims pass rewards one after the other ([{tier, track}]) and stops at the first refusal.
func claim_pass(list: Array) -> Dictionary:
	var verdict := {"ok": true, "reason": ""}
	for one: Dictionary in list:
		verdict = await _claim("/v1/pass/claim", {"tier": one["tier"], "track": one["track"]})
		if not verdict["ok"]:
			break
	await load_pass()
	return verdict
