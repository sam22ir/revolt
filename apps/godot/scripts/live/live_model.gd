class_name LiveModel
extends RefCounted
## What the Events page shows: the events that run or wait to be claimed (GET /v1/events) and the season's pass (GET /v1/pass) over the exported
## `events` and `passTiers` tables. Pure; the server decides scores, tiers and payouts.

const PICTURES := {"supply_route": "scenes/supply_route", "convoy_hunt": "scenes/convoy_hunt", "seasonal_campaign": "story/algeria/ch6"}
const TRACKS: Array[String] = ["free", "premium"]

static func is_events(v: Variant) -> bool:
	return v is Dictionary and v.get("events") is Array

static func is_pass(v: Variant) -> bool:
	return v is Dictionary and WireCheck.is_num(v.get("xp")) and WireCheck.is_num(v.get("tier")) and WireCheck.is_num(v.get("endsAt"))

## The events to show: those whose reward waits first, then the running ones, soonest end first. Ended ones with nothing left are dropped.
static func events(view: Dictionary) -> Array:
	var out: Array = (view.get("events", []) as Array).filter(func(e: Variant) -> bool:
		return e is Dictionary and Balance.data()["events"].has(e.get("id", "")) and (bool(e.get("active", false)) or bool(e.get("claimable", false))))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["claimable"]) != bool(b["claimable"]):
			return bool(a["claimable"])
		return int(a["endsAt"]) < int(b["endsAt"]))
	return out

static func tiers_of(id: String) -> Array:
	return Balance.data()["events"][id]["tiers"]

## {have, need, tier (index of the next one, or -1 at the top), fraction}: the way to the next reward.
static func next_tier(event: Dictionary) -> Dictionary:
	var tiers := tiers_of(String(event["id"]))
	var score := int(event.get("score", 0))
	for i in tiers.size():
		if score < int(tiers[i]["score"]):
			return {"have": score, "need": int(tiers[i]["score"]), "tier": i, "fraction": float(score) / float(tiers[i]["score"])}
	return {"have": score, "need": int(tiers[-1]["score"]), "tier": -1, "fraction": 1.0}

## A reward's chips, a look last ({"kind": "cosmetic", "id"}).
static func items(reward: Variant) -> Array:
	var out := MissionsModel.reward_items(reward)
	if reward is Dictionary and reward.get("cosmetic") is String:
		out.append({"kind": "cosmetic", "id": String(reward["cosmetic"]), "amount": 1})
	return out

static func pass_tiers() -> Array:
	return Balance.data()["passTiers"]

static func is_claimed(view: Dictionary, track: String, tier: int) -> bool:
	return (int(view.get("claimedFree" if track == "free" else "claimedPremium", 0)) & (1 << (tier - 1))) != 0

## "claimed", "ready" or "locked" (not reached yet, or a premium reward without the pass).
static func pass_state(view: Dictionary, track: String, tier: int) -> String:
	if is_claimed(view, track, tier):
		return "claimed"
	if int(view.get("tier", 0)) < tier or (track == "premium" and not bool(view.get("premium", false))):
		return "locked"
	return "ready"

## Every reward of the pass that waits: [{tier, track}].
static func pass_ready(view: Dictionary) -> Array:
	var out: Array = []
	if not is_pass(view):
		return out
	for row: Dictionary in pass_tiers():
		for track in TRACKS:
			if pass_state(view, track, int(row["tier"])) == "ready":
				out.append({"tier": int(row["tier"]), "track": track})
	return out

## {have, need, fraction} towards the next tier, or {} at the top.
static func pass_progress(view: Dictionary) -> Dictionary:
	var per := int(Balance.data()["passXpPerTier"])
	if int(view["tier"]) >= pass_tiers().size():
		return {}
	var have := int(view["xp"]) - int(view["tier"]) * per
	return {"have": have, "need": per, "fraction": float(have) / float(per)}

## The entry button's dot: how many rewards wait on the page.
static func waiting(events_view: Dictionary, pass_view: Dictionary) -> int:
	return pass_ready(pass_view).size() + events(events_view).filter(func(e: Dictionary) -> bool: return bool(e["claimable"])).size()

## Several rewards as one list of items, the same things added up.
static func added(rewards: Array) -> Array:
	var out: Array = []
	for reward: Variant in rewards:
		for item: Dictionary in items(reward):
			var found := false
			for held: Dictionary in out:
				if held["kind"] == item["kind"] and held["id"] == item["id"]:
					held["amount"] = int(held["amount"]) + int(item["amount"])
					found = true
			if not found:
				out.append(item.duplicate())
	return out
