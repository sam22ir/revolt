class_name PerkText
extends RefCounted
## What an alliance gives its members, in words: one line and one icon for each thing a building or a lesson can change.

const ICONS := {
	"march_speed": "marches", "train_cost": "train", "train_time": "train", "train_batch": "train", "heal_cost": "wounded", "heal_batch_per_level": "wounded", "heal_time": "wounded",
	"carry": "bag", "storage": "storage", "forecast_levels": "search", "help_time": "lend_hand", "support_rate": "support", "defence": "lock", "rally_force": "victory",
	"members": "alliance", "lanterns": "lantern", "build_time": "hammer", "rally_size": "marches",
}
## Counted in whole things; the others are shares.
const COUNTS: Array[String] = ["heal_batch_per_level", "forecast_levels", "members", "lanterns", "rally_size"]

static func vars(stat: String, value: float) -> Dictionary:
	var lang := Fmt.lang()
	return {"count": Fmt.amount(lang, roundi(value))} if COUNTS.has(stat) else {"percent": Fmt.amount(lang, roundi(value * 100.0))}

static func line(stat: String, value: float) -> String:
	return Loc.t("together.perk." + stat, vars(stat, value))

static func icon(stat: String) -> String:
	return String(ICONS.get(stat, "effects"))

## The perks of a view as [{stat, value}], the known ones only, in the rules' order of a dictionary.
static func rows(perks: Variant) -> Array:
	var out: Array = []
	if perks is Dictionary:
		for stat: String in perks:
			if ICONS.has(stat) and float(perks[stat]) > 0.0:
				out.append({"stat": stat, "value": float(perks[stat])})
	return out
