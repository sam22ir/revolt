class_name TacticModel
extends RefCounted
## The battle plans (GDD section 4.6): how a target stands and what each plan does to it, as `postureOf`, `tacticMatch` and `tacticModifier` in
## packages/rules/src/tactics.ts decide it (golden cases in data/tactics-fixtures.json). The server works the same things out itself.

static func _table() -> Dictionary:
	return Balance.data()["tactics"]

static func ids() -> Array:
	return _table()["ids"]

## The rules' `stringSeed`.
static func string_seed(text: String) -> int:
	var codes: Array = []
	for i in text.length():
		codes.append(text.unicode_at(i))
	return MapMath.hash32(codes)

## "moving", "camped" or "dug_in": how the target called `npc_id` stands.
static func posture(npc_id: String, kind: String) -> String:
	var weights: Array = _table()["postureWeights"].get(kind, [0, 100, 0])
	var roll := MapMath.hash32([string_seed(npc_id), 71]) % 100
	var postures: Array = _table()["postures"]
	for i in postures.size():
		roll -= int(weights[i])
		if roll < 0:
			return postures[i]
	return "camped"

## "strong", "even" or "weak".
static func match_of(tactic: String, stands: String) -> String:
	return String(_table()["match"][tactic][stands])

## The plan that suits a target best.
static func best(stands: String) -> String:
	for id: String in ids():
		if match_of(id, stands) == "strong":
			return id
	return String(ids()[0])

## What the plan does, in words; "" when nothing changes.
static func effect_text(found: String) -> String:
	if found == "even":
		return ""
	var e: Dictionary = _table()["effect"][found]
	var lang := Fmt.lang()
	return Loc.t("tactic.%sEffect" % found, {"attack": Fmt.amount(lang, roundi(absf(float(e["attack"]) - 1.0) * 100.0)), "defense": Fmt.amount(lang, roundi(absf(1.0 - float(e["damageTaken"])) * 100.0))})

## A night attack waits for the dark.
static func wait_ms(tactic: String) -> int:
	return int(_table()["nightWaitMs"]) if tactic == "night" else 0
