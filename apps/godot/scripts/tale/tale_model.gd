class_name TaleModel
extends RefCounted
## The camp's small stories (GDD section 4.8): once a day someone comes to the player with something, and the player chooses. Pure, over the
## exported `tales` table; the server keeps the day's story and what came of the answer (state.tale: {day, id, option, outcome, told}).

static func _table() -> Dictionary:
	return Balance.data()["tales"]

## The story that waits ({id, day}), or {}.
static func parse(v: Variant) -> Dictionary:
	if v is Dictionary and v.get("id") is String and _table().has(v["id"]) and WireCheck.is_num(v.get("day")):
		return {"id": v["id"], "day": int(v["day"])}
	return {}

static func who(tale: Dictionary) -> String:
	return String(_table()[tale["id"]]["who"]) if not tale.is_empty() else ""

## The page that asks: {who, text, title, choices: [{id, text, cost: [{id, amount, lacking}], blocked}]}.
static func ask_page(tale: Dictionary, amounts: Dictionary) -> Dictionary:
	var id := String(tale["id"])
	var choices: Array = []
	for o: Dictionary in _table()[id]["options"]:
		var cost: Array = SweepModel.amounts(o.get("cost", {}))
		var blocked := false
		for item: Dictionary in cost:
			item["lacking"] = float(amounts.get(item["id"], 0.0)) < float(item["amount"])
			blocked = blocked or item["lacking"]
		choices.append({"id": o["id"], "text": Loc.t("tale.%s.%s.choice" % [id, o["id"]]), "cost": cost, "blocked": blocked})
	return {"who": who(tale), "title": Loc.t("tale.%s.title" % id), "text": Loc.t("tale.%s.text" % id), "choices": choices}

## The outcome in the table for an answered story, or {}.
static func outcome(told: Dictionary) -> Dictionary:
	for o: Dictionary in _table().get(String(told.get("id", "")), {}).get("options", []):
		if o["id"] == told.get("option"):
			for out: Dictionary in o["outcomes"]:
				if out["id"] == told.get("outcome"):
					return out
	return {}

## The page that says what came of it, with what the player received.
static func result_page(told: Dictionary) -> Dictionary:
	var id := String(told["id"])
	var gain := outcome(told)
	return {"who": String(_table()[id]["who"]), "title": Loc.t("tale.%s.title" % id), "text": Loc.t("tale.%s.%s.%s" % [id, told["option"], told["outcome"]]),
		"gains": SweepModel.amounts(gain.get("gain", {})), "fighters": int(gain.get("fighters", 0)), "button": Loc.t("taleUi.close")}

static func told_count(state: Dictionary) -> int:
	var t: Variant = state.get("tale")
	return int(t.get("told", 0)) if t is Dictionary else 0
