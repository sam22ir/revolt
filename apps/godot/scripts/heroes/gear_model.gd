class_name GearModel
extends RefCounted
## Equipment (rules: src/gear.ts): five places, five grades, found in battle and sewn together three by three. Pure; the server decides.

static func slots() -> Array:
	return Balance.data()["gear"]["slots"]

static func id(slot: String, grade: int) -> String:
	return "%s_%d" % [slot, grade]

static func _gear(state: Dictionary) -> Dictionary:
	var g: Variant = (state.get("heroes", {}) as Dictionary).get("gear")
	return g if g is Dictionary else {}

## The grade `hero` wears in `slot`, 0 for none.
static func worn(state: Dictionary, hero: String, slot: String) -> int:
	return int((_gear(state).get("worn", {}).get(hero, {}) as Dictionary).get(slot, 0))

static func count(state: Dictionary, piece: String) -> int:
	return int((_gear(state).get("chest", {}) as Dictionary).get(piece, 0))

## The grades of `slot` in the chest, the best first: [{grade, count}].
static func pieces(state: Dictionary, slot: String) -> Array:
	var out: Array = []
	for g in range(max_grade(), 0, -1):
		var n := count(state, id(slot, g))
		if n > 0:
			out.append({"grade": g, "count": n})
	return out

static func max_grade() -> int:
	return int(Balance.data()["gear"]["maxGrade"])

static func can_merge(state: Dictionary, slot: String, grade: int) -> bool:
	return grade < max_grade() and count(state, id(slot, grade)) >= int(Balance.data()["gear"]["merge"])

## What a piece does, in the player's words.
static func effect_text(slot: String, grade: int) -> String:
	var e: Dictionary = Balance.data()["gear"]["effect"][slot]
	var pct := float(e["values"][grade - 1]) * 100.0
	return Loc.t("gear." + String(e["stat"]), {"pct": Fmt.amount(Fmt.lang(), pct) if is_equal_approx(pct, roundf(pct)) else String.num(pct, 1)})

static func stat(slot: String) -> String:
	return String(Balance.data()["gear"]["effect"][slot]["stat"])

## What `hero` wears adds to `stat`, as a share.
static func bonus(state: Dictionary, hero: String, stat_id: String) -> float:
	var sum := 0.0
	for s: String in slots():
		var g := worn(state, hero, s)
		if g > 0 and stat(s) == stat_id:
			sum += float(Balance.data()["gear"]["effect"][s]["values"][g - 1])
	return sum

## Whether something better than what `hero` wears lies in the chest for `slot`.
static func better_waits(state: Dictionary, hero: String, slot: String) -> bool:
	var p := pieces(state, slot)
	return not p.is_empty() and int(p[0]["grade"]) > worn(state, hero, slot)
